import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'hud/hud_controller.dart';
import 'models/saved_task.dart';
import 'models/hud_layout.dart';
import 'services/autumn/autumn_api.dart';
import 'services/autumn/autumn_attachments.dart';
import 'services/autumn/autumn_credits.dart';
import 'services/autumn/autumn_model_tiers.dart';
import 'services/autumn/autumn_models.dart';
import 'services/glasses/glasses_factory.dart';
import 'services/glasses/glasses_service.dart';
import 'services/storage/settings_store.dart';
import 'theme/autumn_theme.dart';

enum AppTab { assistant, settings }

enum FixtureSample { graphTheory, doctoral, profile }

class _HudTaskStopped implements Exception {
  const _HudTaskStopped();
}

class AppState extends ChangeNotifier {
  AppState({
    SettingsStore? settingsStore,
    AutumnCreditsApi? creditsApi,
    GlassesService? glassesService,
    AutumnApi? api,
    bool autoSeedFixtures = true,
  })  : _store = settingsStore ?? createSettingsStore(),
        _creditsApi = creditsApi ?? HttpAutumnCreditsApi(),
        _glasses = glassesService ?? createGlassesService() {
    _api = api;
    _loadSettings();
    _loadTasks();
    if (_resetHook) _resetTasks();
    if (_profileHook) fixtureSample = FixtureSample.profile;
    if (_doctoralHook) fixtureSample = FixtureSample.doctoral;
    _hud = HudController(_glasses, layout: hudLayout)
      ..onCreateDraftTask = _createHudDraftTask
      ..onDiscardDraftTask = _discardHudDraftTask
      ..onSendNewTask = _sendHudNewTask
      ..onSendFollowUp = _sendHudFollowUp
      ..currentModelTier = (() => version)
      ..onSelectModelTier = setVersion
      ..onStopWorkingTask = stopHudTask
      ..onMicStart = _startHudMic
      ..onMicStop = _stopHudMic;
    _connectionSub = _glasses.connectionState.listen(_onConnection);
    _inputSub = _glasses.inputEvents.listen(_onInput);
    _glasses.initialize();
    if (autoSeedFixtures &&
        useFixture &&
        _api == null &&
        !_seedHook &&
        !_demo) {
      unawaited(_seedCannedTasks());
    }
    if (_seedHook) unawaited(_seedCannedTasks());
    if (_demo) unawaited(_startDemo());
    if (hasSavedApiKey) unawaited(refreshCredits());
    if (!useFixture && hasSavedApiKey) unawaited(refreshTasks());
  }

  static const String demoPrompt =
      'Build a sample table of graph theory researchers working in Cascadia for more than five years, with profile links and LinkedIn where confirmed.';
  static const String doctoralDemoPrompt =
      'Trace the academic ancestry chain for Dr. Elena Marlow, from her doctoral advisor backwards as many generations as the sources allow.';
  static const String profileDemoPrompt =
      'Build me the profiles of important scientists.';

  final SettingsStore _store;
  final AutumnCreditsApi _creditsApi;
  final GlassesService _glasses;
  late final HudController _hud;
  late final StreamSubscription<GlassesConnectionState> _connectionSub;
  late final StreamSubscription<GlassesInputEvent> _inputSub;
  AutumnApi? _api;
  Timer? _layoutRefreshTimer;
  int _creditsRequestId = 0;
  int _tasksRequestId = 0;
  int _navWidth = HudLayoutConfig.defaultNavWidth;
  int _previewChars = HudLayoutConfig.defaultPreviewChars;
  int _taskSequence = 0;
  Future<void>? _cannedSeedFuture;
  bool _cannedSeedDone = false;
  bool _stopHudRequested = false;
  bool _fetchingHudRows = false;
  bool _disposed = false;

