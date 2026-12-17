import 'settings_store.dart';

SettingsStore createPlatformSettingsStore() => MemorySettingsStore();

class MemorySettingsStore implements SettingsStore {
  final Map<String, String> _values = <String, String>{};

  @override
  String? getString(String key) => _values[key];

  @override
  void setString(String key, String value) {
    _values[key] = value;
  }

  @override
  void remove(String key) {
    _values.remove(key);
  }

  @override
  void dispose() {}
}
