import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

enum GlassesImageKind { face, logo }

abstract class GlassesImageFilter {
  Future<Uint8List> process(
    Uint8List bytes, {
    required GlassesImageKind kind,
  });
}

/// Monotone display preprocessing for the glasses' 4-bit greyscale panel.
///
/// Faces use red-biased grayscale, gentle Gaussian smoothing, a mild
/// percentile contrast stretch + gamma lift, and ordered 4-bit dithering.
/// Logos use grayscale with stronger red/blue separation, a black-level crush,
/// unsharp masking, and clean quantization without dithering. Outputs are
/// 64x64 RGB PNGs composited on black.
class MonotoneGlassesImageFilter implements GlassesImageFilter {
  const MonotoneGlassesImageFilter();

  static const int outputSize = 64;
  static const int _levels = 16;
  static const double _quantStep = 255 / (_levels - 1);

  static const List<double> faceWeights = <double>[0.40, 0.50, 0.10];
  static const List<double> logoWeights = <double>[0.50, 0.40, 0.10];

  static const List<List<int>> _bayer4 = <List<int>>[
    <int>[0, 8, 2, 10],
    <int>[12, 4, 14, 6],
    <int>[3, 11, 1, 9],
    <int>[7, 15, 13, 5],
  ];

  @override
  Future<Uint8List> process(
    Uint8List bytes, {
    required GlassesImageKind kind,
  }) async {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return bytes;
    final prepared = kind == GlassesImageKind.face
        ? _prepareFace(decoded)
        : _prepareLogo(decoded);
    final gray = _grayscale(
      prepared,
      kind == GlassesImageKind.face ? faceWeights : logoWeights,
    );
    final filtered = kind == GlassesImageKind.face
        ? _processFace(gray)
        : _processLogo(gray);
    final processed = _roundCorners(filtered);
    final output = img.Image(
      width: outputSize,
      height: outputSize,
      numChannels: 3,
    );
    for (var y = 0; y < outputSize; y++) {
      for (var x = 0; x < outputSize; x++) {
        final value = processed[y * outputSize + x].clamp(0, 255).round();
        output.setPixelRgb(x, y, value, value, value);
      }
    }
    return img.encodePng(output);
  }

  img.Image _prepareFace(img.Image decoded) {
    final flattened = _flattenOnBlack(decoded);
    final side = math.min(flattened.width, flattened.height);
    final cropped = img.copyCrop(
      flattened,
      x: (flattened.width - side) ~/ 2,
      y: (flattened.height - side) ~/ 2,
      width: side,
      height: side,
    );
    return img.copyResize(
      cropped,
      width: outputSize,
      height: outputSize,
      interpolation: img.Interpolation.linear,
    );
  }

  img.Image _prepareLogo(img.Image decoded) {
    final flattened = _flattenOnBlack(decoded);
    const margin = 4;
    const maxExtent = outputSize - margin * 2;
    final scale = math.min(
      maxExtent / flattened.width,
      maxExtent / flattened.height,
    );
    final targetWidth = (flattened.width * scale).round().clamp(1, maxExtent);
    final targetHeight =
        (flattened.height * scale).round().clamp(1, maxExtent);
    final resized = img.copyResize(
      flattened,
      width: targetWidth,
      height: targetHeight,
      interpolation: img.Interpolation.cubic,
    );
    final canvas = img.Image(
      width: outputSize,
      height: outputSize,
      numChannels: 3,
    );
    final offsetX = (outputSize - targetWidth) ~/ 2;
    final offsetY = (outputSize - targetHeight) ~/ 2;
    for (var y = 0; y < targetHeight; y++) {
      for (var x = 0; x < targetWidth; x++) {
        final p = resized.getPixel(x, y);
        canvas.setPixelRgb(
          offsetX + x,
          offsetY + y,
          p.r.clamp(0, 255).round(),
          p.g.clamp(0, 255).round(),
          p.b.clamp(0, 255).round(),
        );
      }
    }
    return canvas;
  }