  AppTab tab = AppTab.assistant;
  final ValueNotifier<AutumnThemePreference> themeNotifier =
      ValueNotifier<AutumnThemePreference>(AutumnThemePreference.dark);
  GlassesConnectionState bridge = GlassesConnectionState.disconnected;
  String apiKey = '';
  bool useFixture = true;
  String version = 'ranger';
  String lastInput = 'None yet';
  AutumnTask? task;
  FixtureSample fixtureSample = FixtureSample.graphTheory;
  bool busy = false;
  String? _busyLabel;
  AutumnCredits? credits;
  bool creditsLoading = false;
  String? creditsError;
  bool tasksLoading = false;
  String? tasksError;

  final List<SavedTask> _tasks = <SavedTask>[];
  final Set<String> _remoteRowsLoaded = <String>{};
  final Set<String> _loadingTaskIds = <String>{};
  String? _activeTaskId;
  bool _autostarted = false;

  List<SavedTask> get tasks => _tasks;
  String? get activeTaskId => _activeTaskId;
  SavedTask? get activeTask => _taskById(_activeTaskId);
  bool get activeTaskLoading =>
      _activeTaskId != null && _loadingTaskIds.contains(_activeTaskId);
  List<AutumnRow> get rows => activeTask?.rows ?? const <AutumnRow>[];
  String? get outputKind => activeTask?.outputKind;
  String? get error => activeTask?.error;

  bool get _seedHook => Uri.base.queryParameters['seed'] == '1';
  bool get _demo => Uri.base.queryParameters['demo'] == '1';
  bool get _profileHook => Uri.base.queryParameters['profile'] == '1';
  bool get _doctoralHook => Uri.base.queryParameters['doctoral'] == '1';
  bool get _resetHook => Uri.base.queryParameters['reset'] == '1';
  bool get hudOpen => _hud.isOpen;
  bool get hasSavedApiKey => apiKey.trim().isNotEmpty;
  String get demoPromptForSample => _promptForSample(fixtureSample);
  String get fixturePath => _fixturePathFor(fixtureSample);

  static String _promptForSample(FixtureSample sample) => switch (sample) {
        FixtureSample.graphTheory => demoPrompt,
        FixtureSample.doctoral => doctoralDemoPrompt,
        FixtureSample.profile => profileDemoPrompt,
      };

  static String _fixturePathFor(FixtureSample sample) => switch (sample) {
        FixtureSample.graphTheory => 'dev/autumn_response.json',
        FixtureSample.doctoral => 'dev/autumn_doctoral_response.json',
        FixtureSample.profile => 'dev/autumn_profile_response.json',
      };

  int get navWidth => _navWidth;
  int get previewChars => _previewChars;
  HudLayoutConfig get hudLayout => HudLayoutConfig(
        navWidth: _navWidth,
        previewMaxChars: _previewChars,
      );

  String get statusLine {
    if (busy) {
      if (_busyLabel != null) return _busyLabel!;
      if (task == null) return 'Starting task...';
      return task!.statusLabel;
    }
    final current = activeTask;
    if (current != null) {
      if (activeTaskLoading) return 'Loading results...';
      if (current.error != null) return 'Error';
      final kind = current.outputKind == null
          ? ''
          : ' · ${current.outputKind}';
      return '${current.resultCount} entries$kind';
    }
    if (bridge == GlassesConnectionState.connected) return 'Ready';
    return 'Bridge: ${bridge.name}';
  }

  SavedTask? _taskById(String? id) {
    if (id == null) return null;
    for (final item in _tasks) {
      if (item.id == id) return item;
    }
    return null;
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
    final storedSample = _store.getString(fixtureSampleStorageKey);
    fixtureSample = FixtureSample.values.firstWhere(
      (sample) => sample.name == storedSample,
      orElse: () => FixtureSample.graphTheory,
    );
    useFixture = _store.getString(useFixtureStorageKey) != 'false';
    final storedVersion = _store.getString(modelVersionStorageKey);
    if (storedVersion != null && isKnownAutumnModelTier(storedVersion)) {
      version = storedVersion;
    }
  }

