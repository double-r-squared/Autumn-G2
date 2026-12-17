import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'hud/hud_controller.dart';
import 'models/hud_layout.dart';
import 'services/autumn/autumn_api.dart';
import 'services/autumn/autumn_credits.dart';
import 'services/autumn/autumn_models.dart';
import 'services/glasses/glasses_factory.dart';
import 'services/glasses/glasses_service.dart';
import 'services/storage/settings_store.dart';
import 'theme/autumn_theme.dart';

enum AppTab { assistant, settings }

class AppState extends ChangeNotifier {
  AppState({
    SettingsStore? settingsStore,
    AutumnCreditsApi? creditsApi,
  })  : _store = settingsStore ?? createSettingsStore(),
        _creditsApi = creditsApi ?? HttpAutumnCreditsApi(),
        _glasses = createGlassesService() {
    _loadSettings();
    _hud = HudController(_glasses, layout: hudLayout);
    _connectionSub = _glasses.connectionState.listen(_onConnection);
    _inputSub = _glasses.inputEvents.listen(_onInput);
    _glasses.initialize();
    if (_demo) unawaited(run(demoPrompt));
    if (hasSavedApiKey) unawaited(refreshCredits());
  }

  static const String demoPrompt =
      'Find AI infrastructure startups hiring founding engineers.';

  final SettingsStore _store;
  final AutumnCreditsApi _creditsApi;
  final GlassesService _glasses;
  late final HudController _hud;
  late final StreamSubscription<GlassesConnectionState> _connectionSub;
  late final StreamSubscription<GlassesInputEvent> _inputSub;
  AutumnApi? _api;
  Timer? _layoutRefreshTimer;
  int _creditsRequestId = 0;
  int _navWidth = HudLayoutConfig.defaultNavWidth;
  int _previewChars = HudLayoutConfig.defaultPreviewChars;
  bool _disposed = false;

  AppTab tab = AppTab.assistant;
  final ValueNotifier<AutumnThemePreference> themeNotifier =
      ValueNotifier<AutumnThemePreference>(AutumnThemePreference.light);
  GlassesConnectionState bridge = GlassesConnectionState.disconnected;
  String apiKey = '';
  bool useFixture = true;
  String version = 'ranger';
  String prompt = '';
  String lastInput = 'None yet';
  AutumnTask? task;
  List<AutumnRow> rows = const <AutumnRow>[];
  bool busy = false;
  String? error;
  AutumnCredits? credits;
  bool creditsLoading = false;
  String? creditsError;

  bool _autostarted = false;

  bool get _autostart => Uri.base.queryParameters['autostart'] == '1';
  bool get _demo => Uri.base.queryParameters['demo'] == '1';
  bool get hudOpen => _hud.isOpen;
  bool get hasSavedApiKey => apiKey.trim().isNotEmpty;

  int get navWidth => _navWidth;
  int get previewChars => _previewChars;
  HudLayoutConfig get hudLayout => HudLayoutConfig(
        navWidth: _navWidth,
        previewMaxChars: _previewChars,
      );

  String get statusLine {
    if (busy) {
      return task == null ? 'Starting task...' : 'Working: ${task!.state}';
    }
    if (task != null) return 'Task ${task!.state} · ${rows.length} rows';
    if (bridge == GlassesConnectionState.connected) return 'Ready';
    return 'Bridge: ${bridge.name}';
  }

  void _loadSettings() {
    final storedKey = _store.getString(apiKeyStorageKey);
    apiKey = storedKey != null && storedKey.trim().isNotEmpty
        ? storedKey.trim()
        : const String.fromEnvironment('AUTUMN_API_KEY');
    themeNotifier.value = _parseTheme(_store.getString(themeStorageKey));
    _navWidth = _readStoredInt(
      navWidthStorageKey,
      fallback: HudLayoutConfig.defaultNavWidth,
      min: HudLayoutConfig.minNavWidth,
      max: HudLayoutConfig.maxNavWidth,
    );
    _previewChars = _readStoredInt(
      previewCharsStorageKey,
      fallback: HudLayoutConfig.defaultPreviewChars,
      min: HudLayoutConfig.minPreviewChars,
      max: HudLayoutConfig.maxPreviewChars,
    );
  }

  AutumnThemePreference _parseTheme(String? raw) {
    for (final pref in AutumnThemePreference.values) {
      if (pref.name == raw) return pref;
    }
    return AutumnThemePreference.light;
  }

  int _readStoredInt(
    String key, {
    required int fallback,
    required int min,
    required int max,
  }) {
    final raw = _store.getString(key);
    final parsed = raw == null ? null : int.tryParse(raw);
    if (parsed == null) return fallback;
    return _clamp(parsed, min, max);
  }

  int _clamp(int value, int min, int max) {
    if (value < min) return min;
    if (value > max) return max;
    return value;
  }

  void setTab(AppTab value) {
    tab = value;
    notifyListeners();
  }

  AutumnThemePreference get themePreference => themeNotifier.value;

  ThemeMode get themeMode => switch (themePreference) {
        AutumnThemePreference.light => ThemeMode.light,
        AutumnThemePreference.dark => ThemeMode.dark,
        AutumnThemePreference.system => ThemeMode.system,
      };

