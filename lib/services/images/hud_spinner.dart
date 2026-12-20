import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// Four 20x20 raw packed Gray4 frames for the working HUD spinner.
///
/// A pixel-art orbit ring with a glowing comet arc rotating around a bright
/// core, quantized to 16 greyscale levels for the G2 panel. Each byte holds two
/// pixels (high nibble = left) in row-major order for fast host image updates.
class HudSpinner {
  HudSpinner._();

  static const int size = 20;
  static const int frameCount = 4;
  static const int bytesPerFrame = size * size ~/ 2;

  static const int _stride = size ~/ 2;
  static const double _center = 9.5;
  static const double _tau = math.pi * 2;
  static const List<int> frameSequence = <int>[0, 1, 2, 3];

  static const List<int> _levels = <int>[15, 13, 10, 7, 4];
  static const List<double> _thresholds = <double>[0.6, 1.15, 1.7, 2.25];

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
    final bytes = Uint8List(bytesPerFrame);
    final head = -math.pi / 2 + (frame % frameCount) * (math.pi / 2);
    for (var y = 0; y < size; y++) {
      final dy = y - _center;
      for (var x = 0; x < size; x++) {
        final dx = x - _center;
        final radius = math.sqrt(dx * dx + dy * dy);
        int level;
        if (radius >= 5.7 && radius <= 8.3) {
          final angle = math.atan2(dy, dx);
          final diff = (head - angle) % _tau;
          var band = 0;
          while (band < _thresholds.length && diff >= _thresholds[band]) {
            band++;
          }
          level = _levels[band];
        } else if (radius < 1.7) {
          level = 15;
        } else if (radius < 2.9) {
          level = 7;
        } else {
          level = 0;
        }
        final index = y * _stride + x ~/ 2;
        if (x.isEven) {
          bytes[index] = (bytes[index] & 0x0f) | (level << 4);
        } else {
          bytes[index] = (bytes[index] & 0xf0) | level;
        }
      }
    }
    return bytes;
  }
}