  void _loadTasks() {
    _taskSequence = _readStoredInt(
      taskSequenceStorageKey,
      fallback: 0,
      min: 0,
      max: 1 << 30,
    );
    final raw = _store.getString(tasksStorageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      for (final entry in decoded) {
        if (entry is! Map) continue;
        final loaded = SavedTask.fromJson(entry.cast<String, dynamic>());
        if (loaded.id.isEmpty) continue;
        _tasks.add(loaded);
      }
      if (_taskSequence < _tasks.length) _taskSequence = _tasks.length;
    } catch (_) {}
  }

  void _resetTasks() {
    _tasks.clear();
    _taskSequence = 0;
    _activeTaskId = null;
    _cannedSeedDone = false;
    _saveTasks();
  }

  void _saveTasks() {
    try {
      _store.setString(
        tasksStorageKey,
        jsonEncode(_tasks.map((item) => item.toJson()).toList()),
      );
      _store.setString(taskSequenceStorageKey, '$_taskSequence');
    } catch (_) {}
  }

  AutumnThemePreference _parseTheme(String? raw) {
    for (final pref in AutumnThemePreference.values) {
      if (pref.name == raw) return pref;
    }
    return AutumnThemePreference.dark;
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
    if (value == AppTab.assistant && !useFixture && hasSavedApiKey) {
      unawaited(refreshTasks());
    }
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

  SavedTask createTask({bool notify = true}) {
    _taskSequence++;
    final now = DateTime.now();
    final item = SavedTask(
      id: 'task-${now.microsecondsSinceEpoch}-$_taskSequence',
      title: 'task-$_taskSequence (${_formatDate(now)})',
      createdAt: now,
    );
    _tasks.insert(0, item);
    _activeTaskId = item.id;
    tab = AppTab.assistant;
    _saveTasks();
    if (notify) notifyListeners();
    return item;
  }

  void openTask(String id) {
    final item = _taskById(id);
    if (item == null) return;
    _activeTaskId = id;
    tab = AppTab.assistant;
    notifyListeners();
    if (!useFixture && !_remoteRowsLoaded.contains(id) && hasSavedApiKey) {
      unawaited(_loadRemoteRows(item));
    }
  }

  SavedTask _createHudDraftTask() {
    final now = DateTime.now();
    _taskSequence++;
    final item = SavedTask(
      id: 'task-${now.microsecondsSinceEpoch}-$_taskSequence',
      title: 'New task',
      isDraft: true,
      createdAt: now,
    );
    _tasks.insert(0, item);
    _saveTasks();
    notifyListeners();
    return item;
  }

  void _discardHudDraftTask(String taskId) {
    _tasks.removeWhere((item) => item.id == taskId && item.isDraft);
    _saveTasks();
    notifyListeners();
  }

  Future<void> _sendHudNewTask(String taskId, String prompt) async {
    final target = _taskById(taskId);
    if (target == null) return;
    target.isDraft = false;
    await _runTask(target, prompt, preservePrompt: true);
  }

  Future<void> _sendHudFollowUp(String taskId, String prompt) async {
    final target = _taskById(taskId);
    if (target == null) return;
    await _runTask(target, prompt, preservePrompt: true);
  }

  void _startHudMic() {
    if (useFixture) return;
    final glasses = _glasses;
    if (glasses is GlassesMicrophone) {
      unawaited((glasses as GlassesMicrophone).startMicrophone());
    }
  }

  void _stopHudMic() {
    if (useFixture) return;
    final glasses = _glasses;
    if (glasses is GlassesMicrophone) {
      unawaited((glasses as GlassesMicrophone).stopMicrophone());
    }
  }

  void stopHudTask() {
    if (!busy) return;
    _stopHudRequested = true;
    _busyLabel = 'Stopping...';
    notifyListeners();
  }

  void closeTask() {
    if (_activeTaskId == null) return;
    _activeTaskId = null;
    notifyListeners();
    if (!useFixture && hasSavedApiKey) unawaited(refreshTasks());
  }

  void renameTask(String title, {String? taskId}) {
    final target = taskId == null ? activeTask : _taskById(taskId);
    if (target == null) return;
    final cleaned = title.trim();
    if (cleaned.isEmpty) return;
    target.title = cleaned;
    target.titleCustomized = true;
    target.updatedAt = DateTime.now();
    _saveTasks();
    notifyListeners();
  }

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
    if (key.isEmpty) {
      _tasksRequestId++;
      tasksLoading = false;
      tasksError = null;
    } else if (!useFixture) {
      _resetApi();
      unawaited(refreshTasks());
    }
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

  void setFixtureSample(FixtureSample value) {
    if (fixtureSample == value) return;
    fixtureSample = value;
    _store.setString(fixtureSampleStorageKey, value.name);
    _resetApi();
    notifyListeners();
  }

  void setUseFixture(bool value) {
    if (useFixture == value) return;
    useFixture = value;
    _store.setString(useFixtureStorageKey, value ? 'true' : 'false');
    _resetApi();
    if (value) {
      _tasksRequestId++;
      tasksLoading = false;
      tasksError = null;
    } else if (hasSavedApiKey) {
      unawaited(refreshTasks());
    }
    notifyListeners();
  }

  Future<void> refreshTasks() async {
    final key = apiKey.trim();
    if (_disposed || useFixture || key.isEmpty || busy) return;
    final requestId = ++_tasksRequestId;
    tasksLoading = true;
    tasksError = null;
    notifyListeners();
    try {
      final remote = await _apiForMode().listTasks();
      if (_disposed || requestId != _tasksRequestId || useFixture) return;
      _mergeRemoteTasks(remote);
      _saveTasks();
      if (_hud.isOpen) {
        await _hud.openTasks(_tasks, activeTaskId: _activeTaskId);
      }
    } on Object catch (e) {
      if (_disposed || requestId != _tasksRequestId) return;
      tasksError = e.toString();
    } finally {
      if (!_disposed && requestId == _tasksRequestId) {
        tasksLoading = false;
        notifyListeners();
      }
    }
  }

  void _mergeRemoteTasks(List<AutumnTask> remote) {
    final existing = <String, SavedTask>{
      for (final item in List<SavedTask>.from(_tasks)) item.id: item,
    };
    final merged = <SavedTask>[];
    final now = DateTime.now();
    for (final info in remote) {
      final current = existing.remove(info.id);
      final remoteTitle = info.name?.trim();
      if (current != null) {
        if (!current.titleCustomized &&
            remoteTitle != null &&
            remoteTitle.isNotEmpty) {
          current.title = remoteTitle;
        }
        if (info.updatedAt != null) current.updatedAt = info.updatedAt!;
        current.remoteRowCount = info.rowCount;
        if (info.state == 'failed' || info.state == 'canceled') {
          current.error ??= info.message ?? 'Task ${info.state}.';
        } else if (info.done) {
          current.error = null;
        }
        merged.add(current);
      } else {
        merged.add(
          SavedTask(
            id: info.id,
            title: (remoteTitle != null && remoteTitle.isNotEmpty)
                ? remoteTitle
                : 'Untitled task',
            hasPrompted: true,
            rows: const <AutumnRow>[],
            remoteRowCount: info.rowCount,
            createdAt: info.createdAt ?? info.updatedAt ?? now,
            updatedAt: info.updatedAt ?? info.createdAt ?? now,
          ),
        );
      }
    }
    final active = _taskById(_activeTaskId);
    if (active != null && !merged.any((item) => item.id == active.id)) {
      merged.insert(0, active);
    }
    _tasks
      ..clear()
      ..addAll(merged);
    if (_activeTaskId != null &&
        !_tasks.any((item) => item.id == _activeTaskId)) {
      _activeTaskId = null;
    }
  }

  Future<void> _loadRemoteRows(SavedTask item) async {
    if (_disposed ||
        useFixture ||
        !hasSavedApiKey ||
        !_loadingTaskIds.add(item.id)) {
      return;
    }
    notifyListeners();
    try {
      final api = _apiForMode();
      final info = await api.getTask(item.id);
      final output = await api.rows(item.id);
      if (_disposed) return;
      final remoteTitle = info.name?.trim();
      if (!item.titleCustomized &&
          remoteTitle != null &&
          remoteTitle.isNotEmpty) {
        item.title = remoteTitle;
      }
      if (info.prompts.isNotEmpty) {
        item.prompts = List<String>.from(info.prompts);
        item.hasPrompted = true;
      }
      final message = info.message?.trim();
      if (message != null && message.isNotEmpty) item.lastMessage = message;
      final answer = info.answer?.trim();
      if (answer != null && answer.isNotEmpty) item.answer = answer;
      item.toolCalls = info.toolCalls;
      item.toolNames = List<String>.from(info.toolNames);
      item.responses = List<String>.from(info.responses);
      item.activityGroups = List<AutumnActivityGroup>.from(info.activityGroups);
      item.creditsUsed = info.creditsUsed;
      item.elapsedSeconds = info.elapsedSeconds;
      item.rows = output.rows;
      item.outputKind = output.kind ?? item.outputKind;
      item.schema = output.schema ?? item.schema;
      item.remoteRowCount = output.rows.length;
      item.error = null;
      item.updatedAt = DateTime.now();
      _remoteRowsLoaded.add(item.id);
      _saveTasks();
    } on Object catch (e) {
      if (_disposed) return;
      item.error = e.toString();
      _saveTasks();
    } finally {
      _loadingTaskIds.remove(item.id);
      if (!_disposed) notifyListeners();
    }
  }

  void setVersion(String value) {
    if (!isKnownAutumnModelTier(value)) return;
    if (value != version) {
      version = value;
      _store.setString(modelVersionStorageKey, value);
      notifyListeners();
    }
  }

  Future<void> _seedCannedTasks() async {
    await _ensureCannedTasks();
    if (!_disposed) notifyListeners();
  }

  Future<void> _startDemo() async {
    createTask(notify: false);
    await run(demoPromptForSample);
  }

  Future<void> _runAutostart() async {
    if (useFixture) {
      await _ensureCannedTasks();
    }
    final activeId =
        _activeTaskId ?? _taskIdForPrompt(_promptForSample(fixtureSample));
    await _hud.openTasks(_tasks, activeTaskId: activeId);
    notifyListeners();
  }

  Future<void> _ensureCannedTasks() {
    if (!useFixture) return Future<void>.value();
    final pending = _cannedSeedFuture;
    if (pending != null) return pending;
    if (_cannedSeedDone) return Future<void>.value();
    final future = _seedAllCannedTasks();
    _cannedSeedFuture = future;
    return future.whenComplete(() {
      if (identical(_cannedSeedFuture, future)) _cannedSeedFuture = null;
      _cannedSeedDone = true;
    });
  }

  Future<void> _seedAllCannedTasks() async {
    // Seed in reverse display order so graph theory sits first, then doctoral,
    // then the people profile sample.
    await _seedCannedTask(FixtureSample.profile);
    await _seedCannedTask(FixtureSample.doctoral);
    await _seedCannedTask(FixtureSample.graphTheory);
  }

  Future<void> _seedCannedTask(FixtureSample sample) async {
    final api = FixtureAutumnApi(path: _fixturePathFor(sample));
    try {
      final info = await api.completedTask();
      final output = await api.rows('fixture');
      if (output.rows.isEmpty) return;
      _taskSequence++;
      final now = DateTime.now();
      final fallbackPrompt = _promptForSample(sample);
      final promptName = info.name?.trim();
      final prompts = info.prompts.isNotEmpty
          ? List<String>.from(info.prompts)
          : <String>[fallbackPrompt];
      final title = (promptName != null && promptName.isNotEmpty)
          ? promptName
          : _taskTitleFromPrompt(fallbackPrompt);
      final existingIndex = _tasks.indexWhere(
        (item) =>
            (item.prompts.isNotEmpty && item.prompts.first == fallbackPrompt) ||
            (!item.titleCustomized &&
                promptName != null &&
                promptName.isNotEmpty &&
                item.title == promptName),
      );
      if (existingIndex >= 0) {
        final existing = _tasks[existingIndex];
        existing.title = existing.titleCustomized ? existing.title : title;
        existing.hasPrompted = true;
        existing.isDraft = false;
        existing.prompts = prompts;
        existing.rows = output.rows;
        existing.outputKind = output.kind;
        existing.error = null;
        existing.lastMessage = info.message;
        existing.answer = info.answer;
        existing.toolCalls = info.toolCalls;
        existing.toolNames = info.toolNames;
        existing.responses = info.responses;
        existing.activityGroups = info.activityGroups;
        existing.creditsUsed = info.creditsUsed;
        existing.elapsedSeconds = info.elapsedSeconds;
        existing.remoteRowCount = null;
        existing.schema = output.schema;
        existing.updatedAt = now;
      } else {
        final item = SavedTask(
          id: 'task-${now.microsecondsSinceEpoch}-$_taskSequence',
          title: title,
          hasPrompted: true,
          prompts: prompts,
          rows: output.rows,
          outputKind: output.kind,
          lastMessage: info.message,
          answer: info.answer,
          toolCalls: info.toolCalls,
          toolNames: info.toolNames,
          responses: info.responses,
          activityGroups: info.activityGroups,
          creditsUsed: info.creditsUsed,
          elapsedSeconds: info.elapsedSeconds,
          schema: output.schema,
          createdAt: now,
          updatedAt: now,
        );
        _tasks.insert(0, item);
      }
      _saveTasks();
    } on Object {
      // A missing local fixture should not block the HUD from opening.
    } finally {
      api.dispose();
    }
  }

  String? _taskIdForPrompt(String prompt) {
    for (final item in _tasks) {
      if (item.prompts.isNotEmpty && item.prompts.first == prompt) {
        return item.id;
      }
    }
    return null;
  }

  Future<void> run(
    String? text, {
    List<AutumnPendingFile> attachments = const <AutumnPendingFile>[],
  }) async {
    final target = activeTask ?? createTask(notify: false);
    return _runTask(target, text, attachments: attachments);
  }

  Future<void> _runTask(
    SavedTask target,
    String? text, {
    List<AutumnPendingFile> attachments = const <AutumnPendingFile>[],
    bool preservePrompt = false,
  }) async {
    final input = (text ?? '').trim();
    if (input.isEmpty || busy) return;
    final files = List<AutumnPendingFile>.from(attachments);

    final wasFirstPrompt = !target.hasPrompted;
    if (wasFirstPrompt && !target.titleCustomized) {
      target.title = _taskTitleFromPrompt(input);
    }
    target.isDraft = false;
    target.hasPrompted = true;
    target.prompts.add(input);
    target.error = null;
    target.lastMessage = null;
    target.answer = null;
    target.responses = <String>[];
    target.activityGroups = <AutumnActivityGroup>[];
    target.toolCalls = null;
    target.toolNames = <String>[];
    target.creditsUsed = null;
    target.elapsedSeconds = null;
    target.updatedAt = DateTime.now();
    busy = true;
    task = null;
    _busyLabel = null;
    _stopHudRequested = false;
    _fetchingHudRows = false;
    _saveTasks();
    notifyListeners();
    if (_hud.isOpen) {
      unawaited(
        _hud.updateTasks(_tasks, workingTaskId: target.id, working: true),
      );
    }
    var completed = false;

    try {
      if (files.isNotEmpty && useFixture) {
        throw const AutumnException(
          'File uploads need the live API. Turn off "Use canned response" in Settings.',
        );
      }
      for (final file in files) {
        final message = validateAutumnUpload(file.name, size: file.size);
        if (message != null) throw AutumnException(message);
      }

      final api = _apiForMode();
      String? draftId;
      final uploaded = <String>[];
      if (files.isNotEmpty) {
        _busyLabel = 'Preparing upload...';
        notifyListeners();
        draftId = await api.createDraft(name: target.title);
        for (final file in files) {
          _busyLabel = 'Uploading ${file.name}...';
          notifyListeners();
          final upload = await api.upload(draftId, file.name, file.bytes);
          uploaded.add(upload.filename);
        }
        _busyLabel = 'Starting task...';
        notifyListeners();
      }

      final continuingRemoteId = (!useFixture &&
              draftId == null &&
              target.id.isNotEmpty &&
              !target.id.startsWith('task-'))
          ? target.id
          : null;
      task = await api.start(
        input,
        version: version,
        taskId: draftId ?? continuingRemoteId,
        inputFiles: uploaded,
      );
      if (!useFixture && task!.id.isNotEmpty && task!.id != target.id) {
        final newId = task!.id;
        final oldId = target.id;
        _tasks.removeWhere(
          (item) => item.id == newId && !identical(item, target),
        );
        target.id = newId;
        if (_activeTaskId == oldId) _activeTaskId = newId;
        _saveTasks();
      }
      _busyLabel = null;
      notifyListeners();
      if (_hud.isOpen) {
        unawaited(
          _hud.updateTasks(_tasks, workingTaskId: target.id, working: true),
        );
      }

      void applyTaskUpdate(AutumnTask update) {
        task = update;
        if (useFixture && !preservePrompt) {
          final fixtureName = update.name?.trim();
          if (fixtureName != null &&
              fixtureName.isNotEmpty &&
              !target.titleCustomized) {
            target.title = fixtureName;
          }
          if (update.prompts.isNotEmpty) {
            target.prompts = List<String>.from(update.prompts);
          }
        }
        final message = update.message?.trim();
        if (message != null && message.isNotEmpty) {
          target.lastMessage = message;
        }
        final answer = update.answer?.trim();
        if (answer != null && answer.isNotEmpty) {
          target.answer = answer;
        }
        if (update.toolCalls != null) target.toolCalls = update.toolCalls;
        if (update.toolNames.isNotEmpty) {
          target.toolNames = List<String>.from(update.toolNames);
        }
        if (update.responses.isNotEmpty) {
          target.responses = List<String>.from(update.responses);
        }
        if (update.activityGroups.isNotEmpty) {
          target.activityGroups =
              List<AutumnActivityGroup>.from(update.activityGroups);
        }
        if (update.creditsUsed != null) target.creditsUsed = update.creditsUsed;
        if (update.elapsedSeconds != null) {
          target.elapsedSeconds = update.elapsedSeconds;
        }
        target.updatedAt = DateTime.now();
      }

      final finished = await api.wait(
        task!.id,
        onUpdate: (update) {
          if (_disposed || busy == false) return;
          if (_stopHudRequested) throw const _HudTaskStopped();
          applyTaskUpdate(update);
          _saveTasks();
          if (_hud.isOpen) {
            unawaited(
              _hud.updateTasks(
                _tasks,
                workingTaskId: target.id,
                working: true,
              ),
            );
            _maybeFetchHudRows(api, target, update);
          }
          notifyListeners();
        },
      );
      if (_stopHudRequested) throw const _HudTaskStopped();
      applyTaskUpdate(finished);
      _saveTasks();
      notifyListeners();

      if (finished.failed) {
        throw AutumnException(finished.message ?? 'Task ${finished.state}.');
      }
      if (finished.needsInput) {
        throw AutumnException(finished.message ?? 'Autumn needs more input.');
      }

      final output = await api.rows(finished.id);
      target.rows = output.rows;
      target.outputKind = output.kind;
      target.schema = output.schema ?? target.schema;
      target.remoteRowCount = output.rows.length;
      target.error = null;
      target.updatedAt = DateTime.now();
      _remoteRowsLoaded.add(target.id);
      _saveTasks();
      if (_hud.isOpen) {
        await _hud.updateTasks(
          _tasks,
          workingTaskId: null,
          working: false,
        );
      }
      completed = true;
    } on _HudTaskStopped {
      completed = false;
    } on Object catch (e) {
      target.error = e.toString();
      _saveTasks();
    } finally {
      _busyLabel = null;
      busy = false;
      _stopHudRequested = false;
      _fetchingHudRows = false;
      notifyListeners();
      if (_hud.isOpen) {
        unawaited(
          _hud.updateTasks(_tasks, workingTaskId: null, working: false),
        );
      }
      if (completed && !useFixture && !_disposed) {
        unawaited(refreshTasks());
      }
    }
  }

  void _maybeFetchHudRows(
    AutumnApi api,
    SavedTask target,
    AutumnTask update,
  ) {
    if (_fetchingHudRows || update.rowCount <= target.rows.length) return;
    _fetchingHudRows = true;
    unawaited(() async {
      try {
        final output = await api.rows(update.id);
        if (_disposed || output.rows.isEmpty) return;
        target.rows = output.rows;
        target.outputKind = output.kind ?? target.outputKind;
        target.schema = output.schema ?? target.schema;
        target.remoteRowCount = output.rows.length;
        _saveTasks();
        notifyListeners();
        if (_hud.isOpen) {
          await _hud.updateTasks(
            _tasks,
            workingTaskId: target.id,
            working: true,
          );
        }
      } catch (_) {
        // Partial output is best-effort until completion.
      } finally {
        _fetchingHudRows = false;
      }
    }());
  }
  Future<void> connectGlasses() async {
    await _glasses.initialize();
    if (!_disposed) notifyListeners();
  }

  Future<void> openHud() async {
    if (useFixture) {
      await _ensureCannedTasks();
    }
    final activeId =
        _activeTaskId ?? _taskIdForPrompt(_promptForSample(fixtureSample));
    await _hud.openTasks(_tasks, activeTaskId: activeId);
    notifyListeners();
  }

  Future<void> closeHud() async {
    await _hud.close();
    notifyListeners();
  }

  Future<void> showOnGlasses(int index) async {
    final current = activeTask;
    if (current == null) return;
    await _hud.showTaskResults(
      _tasks,
      taskId: current.id,
      rowIndex: index,
    );
    notifyListeners();
  }

  void reloadFixture() {
    final api = _api;
    if (api is FixtureAutumnApi) api.reload();
    notifyListeners();
  }

  AutumnApi _apiForMode() {
    if (_api != null) return _api!;
    if (useFixture) return _api = FixtureAutumnApi(path: fixturePath);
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
    unawaited(_runAutostart());
  }

  void _onInput(GlassesInputEvent event) {
    final container = event.containerName == null
        ? ''
        : ' (${event.containerName})';
    final index = event.index == null ? '' : ' #${event.index}';
    lastInput = '${event.kind.name}: ${event.label}$container$index';
    notifyListeners();
  }

  static String _taskTitleFromPrompt(String input) {
    final line = input.replaceAll(RegExp(r'\s+'), ' ').trim();
    final runes = line.runes.toList();
    if (runes.length <= 80) return line;
    return '${String.fromCharCodes(runes.take(77))}...';
  }

  static String _formatDate(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)}';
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
