import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:autumn_g2/services/images/hud_spinner.dart';

void main() {
  test('spinner provides four distinct 20x20 PNG frames', () {
    final frames = HudSpinner.framesBase64;
    expect(frames, hasLength(HudSpinner.frameCount));
    expect(HudSpinner.frameCount, 4);
    final decoded = <String>{};
    for (final frame in frames) {
      final bytes = base64Decode(frame);
      decoded.add(frame);
      final image = img.decodePng(bytes);
      expect(image, isNotNull);
      expect(image!.width, 20);
      expect(image.height, 20);
    }
    expect(decoded, hasLength(4));
  });
}
