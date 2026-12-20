import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/services/images/hud_spinner.dart';

int _levelAt(String frame, int x, int y) {
  final bytes = base64Decode(frame);
  final byte = bytes[y * 10 + x ~/ 2];
  return x.isEven ? byte >> 4 : byte & 0x0f;
}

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
      for (final byte in bytes) {
        expect(byte >> 4, lessThanOrEqualTo(15));
        expect(byte & 0x0f, lessThanOrEqualTo(15));
      }
    }
    expect(unique, hasLength(4));
  });

  test('spinner draws a radar pulse core and expanding rings', () {
    final frames = HudSpinner.framesBase64;
    const cores = <int>[5, 7, 9, 6];
    const activeHeads = <int>[15, 11, 7, 4];
    const activeProbes = <List<int>>[
      <int>[9, 5],
      <int>[9, 3],
      <int>[9, 1],
      <int>[9, 0],
    ];
    for (var f = 0; f < frames.length; f++) {
      final frame = frames[f];
      // Bright 2x2 center inside a 4x4 core that shifts in brightness.
      expect(_levelAt(frame, 9, 9), 15);
      expect(_levelAt(frame, 10, 9), 15);
      expect(_levelAt(frame, 9, 10), 15);
      expect(_levelAt(frame, 10, 10), 15);
      expect(_levelAt(frame, 8, 8), cores[f]);
      expect(_levelAt(frame, 11, 11), cores[f]);
      // Diamond halo stays dim around the core.
      expect(_levelAt(frame, 9, 6), 4);
      expect(_levelAt(frame, 6, 9), 4);
      // Each frame's expanding ring is brighter than its trailing ring.
      expect(
        _levelAt(frame, activeProbes[f][0], activeProbes[f][1]),
        activeHeads[f],
      );
    }
    // Frames 1-3 keep the previous outer ring as a dimmer trail.
    expect(_levelAt(frames[1], 9, 5), 5);
    expect(_levelAt(frames[2], 9, 3), 4);
    expect(_levelAt(frames[3], 9, 1), 3);
  });

  test('spinner ping-pongs instead of snapping back', () {
    expect(HudSpinner.frameSequence, <int>[0, 1, 2, 3, 2, 1]);
    final frames = HudSpinner.framesBase64;
    const expected = <int>[0, 1, 2, 3, 2, 1, 0, 1, 2, 3, 2, 1];
    for (var step = 0; step < expected.length; step++) {
      expect(HudSpinner.base64ForStep(step), frames[expected[step]]);
    }
  });
}
