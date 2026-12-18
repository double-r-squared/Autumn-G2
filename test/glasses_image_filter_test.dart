import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:autumn_g2/services/images/glasses_image_filter.dart';

void main() {
  const filter = MonotoneGlassesImageFilter();

  img.Image solid(int r, int g, int b, {int a = 255, int size = 32}) {
    final image = img.Image(width: size, height: size, numChannels: 4);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        image.setPixelRgba(x, y, r, g, b, a);
      }
    }
    return image;
  }

  test('face filter uses red-biased grayscale and 4-bit ordered levels', () async {
    final red = await filter.process(
      img.encodePng(solid(255, 0, 0)),
      kind: GlassesImageKind.face,
    );
    final blue = await filter.process(
      img.encodePng(solid(0, 0, 255)),
      kind: GlassesImageKind.face,
    );
    final redImage = img.decodePng(red)!;
    final blueImage = img.decodePng(blue)!;
    expect(redImage.width, MonotoneGlassesImageFilter.outputSize);
    expect(redImage.height, MonotoneGlassesImageFilter.outputSize);
    expect(redImage.getPixel(32, 32).r, greaterThan(blueImage.getPixel(32, 32).r));
    expect(redImage.getPixel(32, 32).r, redImage.getPixel(32, 32).g);
    expect(redImage.getPixel(32, 32).g, redImage.getPixel(32, 32).b);
    expect(redImage.getPixel(32, 32).r % 17, 0);
    expect(redImage.getPixel(0, 0).r, 0);
    expect(redImage.getPixel(63, 63).r, 0);
  });

  test('face filter dithers gradients across 16 levels', () async {
    final gradient = img.Image(width: 64, height: 64, numChannels: 3);
    for (var y = 0; y < 64; y++) {
      for (var x = 0; x < 64; x++) {
        final v = (x * 4).clamp(0, 255);
        gradient.setPixelRgb(x, y, v, v, v);
      }
    }
    final bytes = await filter.process(
      img.encodePng(gradient),
      kind: GlassesImageKind.face,
    );
    final output = img.decodePng(bytes)!;
    final levels = <int>{};
    for (var y = 0; y < 64; y++) {
      for (var x = 0; x < 64; x++) {
        final v = output.getPixel(x, y).r.toInt();
        expect(v % 17, 0);
        levels.add(v);
      }
    }
    expect(levels.length, greaterThanOrEqualTo(8));
  });

  test('logo filter crushes dark/transparent pixels and separates colors', () async {
    final image = img.Image(width: 64, height: 64, numChannels: 4);
    for (var y = 0; y < 64; y++) {
      for (var x = 0; x < 64; x++) {
        if (x < 8 && y < 8) {
          image.setPixelRgba(x, y, 200, 200, 200, 0);
        } else if (x < 32 && y < 32) {
          image.setPixelRgba(x, y, 240, 10, 10, 255);
        } else if (x >= 32 && y >= 32) {
          image.setPixelRgba(x, y, 10, 10, 240, 255);
        } else {
          image.setPixelRgba(x, y, 10, 10, 10, 255);
        }
      }
    }
    final bytes = await filter.process(
      img.encodePng(image),
      kind: GlassesImageKind.logo,
    );
    final output = img.decodePng(bytes)!;
    expect(output.width, MonotoneGlassesImageFilter.outputSize);
    expect(output.height, MonotoneGlassesImageFilter.outputSize);
    expect(output.getPixel(2, 2).r, 0);
    expect(output.getPixel(60, 2).r, 0);
    final red = output.getPixel(14, 14).r.toInt();
    final blue = output.getPixel(48, 48).r.toInt();
    expect(red, greaterThan(blue));
    expect(output.getPixel(14, 14).r % 17, 0);
    // No dithering: a uniform interior region stays flat.
    for (var y = 12; y <= 16; y++) {
      for (var x = 12; x <= 16; x++) {
        expect(output.getPixel(x, y).r.toInt(), red);
      }
    }
  });

  test('invalid bytes fall back unchanged', () async {
    final invalid = Uint8List.fromList(<int>[1, 2, 3]);
    expect(
      await filter.process(invalid, kind: GlassesImageKind.face),
      invalid,
    );
  });
}
