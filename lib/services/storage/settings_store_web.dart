import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'settings_store.dart';

@JS('localStorage')
external JSObject get _localStorage;

SettingsStore createPlatformSettingsStore() => WebSettingsStore();

class WebSettingsStore implements SettingsStore {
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
  }

  @override
  void remove(String key) {
    try {
      _localStorage.callMethod<JSAny?>('removeItem'.toJS, key.toJS);
    } catch (_) {}
  }

  @override
  void dispose() {}
}