  void cycleTheme() {
    themeNotifier.value = themePreference.next;
    _store.setString(themeStorageKey, themePreference.name);
    notifyListeners();
  }

  void setPrompt(String value) => prompt = value;

  void saveApiKey(String value) {
    final key = value.trim();
    apiKey = key;
    if (key.isEmpty) {
      _store.remove(apiKeyStorageKey);
    } else {
      _store.setString(apiKeyStorageKey, key);
    }
    _creditsRequestId++;
    credits = null;
    creditsError = null;
    creditsLoading = false;
    if (!useFixture) _resetApi();
    notifyListeners();
    if (key.isNotEmpty) unawaited(refreshCredits());
  }

  void removeApiKey() => saveApiKey('');

  Future<void> refreshCredits() async {
    final key = apiKey.trim();
    final requestId = ++_creditsRequestId;
    if (key.isEmpty) {
      credits = null;
      creditsError = null;
      creditsLoading = false;
      notifyListeners();
      return;
    }

    creditsLoading = true;
    creditsError = null;
    notifyListeners();

    try {
      final result = await _creditsApi.fetch(key);
      if (_disposed || requestId != _creditsRequestId) return;
      credits = result;
    } on Object catch (e) {
      if (_disposed || requestId != _creditsRequestId) return;
      credits = null;
      creditsError = e.toString();
    } finally {
      if (!_disposed && requestId == _creditsRequestId) {
        creditsLoading = false;
        notifyListeners();
      }
    }
  }

  void setNavWidth(int value) {
    final next = _clamp(
      value,
      HudLayoutConfig.minNavWidth,
      HudLayoutConfig.maxNavWidth,
    );
    if (next == _navWidth) return;
    _navWidth = next;
    _store.setString(navWidthStorageKey, '$next');
    _applyLayout();
    notifyListeners();
  }

  void setPreviewChars(int value) {
    final next = _clamp(
      value,
      HudLayoutConfig.minPreviewChars,
      HudLayoutConfig.maxPreviewChars,
    );
    if (next == _previewChars) return;
    _previewChars = next;
    _store.setString(previewCharsStorageKey, '$next');
    _applyLayout();
    notifyListeners();
  }

  void _applyLayout() {
    _hud.setLayout(hudLayout);
    _layoutRefreshTimer?.cancel();
    _layoutRefreshTimer = Timer(const Duration(milliseconds: 300), () {
      if (_hud.isOpen) unawaited(_hud.refreshLayout());
    });
  }

  void setUseFixture(bool value) {
    if (useFixture == value) return;
    useFixture = value;
    _resetApi();
    notifyListeners();
  }

  void setVersion(String value) {
    version = value;
    notifyListeners();
  }

  Future<void> run([String? text]) async {
    final input = (text ?? prompt).trim();
    if (input.isEmpty || busy) return;

    prompt = input;
    busy = true;
    error = null;
    task = null;
    notifyListeners();

    try {
      final api = _apiForMode();
      task = await api.start(input, version: version);
      notifyListeners();

      final finished = await api.wait(task!.id);
      task = finished;
      notifyListeners();

      if (finished.failed) {
        throw AutumnException(finished.message ?? 'Task ${finished.state}.');
      }
      if (finished.needsInput) {
        throw AutumnException(finished.message ?? 'Autumn needs more input.');
      }

      rows = await api.rows(finished.id);
      await _hud.showResults(rows);
    } on Object catch (e) {
      error = e.toString();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> openHud() async {
    await _hud.open(rows: rows);
    notifyListeners();
  }

  Future<void> closeHud() async {
    await _hud.close();
    notifyListeners();
  }

  Future<void> showOnGlasses(int index) async {
    await _hud.showResults(rows, index: index);
    notifyListeners();
  }

  void reloadFixture() {
    final api = _api;
    if (api is FixtureAutumnApi) api.reload();
    notifyListeners();
  }

  AutumnApi _apiForMode() {
    if (_api != null) return _api!;
    if (useFixture) return _api = FixtureAutumnApi();
    if (apiKey.trim().isEmpty) {
      throw const AutumnException(
        'Add your Autumn API key in Settings, or use the canned response.',
      );
    }
    return _api = HttpAutumnApi(apiKey.trim());
  }

  void _resetApi() {
    _api?.dispose();
    _api = null;
  }

  void _onConnection(GlassesConnectionState state) {
    bridge = state;
    notifyListeners();

    if (state != GlassesConnectionState.connected || _autostarted) return;
    _autostarted = true;
    if (!_autostart) return;

    if (rows.isEmpty && useFixture) {
      unawaited(run(demoPrompt));
    } else {
      unawaited(_hud.open(rows: rows).then((_) => notifyListeners()));
    }
  }

  void _onInput(GlassesInputEvent event) {
    final container = event.containerName == null
        ? ''
        : ' (${event.containerName})';
    final index = event.index == null ? '' : ' #${event.index}';
    lastInput = '${event.kind.name}: ${event.label}$container$index';
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _creditsRequestId++;
    _layoutRefreshTimer?.cancel();
    unawaited(_connectionSub.cancel());
    unawaited(_inputSub.cancel());
    unawaited(_hud.dispose());
    unawaited(_glasses.dispose());
    _api?.dispose();
    _creditsApi.dispose();
    _store.dispose();
    themeNotifier.dispose();
    super.dispose();
  }
}
