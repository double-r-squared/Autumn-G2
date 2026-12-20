import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/services/images/hud_spinner.dart';

List<List<int>> _levels(String frame) {
  final bytes = base64Decode(frame);
  final grid = List<List<int>>.generate(
    HudSpinner.size,
    (_) => List<int>.filled(HudSpinner.size, 0),
  );
  for (var y = 0; y < HudSpinner.size; y++) {
    for (var x = 0; x < HudSpinner.size; x++) {
      final byte = bytes[y * 10 + x ~/ 2];
      grid[y][x] = x.isEven ? byte >> 4 : byte & 0x0f;
    }
  }
  return grid;
}

List<List<int>> _rotateClockwise(List<List<int>> grid) {
  const size = HudSpinner.size;
  return List<List<int>>.generate(
    size,
    (y) => List<int>.generate(size, (x) => grid[size - 1 - x][y]),
  );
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
      expect(base64Decode(frame), hasLength(200));
      expect(
        _levels(frame).expand((row) => row).toSet(),
        <int>{0, 4, 7, 10, 13, 15},
      );
    }
    expect(unique, hasLength(4));
  });

  test('spinner is a rotating orbit ring around a glowing core', () {
    final frames = HudSpinner.framesBase64.map(_levels).toList();
    const heads = <List<int>>[
      <int>[9, 2],
      <int>[17, 9],
      <int>[10, 17],
      <int>[2, 10],
    ];
    const tails = <List<int>>[
      <int>[9, 17],
      <int>[2, 10],
      <int>[9, 2],
      <int>[17, 9],
    ];
    for (var i = 0; i < frames.length; i++) {
      final grid = frames[i];
      // Glowing center core and halo.
      for (var y = 9; y <= 10; y++) {
        for (var x = 9; x <= 10; x++) {
          expect(grid[y][x], 15);
        }
      }
      expect(grid[8][8], 7);
      expect(grid[9][7], 7);
      // Bright comet head advances clockwise; the dim base ring is opposite.
      expect(grid[heads[i][1]][heads[i][0]], 15);
      expect(grid[tails[i][1]][tails[i][0]], 4);
      // Each frame is the previous frame rotated 90 degrees clockwise.
      expect(
        _rotateClockwise(frames[i]),
        frames[(i + 1) % frames.length],
      );
    }
  });

  test('spinner advances one clockwise frame per step', () {
    expect(HudSpinner.frameSequence, <int>[0, 1, 2, 3]);
    final frames = HudSpinner.framesBase64;
    for (var step = 0; step < 8; step++) {
      expect(HudSpinner.base64ForStep(step), frames[step % 4]);
    }
  });
}