  img.Image _flattenOnBlack(img.Image decoded) {
    final source = decoded.format == img.Format.uint8 &&
            decoded.numChannels == 4 &&
            !decoded.hasPalette
        ? decoded
        : decoded.convert(format: img.Format.uint8, numChannels: 4);
    final out = img.Image(
      width: source.width,
      height: source.height,
      numChannels: 3,
    );
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        final p = source.getPixel(x, y);
        final alpha = p.a.clamp(0, 255) / 255;
        out.setPixelRgb(
          x,
          y,
          p.r * alpha,
          p.g * alpha,
          p.b * alpha,
        );
      }
    }
    return out;
  }

  Float64List _grayscale(img.Image image, List<double> weights) {
    final out = Float64List(outputSize * outputSize);
    for (var y = 0; y < outputSize; y++) {
      for (var x = 0; x < outputSize; x++) {
        final p = image.getPixel(x, y);
        out[y * outputSize + x] =
            weights[0] * p.r + weights[1] * p.g + weights[2] * p.b;
      }
    }
    return out;
  }

  Float64List _processFace(Float64List gray) {
    final smoothed = _gaussianBlur(
      gray,
      kernel: const <int>[1, 2, 1],
      divisor: 4,
    );
    final stretched = _contrastStretch(smoothed);
    final lifted = Float64List(stretched.length);
    for (var y = 0; y < outputSize; y++) {
      for (var x = 0; x < outputSize; x++) {
        final i = y * outputSize + x;
        final blended = smoothed[i] + 0.55 * (stretched[i] - smoothed[i]);
        final normalized = (blended / 255).clamp(0.0, 1.0);
        final dx = (x + 0.5 - outputSize / 2) / (outputSize / 2);
        final dy = (y + 0.5 - outputSize / 2) / (outputSize / 2);
        final distance = math.sqrt(dx * dx + dy * dy) / math.sqrt2;
        final t = ((distance - 0.25) / 0.55).clamp(0.0, 1.0);
        final smooth = t * t * (3 - 2 * t);
        final fade = 1 - 0.40 * smooth;
        lifted[i] =
            math.pow(normalized, 1 / 1.15) * 255 * fade;
      }
    }
    return _orderedDither(lifted, strength: 0.8);
  }

  Float64List _processLogo(Float64List gray) {
    var values = Float64List(gray.length);
    for (var i = 0; i < gray.length; i++) {
      values[i] = gray[i] < 20 ? 0 : gray[i];
    }
    final blurred = _gaussianBlur(
      values,
      kernel: const <int>[1, 4, 6, 4, 1],
      divisor: 16,
    );
    final out = Float64List(values.length);
    for (var i = 0; i < values.length; i++) {
      final sharpened = values[i] + 1.15 * (values[i] - blurred[i]);
      final clamped = sharpened.clamp(0.0, 255.0);
      out[i] = (clamped / _quantStep).round() * _quantStep;
    }
    return out;
  }

  Float64List _contrastStretch(Float64List values) {
    final histogram = List<int>.filled(256, 0);
    for (final value in values) {
      histogram[value.round().clamp(0, 255)]++;
    }
    final total = values.length;
    final lowTarget = (total * 0.02).ceil();
    final highTarget = (total * 0.98).floor();
    var low = 0;
    var high = 255;
    var cumulative = 0;
    for (var i = 0; i < 256; i++) {
      cumulative += histogram[i];
      if (cumulative >= lowTarget) {
        low = i;
        break;
      }
    }
    cumulative = 0;
    for (var i = 0; i < 256; i++) {
      cumulative += histogram[i];
      if (cumulative >= highTarget) {
        high = i;
        break;
      }
    }
    if (high - low < 2) return Float64List.fromList(values);
    final range = (high - low).toDouble();
    final out = Float64List(values.length);
    for (var i = 0; i < values.length; i++) {
      final normalized = ((values[i] - low) / range).clamp(0.0, 1.0);
      out[i] = normalized * 255;
    }
    return out;
  }

  Float64List _orderedDither(Float64List values, {double strength = 1}) {
    final out = Float64List(values.length);
    for (var y = 0; y < outputSize; y++) {
      for (var x = 0; x < outputSize; x++) {
        final threshold =
            ((_bayer4[y & 3][x & 3] + 0.5) / 16 - 0.5) * _quantStep * strength;
        final adjusted =
            (values[y * outputSize + x] + threshold).clamp(0.0, 255.0);
        final quantized = (adjusted / _quantStep).round().clamp(0, 15);
        out[y * outputSize + x] = quantized * _quantStep;
      }
    }
    return out;
  }

  Float64List _roundCorners(Float64List values) {
    const radius = 10.0;
    const half = outputSize / 2;
    final out = Float64List(values.length);
    for (var y = 0; y < outputSize; y++) {
      for (var x = 0; x < outputSize; x++) {
        final px = (x + 0.5 - half).abs();
        final py = (y + 0.5 - half).abs();
        final qx = px - (half - radius);
        final qy = py - (half - radius);
        final ax = qx > 0 ? qx : 0.0;
        final ay = qy > 0 ? qy : 0.0;
        final corner = math.min(qx > qy ? qx : qy, 0.0);
        final outside = math.sqrt(ax * ax + ay * ay) + corner - radius;
        out[y * outputSize + x] =
            outside > 0 ? 0 : values[y * outputSize + x];
      }
    }
    return out;
  }

  Float64List _gaussianBlur(
    Float64List values, {
    required List<int> kernel,
    required int divisor,
  }) {
    final radius = kernel.length ~/ 2;
    final horizontal = Float64List(values.length);
    for (var y = 0; y < outputSize; y++) {
      for (var x = 0; x < outputSize; x++) {
        var sum = 0.0;
        for (var k = -radius; k <= radius; k++) {
          final xx = (x + k).clamp(0, outputSize - 1);
          sum += values[y * outputSize + xx] * kernel[k + radius];
        }
        horizontal[y * outputSize + x] = sum / divisor;
      }
    }
    final out = Float64List(values.length);
    for (var y = 0; y < outputSize; y++) {
      for (var x = 0; x < outputSize; x++) {
        var sum = 0.0;
        for (var k = -radius; k <= radius; k++) {
          final yy = (y + k).clamp(0, outputSize - 1);
          sum += horizontal[yy * outputSize + x] * kernel[k + radius];
        }
        out[y * outputSize + x] = sum / divisor;
      }
    }
    return out;
  }
}
