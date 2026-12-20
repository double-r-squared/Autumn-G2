import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:autumn_g2/services/images/hud_signifier.dart';

void main() {
  test('signifier provides four distinct 20x20 pixel-art PNG frames', () {
    final frames = HudSignifier.framesBase64;
    expect(frames, hasLength(HudSignifier.frameCount));
    expect(HudSignifier.frameCount, 4);
    final decoded = <String>{};
    for (final frame in frames) {
      decoded.add(frame);
      final image = img.decodePng(base64Decode(frame));
      expect(image, isNotNull);
      expect(image!.width, 20);
      expect(image.height, 20);
    }
    expect(decoded, hasLength(4));
  });
}
