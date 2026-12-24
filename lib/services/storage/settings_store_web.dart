import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'settings_store.dart';

@JS('localStorage')
external JSObject get _localStorage;

@JS('EvenHubSDK.waitForEvenAppBridge')
external JSPromise<JSObject> _waitForEvenAppBridge();

SettingsStore createPlatformSettingsStore() => WebSettingsStore();

class WebSettingsStore implements SettingsStore {
  WebSettingsStore() {
    final stored = getString(apiKeyStorageKey);
    if (stored != null && stored.isNotEmpty) {
      unawaited(_mirrorToBridge(apiKeyStorageKey, stored));
    }
  }

  @override
  String? getString(String key) {
    try {
      return _localStorage.callMethod<JSString?>('getItem'.toJS, key.toJS)?.toDart;
    } catch (_) {
      return null;
    }
  }

  @override
  void setString(String key, String value) {
    try {
      _localStorage.callMethod<JSAny?>('setItem'.toJS, key.toJS, value.toJS);
    } catch (_) {
      // Storage can be unavailable in restricted previews; keep session state.
    }
    if (key == apiKeyStorageKey) {
      unawaited(_mirrorToBridge(key, value));
    }
  }

  @override
  void remove(String key) {
    try {
      _localStorage.callMethod<JSAny?>('removeItem'.toJS, key.toJS);
    } catch (_) {}
    if (key == apiKeyStorageKey) {
      unawaited(_mirrorToBridge(key, ''));
    }
  }

  Future<void> _mirrorToBridge(String key, String value) async {
    try {
      final bridge = await _waitForEvenAppBridge()
          .toDart
          .timeout(const Duration(seconds: 3));
      await bridge
          .callMethod<JSPromise<JSAny?>>(
            'setLocalStorage'.toJS,
            key.toJS,
            value.toJS,
          )
          .toDart;
    } catch (_) {
      // Browser preview has no Even app bridge; the widget falls back to sample data.
    }
  }

  @override
  void dispose() {}
}
