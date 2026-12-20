import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// Four 20x20 raw packed Gray4 frames for the working HUD spinner.
///
/// A pixel-art radar pulse: bright center core, diamond halo, and expanding
/// rings that fade as they travel outward. Frames are quantized to 16 greyscale
/// levels and ping-pong (`0 → 1 → 2 → 3 → 2 → 1`) so the pulse breathes in and
/// out without snapping back to the first frame. Each byte holds two pixels
/// (high nibble = left) in row-major order for fast host image updates.
class HudSpinner {
  HudSpinner._();

  static const int size = 20;
  static const int frameCount = 4;
  static const int bytesPerFrame = size * size ~/ 2;

  static const int _stride = size ~/ 2;
  static const double _center = 9.5;
  static const List<int> frameSequence = <int>[0, 1, 2, 3, 2, 1];

  static const List<int> _coreLevels = <int>[5, 7, 9, 6];
  static const List<double> _activeRadius = <double>[4.5, 6.5, 8.5, 9.5];
  static const List<int> _activeLevels = <int>[15, 11, 7, 4];
  static const List<int> _trailLevels = <int>[0, 5, 4, 3];

  static List<String>? _framesBase64;

  static List<String> get framesBase64 =>
      _framesBase64 ??= List<String>.generate(
        frameCount,
        (frame) => base64Encode(_frameBytes(frame)),
      );

  static String base64ForStep(int step) {
    final index = frameSequence[step.abs() % frameSequence.length];
    return framesBase64[index];
  }

  static Uint8List _frameBytes(int frame) {
    final f = frame.abs() % frameCount;
    final bytes = Uint8List(bytesPerFrame);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < _stride; x++) {
        final left = _levelAt(x * 2, y, f);
        final right = _levelAt(x * 2 + 1, y, f);
        bytes[y * _stride + x] = (left << 4) | right;
      }
    }
    return bytes;
  }

  static int _levelAt(int x, int y, int frame) {
    var level = 0;
    if (x >= 8 && x <= 11 && y >= 8 && y <= 11) {
      level = _coreLevels[frame];
    }
    if ((x == 9 || x == 10) && (y == 9 || y == 10)) {
      level = 15;
    }
    final dx = x - _center;
    final dy = y - _center;
    final diamond = dx.abs() + dy.abs();
    if (diamond >= 3.0 && diamond <= 4.2 && level < 4) {
      level = 4;
    }
    final radius = math.sqrt(dx * dx + dy * dy);
    if ((radius - _activeRadius[frame]).abs() <= 0.75) {
      level = math.max(level, _activeLevels[frame]);
    }
    if (frame > 0 &&
        (radius - _activeRadius[frame - 1]).abs() <= 0.75) {
      level = math.max(level, _trailLevels[frame]);
    }
    return level;
  }
}
