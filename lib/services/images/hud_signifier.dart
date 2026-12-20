import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Four 20x20 pixel-frames for HUD activity signifiers.
///
/// Built in the Even pixel-icon language (solid 2x2 blocks on a 10x10 grid):
/// an Even G2 glasses glyph with a scanning highlight chasing around the frame.
class HudSignifier {
  HudSignifier._();

  static const int size = 20;
  static const int frameCount = 4;
  static const int _block = 2;
  static const int _base = 112;
  static const int _highlight = 255;

  static List<String>? _frames;

  static List<String> get framesBase64 =>
      _frames ??= List<String>.generate(
        frameCount,
        (frame) => base64Encode(_framePng(frame)),
      );

  static List<List<int>> _outlineCells() {
    final cells = <List<int>>[];
    void lens(int left) {
      for (var x = left; x < left + 4; x++) {
        cells.add(<int>[x, 1]);
      }
      for (var y = 2; y <= 7; y++) {
        cells.add(<int>[left + 3, y]);
      }
      for (var x = left + 3; x >= left; x--) {
        cells.add(<int>[x, 8]);
      }
      for (var y = 7; y >= 2; y--) {
        cells.add(<int>[left, y]);
      }
    }

    lens(0);
    cells
      ..add(<int>[4, 4])
      ..add(<int>[5, 4]);
    lens(6);
    return cells;
  }

  static Uint8List _framePng(int frame) {
    final image = img.Image(width: size, height: size, numChannels: 3);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        image.setPixelRgb(x, y, 0, 0, 0);
      }
    }
    final outline = _outlineCells();
    final values = List<int>.filled(outline.length, _base);
    final start = (frame * 10) % outline.length;
    for (var i = 0; i < 5; i++) {
      values[(start + i) % outline.length] = _highlight;
    }
    for (var i = 0; i < outline.length; i++) {
      final bx = outline[i][0] * _block;
      final by = outline[i][1] * _block;
      final value = values[i];
      for (var dy = 0; dy < _block; dy++) {
        for (var dx = 0; dx < _block; dx++) {
          image.setPixelRgb(bx + dx, by + dy, value, value, value);
        }
      }
    }
    return img.encodePng(image);
  }
}
