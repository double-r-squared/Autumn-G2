import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/services/images/hud_spinner.dart';

void main() {
  test('spinner provides four distinct 20x20 packed Gray4 frames', () {
    final frames = HudSpinner.framesBase64;
    expect(frames, hasLength(4));
    expect(HudSpinner.frameCount, 4);
    expect(HudSpinner.size, 20);
    expect(HudSpinner.bytesPerFrame, 200);
    final unique = <String>{};
    for (final frame in frames) {
      unique.add(frame);
      final bytes = base64Decode(frame);
      expect(bytes, hasLength(200));
      expect(bytes.toSet(), <int>{0x00, 0x50, 0x05, 0x55, 0xff});
    }
    expect(unique, hasLength(4));
  });

  test('spinner draws a dim border and bright bar bouncing across it', () {
    final frames = HudSpinner.framesBase64
        .map((frame) => base64Decode(frame))
        .toList();
    for (var frame = 0; frame < frames.length; frame++) {
      final bytes = frames[frame];
      for (var x = 0; x < 10; x++) {
        expect(bytes[x], 0x55);
        expect(bytes[19 * 10 + x], 0x55);
      }
      for (var y = 1; y < 19; y++) {
        expect(bytes[y * 10], 0x50);
        expect(bytes[y * 10 + 9], 0x05);
      }
      final barByte = 1 + frame * 2;
      for (var y = 2; y < 18; y++) {
        expect(bytes[y * 10 + barByte], 0xff);
        expect(bytes[y * 10 + barByte + 1], 0xff);
      }
      for (var byte = 1; byte < 9; byte++) {
        final inBar = byte == barByte || byte == barByte + 1;
        expect(bytes[10 * 10 + byte], inBar ? 0xff : 0x00);
        expect(bytes[10 + byte], 0x00);
        expect(bytes[18 * 10 + byte], 0x00);
      }
    }
  });

  test('spinner bounces right and back over four unique frames', () {
    expect(HudSpinner.frameSequence, <int>[0, 1, 2, 3, 2, 1]);
    final frames = HudSpinner.framesBase64;
    final expected = <int>[0, 1, 2, 3, 2, 1, 0, 1];
    for (var step = 0; step < expected.length; step++) {
      expect(HudSpinner.base64ForStep(step), frames[expected[step]]);
    }
  });
}
