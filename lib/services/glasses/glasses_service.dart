import 'dart:async';

import '../../models/hud_layout.dart';

enum GlassesConnectionState {
  disconnected,
  connecting,
  connected,
  browserPreview,
}

enum GlassesEventKind { system, text, list, menu }

class GlassesInputEvent {
  final GlassesEventKind kind;
  final int type;
  final String? containerName;
  final int? index;
  final String? itemName;
  final DateTime timestamp;

  GlassesInputEvent({
    required this.kind,
    required this.type,
    this.containerName,
    this.index,
    this.itemName,
  }) : timestamp = DateTime.now();

  String get label {
    if (kind == GlassesEventKind.menu) return 'MENU_ITEM_$type';
    return switch (type) {
        0 => 'CLICK',
        1 => 'SCROLL_UP',
        2 => 'SCROLL_DOWN',
        3 => 'DOUBLE_CLICK',
        4 => 'FOREGROUND_ENTER',
        5 => 'FOREGROUND_EXIT',
        6 => 'ABNORMAL_EXIT',
        7 => 'SYSTEM_EXIT',
        8 => 'IMU_DATA',
        9 => 'LONG_PRESS',
        10 => 'LONG_PRESS_RELEASE',
        _ => 'EVENT_$type',
      };
  }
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

abstract class HudRenderer {
  Future<void> createPage(
    List<HudTextContainer> containers, {
    List<HudMenuItem> menuItems = const <HudMenuItem>[],
  });
  Future<void> rebuildPage(
    List<HudTextContainer> containers, {
    List<HudMenuItem> menuItems = const <HudMenuItem>[],
  });
}

abstract class GlassesMicrophone {
  Future<bool> startMicrophone();
  Future<void> stopMicrophone();
}

abstract class HudImageRenderer implements HudRenderer {
  Future<void> createImagePage(HudPage page);
  Future<void> rebuildImagePage(HudPage page);
  Future<void> updateImageRawData(HudImageData data);
}
