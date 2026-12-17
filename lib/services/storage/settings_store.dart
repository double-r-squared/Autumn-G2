import 'settings_store_stub.dart'
    if (dart.library.js_interop) 'settings_store_web.dart';

const String apiKeyStorageKey = 'autumn:api-key';
const String themeStorageKey = 'autumn:theme';
const String navWidthStorageKey = 'autumn:layout:nav-width';
const String previewCharsStorageKey = 'autumn:layout:preview-chars';
const String fixtureSampleStorageKey = 'autumn:fixture-sample';
const String modelVersionStorageKey = 'autumn:model-version';
const String casesStorageKey = 'autumn:cases';
const String caseSequenceStorageKey = 'autumn:case-seq';

abstract class SettingsStore {
  String? getString(String key);
  void setString(String key, String value);
  void remove(String key);
  void dispose();
}

SettingsStore createSettingsStore() => createPlatformSettingsStore();
