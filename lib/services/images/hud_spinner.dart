import 'dart:convert';
import 'dart:typed_data';

/// Four 20x20 raw packed Gray4 frames for the working HUD spinner.
///
/// Each byte holds two pixels (high nibble = left) in row-major order, matching
/// the G2's native 4-bit greyscale image format. The full-pixel border and
/// byte-aligned 4px bar keep rows repetitive for the host's LZ4 compression.
class HudSpinner {
  HudSpinner._();

  static const int size = 20;
  static const int frameCount = 4;
  static const int bytesPerFrame = size * size ~/ 2;

  static const int _stride = size ~/ 2;
  static const int _borderLevel = 5;
  static const int _barLevel = 15;
  static const int _barTop = 2;
  static const int _barHeight = 16;
  static const List<int> _barX = <int>[2, 6, 10, 14];

  /// Bounce from left to right and back using the four unique frames.
  static const List<int> frameSequence = <int>[0, 1, 2, 3, 2, 1];

  static List<String>? _framesBase64;

  static List<String> get framesBase64 =>
      _framesBase64 ??= List<String>.generate(
        frameCount,
        (frame) => base64Encode(_frameBytes(frame)),
      );

  static String base64ForStep(int step) {
    final length = frameSequence.length;
    final index = frameSequence[step.abs() % length];
    return framesBase64[index];
  }

  static Uint8List _frameBytes(int frame) {
    final bytes = Uint8List(bytesPerFrame);
    final borderPair = (_borderLevel << 4) | _borderLevel;
    for (var x = 0; x < _stride; x++) {
      bytes[x] = borderPair;
      bytes[(size - 1) * _stride + x] = borderPair;
    }
    for (var y = 1; y < size - 1; y++) {
      bytes[y * _stride] = _borderLevel << 4;
      bytes[y * _stride + _stride - 1] = _borderLevel;
    }
    final barX = _barX[frame.abs() % frameCount];
    final barPair = (_barLevel << 4) | _barLevel;
    final startByte = barX ~/ 2;
    for (var y = _barTop; y < _barTop + _barHeight; y++) {
      final row = y * _stride + startByte;
      bytes[row] = barPair;
      bytes[row + 1] = barPair;
    }
    return bytes;
  }
}
