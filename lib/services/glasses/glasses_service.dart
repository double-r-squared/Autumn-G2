import 'dart:async';

enum GlassesConnectionState {
  disconnected,
  connecting,
  connected,
  browserPreview,
}

class GlassesInputEvent {
  final String label;
  final int rawCode;
  final DateTime timestamp;

  GlassesInputEvent(this.label, this.rawCode) : timestamp = DateTime.now();
}

abstract class GlassesService {
  bool get requiresManualPairing;
  Stream<GlassesConnectionState> get connectionState;
  Stream<GlassesInputEvent> get inputEvents;

  Future<void> initialize();
  Future<void> createStartupPage({
    required int containerId,
    required String containerName,
    required String content,
  });
  Future<void> updateText({
    required int containerId,
    required String containerName,
    required String content,
  });
  Future<void> shutdownPage();
  Future<void> dispose();
}
