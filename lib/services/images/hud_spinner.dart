import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Four 20x20 frames for the HUD busy spinner, pre-encoded as base64 PNGs.
class HudSpinner {
  HudSpinner._();

  static const int size = 20;
  static const int frameCount = 4;

  static List<String>? _frames;

  static List<String> get framesBase64 =>
      _frames ??= List<String>.generate(
        frameCount,
        (frame) => base64Encode(_framePng(frame)),
      );

  static Uint8List _framePng(int frame) {
    final image = img.Image(width: size, height: size, numChannels: 3);
    final rotation = frame * math.pi / 2;
    const subsamples = 4;
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        var hits = 0;
        for (var sy = 0; sy < subsamples; sy++) {
          for (var sx = 0; sx < subsamples; sx++) {
            final px = x + (sx + 0.5) / subsamples;
            final py = y + (sy + 0.5) / subsamples;
            final dx = px - size / 2;
            final dy = py - size / 2;
            final radius = math.sqrt(dx * dx + dy * dy);
            if (radius < 4.4 || radius > 7.6) continue;
            final angle = math.atan2(dy, dx) - rotation;
            final wrapped = math.atan2(math.sin(angle), math.cos(angle));
            if (wrapped.abs() < 0.55) continue;
            hits++;
          }
        }
        final value =
            (hits * 255 / (subsamples * subsamples)).round().clamp(0, 255);
        image.setPixelRgb(x, y, value, value, value);
      }
    }
    return img.encodePng(image);
  }
}
