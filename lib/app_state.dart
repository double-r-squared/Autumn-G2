import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'hud/hud_controller.dart';
import 'services/autumn/autumn_api.dart';
import 'services/autumn/autumn_models.dart';
import 'services/glasses/glasses_factory.dart';
import 'services/glasses/glasses_service.dart';
import 'theme/autumn_theme.dart';

enum AppTab { assistant, settings }

class AppState extends ChangeNotifier {
  AppState() : _glasses = createGlassesService() {
    _hud = HudController(_glasses);
    _connectionSub = _glasses.connectionState.listen(_onConnection);
    _inputSub = _glasses.inputEvents.listen(_onInput);
    _glasses.initialize();
    if (_demo) unawaited(run(demoPrompt));
  }

  static const String demoPrompt =
      'Find AI infrastructure startups hiring founding engineers.';

  final GlassesService _glasses;
  late final HudController _hud;
  late final StreamSubscription<GlassesConnectionState> _connectionSub;
  late final StreamSubscription<GlassesInputEvent> _inputSub;
  AutumnApi? _api;

  AppTab tab = AppTab.assistant;
  final ValueNotifier<AutumnThemePreference> themeNotifier =
      ValueNotifier<AutumnThemePreference>(AutumnThemePreference.light);
  GlassesConnectionState bridge = GlassesConnectionState.disconnected;
  String apiKey = const String.fromEnvironment('AUTUMN_API_KEY');
  bool useFixture = true;
  String version = 'ranger';
  String prompt = '';
  String lastInput = 'None yet';
  AutumnTask? task;
  List<AutumnRow> rows = const <AutumnRow>[];
  bool busy = false;
  String? error;

  bool _autostarted = false;

  bool get _autostart => Uri.base.queryParameters['autostart'] == '1';
  bool get _demo => Uri.base.queryParameters['demo'] == '1';
  bool get hudOpen => _hud.isOpen;

  String get statusLine {
    if (busy) {
      return task == null ? 'Starting task...' : 'Working: ${task!.state}';
    }
    if (task != null) return 'Task ${task!.state} · ${rows.length} rows';
    if (bridge == GlassesConnectionState.connected) return 'Ready';
    return 'Bridge: ${bridge.name}';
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
    notifyListeners();
  }

  void setPrompt(String value) => prompt = value;

  void setApiKey(String value) {
    apiKey = value;
    if (!useFixture) _resetApi();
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
    unawaited(_connectionSub.cancel());
    unawaited(_inputSub.cancel());
    unawaited(_hud.dispose());
    unawaited(_glasses.dispose());
    _api?.dispose();
    themeNotifier.dispose();
    super.dispose();
  }
}
