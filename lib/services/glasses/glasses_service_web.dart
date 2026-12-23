import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import '../../models/hud_layout.dart';
import 'glasses_service.dart';

@JS('EvenHubSDK.waitForEvenAppBridge')
external JSPromise<JSObject> _waitForEvenAppBridge();

@JS('window.flutter_inappwebview')
external JSAny? get _flutterInAppWebView;

class WebGlassesService
    implements
        GlassesService,
        HudRenderer,
        HudImageRenderer,
        GlassesMicrophone {
  final _stateController = StreamController<GlassesConnectionState>.broadcast();
  final _inputController = StreamController<GlassesInputEvent>.broadcast();

  JSObject? _bridge;
  JSFunction? _unsubscribeEvents;
  bool _disposed = false;

  @override
  bool get requiresManualPairing => false;

  @override
  Stream<GlassesConnectionState> get connectionState =>
      _stateController.stream;

  @override
  Stream<GlassesInputEvent> get inputEvents => _inputController.stream;

  @override
  Future<void> initialize() async {
    if (_bridge != null) return;
    _emitState(GlassesConnectionState.connecting);

    if (_flutterInAppWebView == null) {
      _emitState(GlassesConnectionState.browserPreview);
      return;
    }

    try {
      _bridge = await _waitForEvenAppBridge()
          .toDart
          .timeout(const Duration(seconds: 8));
      _subscribeEvents();
      _emitState(GlassesConnectionState.connected);
    } catch (_) {
      _emitState(GlassesConnectionState.browserPreview);
    }
  }

  void _subscribeEvents() {
    final bridge = _bridge;
    if (bridge == null) return;

    final listener = ((JSObject event) {
      final menuEvent = event['menuItemClickEvent'];
      if (menuEvent != null && menuEvent.isA<JSObject>()) {
        final itemId = _intValue((menuEvent as JSObject)['itemID']) ?? 0;
        if (itemId > 0 && !_disposed) {
          _inputController.add(
            GlassesInputEvent(
              kind: GlassesEventKind.menu,
              type: itemId,
              index: itemId,
              itemName: 'menu-$itemId',
            ),
          );
        }
        return;
      }
      final listEvent = event['listEvent'];
      if (listEvent != null && listEvent.isA<JSObject>()) {
        _emit(GlassesEventKind.list, listEvent as JSObject);
        return;
      }

      final textEvent = event['textEvent'];
      if (textEvent != null && textEvent.isA<JSObject>()) {
        _emit(GlassesEventKind.text, textEvent as JSObject);
        return;
      }

      final sysEvent = event['sysEvent'];
      if (sysEvent != null && sysEvent.isA<JSObject>()) {
        _emit(GlassesEventKind.system, sysEvent as JSObject);
      }
    }).toJS;

    final unsubscribe = bridge.callMethod('onEvenHubEvent'.toJS, listener);
    if (unsubscribe != null && unsubscribe.isA<JSFunction>()) {
      _unsubscribeEvents = unsubscribe as JSFunction;
    }
  }

  void _emit(GlassesEventKind kind, JSObject event) {
    final typeValue = event['eventType'];
    final type = typeValue == null ? 0 : _eventTypeValue(typeValue);
    if (type < 0) return;

    if (!_disposed) {
      _inputController.add(
        GlassesInputEvent(
          kind: kind,
          type: type,
          containerName: _stringValue(event['containerName']),
          index: _intValue(event['currentSelectItemIndex']),
          itemName: _stringValue(event['currentSelectItemName']),
        ),
      );
    }
  }

  int _eventTypeValue(JSAny? value) {
    if (value == null) return -1;
    if (value.isA<JSNumber>()) return (value as JSNumber).toDartInt;
    if (value.isA<JSString>()) {
      final raw = (value as JSString).toDart;
      return _eventTypeByName[raw] ?? int.tryParse(raw) ?? -1;
    }
    return -1;
  }

  String? _stringValue(JSAny? value) {
    if (value == null) return null;
    if (value.isA<JSString>()) return (value as JSString).toDart;
    if (value.isA<JSNumber>()) return (value as JSNumber).toDartInt.toString();
    return null;
  }

  int? _intValue(JSAny? value) {
    if (value == null) return null;
    if (value.isA<JSNumber>()) return (value as JSNumber).toDartInt;
    if (value.isA<JSString>()) return int.tryParse((value as JSString).toDart);
    return null;
  }

  @override
  Future<void> createStartupPage({
    required int containerId,
    required String containerName,
    required String content,
  }) {
    return createPage(<HudTextContainer>[
      HudTextContainer(
        id: containerId,
        name: containerName,
        x: 0,
        y: 0,
        width: HudLayout.canvasWidth,
        height: HudLayout.canvasHeight,
        content: content,
        capture: true,
      ),
    ]);
  }

  @override
  Future<void> createPage(
    List<HudTextContainer> containers, {
    List<HudMenuItem> menuItems = const <HudMenuItem>[],
  }) async {
    final bridge = _bridge;
    if (bridge == null) return;

    await bridge
        .callMethod<JSPromise<JSAny?>>(
          'createStartUpPageContainer'.toJS,
          HudLayout.pagePayload(containers, menuItems: menuItems).jsify(),
        )
        .toDart;
  }

  @override
  Future<void> rebuildPage(
    List<HudTextContainer> containers, {
    List<HudMenuItem> menuItems = const <HudMenuItem>[],
  }) async {
    final bridge = _bridge;
    if (bridge == null) return;

    await bridge
        .callMethod<JSPromise<JSAny?>>(
          'rebuildPageContainer'.toJS,
          HudLayout.pagePayload(containers, menuItems: menuItems).jsify(),
        )
        .toDart;
  }

  @override
  Future<void> createImagePage(HudPage page) async {
    final bridge = _bridge;
    if (bridge == null) return;

    await bridge
        .callMethod<JSPromise<JSAny?>>(
          'createStartUpPageContainer'.toJS,
          HudLayout.pagePayloadWithImages(
            page.textContainers,
            page.imageContainers,
            menuItems: page.menuItems,
          ).jsify(),
        )
        .toDart;
    await _sendPageImages(page);
  }

  @override
  Future<void> rebuildImagePage(HudPage page) async {
    final bridge = _bridge;
    if (bridge == null) return;

    await bridge
        .callMethod<JSPromise<JSAny?>>(
          'rebuildPageContainer'.toJS,
          HudLayout.pagePayloadWithImages(
            page.textContainers,
            page.imageContainers,
            menuItems: page.menuItems,
          ).jsify(),
        )
        .toDart;
    await _sendPageImages(page);
  }

  Future<void> _sendPageImages(HudPage page) async {
    if (page.imageData.isEmpty) return;
    await Future<void>.delayed(const Duration(milliseconds: 250));
    for (final data in page.imageData) {
      try {
        await updateImageRawData(data);
      } catch (_) {
        // Keep the text HUD usable if the headset rejects an image.
      }
    }
  }

  @override
  Future<void> updateImageRawData(HudImageData data) async {
    final bridge = _bridge;
    if (bridge == null) return;
    for (var attempt = 0; attempt < 3; attempt++) {
      final raw = await bridge
          .callMethod<JSPromise<JSAny?>>(
            'updateImageRawData'.toJS,
            data.toJson().jsify(),
          )
          .toDart;
      final result = raw == null
          ? ''
          : raw.isA<JSString>()
              ? (raw as JSString).toDart
              : raw.isA<JSNumber>()
                  ? (raw as JSNumber).toDartInt.toString()
                  : '';
      final ok = result.isEmpty ||
          result == '0' ||
          result.toLowerCase().contains('success');
      if (ok) return;
      if (attempt < 2) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
  }

  @override
  Future<void> updateText({
    required int containerId,
    required String containerName,
    required String content,
  }) async {
    final bridge = _bridge;
    if (bridge == null) return;

    final payload = <String, dynamic>{
      'containerID': containerId,
      'containerName': containerName,
      'content': clampHudText(content, maxChars: hudUpgradeContentLimit),
    }.jsify();

    await bridge
        .callMethod<JSPromise<JSAny?>>('textContainerUpgrade'.toJS, payload)
        .toDart;
  }

  @override
  Future<bool> startMicrophone() async {
    final bridge = _bridge;
    if (bridge == null) return false;
    try {
      final result = await bridge
          .callMethod<JSPromise<JSAny?>>(
            'audioControl'.toJS,
            true.toJS,
            'glasses'.toJS,
          )
          .toDart;
      if (result == null) return true;
      if (result.isA<JSBoolean>()) return (result as JSBoolean).toDart;
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> stopMicrophone() async {
    final bridge = _bridge;
    if (bridge == null) return;
    try {
      await bridge
          .callMethod<JSPromise<JSAny?>>('audioControl'.toJS, false.toJS)
          .toDart;
    } catch (_) {}
  }

  @override
  Future<void> shutdownPage() async {
    final bridge = _bridge;
    if (bridge == null) return;

    await bridge
        .callMethod<JSPromise<JSAny?>>(
          'shutDownPageContainer'.toJS,
          0.toJS,
        )
        .toDart;
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _unsubscribeEvents?.callAsFunction();
    _unsubscribeEvents = null;
    _bridge = null;
    await _stateController.close();
    await _inputController.close();
  }

  void _emitState(GlassesConnectionState state) {
    if (!_disposed) _stateController.add(state);
  }
}

const _eventTypeByName = <String, int>{
  'CLICK': 0,
  'CLICK_EVENT': 0,
  'SCROLL_TOP': 1,
  'SCROLL_TOP_EVENT': 1,
  'SCROLL_BOTTOM': 2,
  'SCROLL_BOTTOM_EVENT': 2,
  'DOUBLE_CLICK': 3,
  'DOUBLE_CLICK_EVENT': 3,
  'FOREGROUND_ENTER': 4,
  'FOREGROUND_ENTER_EVENT': 4,
  'FOREGROUND_EXIT': 5,
  'FOREGROUND_EXIT_EVENT': 5,
  'ABNORMAL_EXIT': 6,
  'ABNORMAL_EXIT_EVENT': 6,
  'SYSTEM_EXIT': 7,
  'SYSTEM_EXIT_EVENT': 7,
  'IMU_DATA_REPORT': 8,
  'LONG_PRESS': 9,
  'LONG_PRESS_EVENT': 9,
  'LONG_PRESS_RELEASE': 10,
  'LONG_PRESS_RELEASE_EVENT': 10,
};

GlassesService getPlatformGlassesService() => WebGlassesService();
