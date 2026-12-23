import 'dart:async';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../models/saved_task.dart';
import '../models/hud_layout.dart';
import '../services/autumn/autumn_models.dart';
import '../services/autumn/autumn_model_tiers.dart';
import '../services/autumn/autumn_schema.dart';
import '../services/glasses/glasses_service.dart';
import '../services/images/glasses_image_filter.dart';
import '../services/images/image_loader.dart';
import 'hud_text.dart';

enum HudScreen { tasks, results, entry, chat }

enum _EntryMode { headerText, headerImage }

enum _ComposerPhase { listening, review }

class _LoadedImage {
  final String url;
  final Uint8List pixels;

  const _LoadedImage(this.url, this.pixels);
}

class HudController {
  HudController(
    this._glasses, {
    HudLayoutConfig layout = const HudLayoutConfig(),
    ImageLoader? imageLoader,
    GlassesImageFilter? imageFilter,
  })  : _imageLoader = imageLoader ?? HttpImageLoader(),
        _imageFilter = imageFilter ?? const MonotoneGlassesImageFilter() {
    _layout = layout;
    _subscription = _glasses.inputEvents.listen(_handle);
  }

  static const int _navId = 1;
  static const int _previewId = 2;
  static const int _entryId = 3;
  static const int _headshotId = 4;
  static const int _profileHeaderId = 5;
  static const int _counterId = 6;
  static const int _previewHeaderId = 7;
  static const int _previewBorderId = 8;
  static const int _modelPickerId = 17;
  static const int _captureId = 18;
  static const int _menuNewTaskId = 1;
  static const int _menuSelectModelId = 2;
  static const int _chatId = 3;
  static const int _composeId = 7;
  static const int _chatFooterId = 9;
  static const int _chatLinePx = 27;
  static const int _chatFooterPadding = 8;
  static const int _chatFooterBlankLines = 8;
  static const int _chatFooterTop =
      _chatFooterPadding + _chatFooterBlankLines * _chatLinePx;
  static const int _chatHintId = 13;
  static const int _navFadeTopId = 14;
  static const int _navFadeBottomId = 15;
  static const int _navFadeHeight = 64;
  static const int _navFadeInset = 1;
  static const int _navFadeRadius = 3;
  static const int _composeFooterId = 10;
  static const int _composeX = 4;
  static const int _composeWidth = HudLayout.canvasWidth - 8;
  static const int _composeBottom = HudLayout.canvasHeight - 4;
  static const int _composeChromePx = 8;
  static const int _composeLinePx = 27;
  static const int _composeFooterLiftPx = 6;
  static const int _composeContentInsetPx = 14;
  static const int _composeFooterX = _composeX + _composeContentInsetPx;
  static const int _composeFooterWidth =
      _composeWidth - _composeContentInsetPx * 2;

  static const String _demoNewTaskPrompt =
      'find graph theory researchers working in Cascadia for at least five years';
  static const String _demoFollowUpPrompt =
      'also drop active professors and keep graph theory as the focus.';

  static final Map<int, Uint8List> _navFadeTopCache = <int, Uint8List>{};
  static final Map<int, Uint8List> _navFadeBottomCache = <int, Uint8List>{};

  static Uint8List _navFadeBytes(int width, {required bool bottom}) {
    final cache = bottom ? _navFadeBottomCache : _navFadeTopCache;
    return cache.putIfAbsent(width, () => _navFadePixels(width, bottom));
  }

  static Uint8List _navFadePixels(int width, bool bottom) {
    const height = _navFadeHeight;
    const radius = _navFadeRadius;
    final bayer = <List<int>>[
      <int>[0, 8, 2, 10],
      <int>[12, 4, 14, 6],
      <int>[3, 11, 1, 9],
      <int>[7, 15, 13, 5],
    ];
    final out = Uint8List(width * height);
    for (var y = 0; y < height; y++) {
      final t = y / (height - 1);
      final raw = bottom ? t : 1 - t;
      final eased = raw * raw * (3 - 2 * raw);
      for (var x = 0; x < width; x++) {
        var inside = true;
        if (!bottom && y < radius) {
          if (x < radius) {
            final dx = radius - x;
            final dy = radius - y;
            if (dx * dx + dy * dy > radius * radius) inside = false;
          } else if (x >= width - radius) {
            final dx = x - (width - radius - 1);
            final dy = radius - y;
            if (dx * dx + dy * dy > radius * radius) inside = false;
          }
        } else if (bottom && y >= height - radius) {
          final dy = y - (height - radius - 1);
          if (x < radius) {
            final dx = radius - x;
            if (dx * dx + dy * dy > radius * radius) inside = false;
          } else if (x >= width - radius) {
            final dx = x - (width - radius - 1);
            if (dx * dx + dy * dy > radius * radius) inside = false;
          }
        }
        final threshold = (bayer[y % 4][x % 4] + 0.5) / 16;
        final on = inside && eased > threshold;
        out[y * width + x] = on ? 255 : 0;
      }
    }
    return out;
  }

  final GlassesService _glasses;
  final ImageLoader _imageLoader;
  final GlassesImageFilter _imageFilter;
  final Map<String, Uint8List> _filteredImages = <String, Uint8List>{};
  HudLayoutConfig _layout = const HudLayoutConfig();
  StreamSubscription<GlassesInputEvent>? _subscription;

  // Wired by AppState.
  SavedTask Function()? onCreateDraftTask;
  void Function(String taskId)? onDiscardDraftTask;
  Future<void> Function(String taskId, String prompt)? onSendNewTask;
  Future<void> Function(String taskId, String prompt)? onSendFollowUp;
  void Function()? onStopWorkingTask;
  void Function()? onMicStart;
  void Function()? onMicStop;
  String Function()? currentModelTier;
  void Function(String tierId)? onSelectModelTier;
  bool _modelPickerOpen = false;
  int _modelPickerIndex = 0;

  List<SavedTask> _tasks = const <SavedTask>[];
  int _taskIndex = 0;
  List<AutumnRow> _rows = const <AutumnRow>[];
  int _rowIndex = 0;
  HudEntryData? _entryData;
  HudScreen _screen = HudScreen.tasks;
  String? _outputKind;
  AutumnSchema? _outputSchema;
  _EntryMode _entryMode = _EntryMode.headerText;
  String? _entryImageUrl;
  bool _resultsHasImageLayout = false;
  String? _resultsPreviewImageUrl;
  bool _previewExpanded = false;
  bool _open = false;
  bool _busy = false;

  String? _draftTaskId;
  _ComposerPhase? _draftPhase;
  String? _draftPrompt;

  String? _workingTaskId;
  int _workingTick = 0;
  Timer? _workingTimer;
  Timer? _dividerTimer;
  Timer? _chatTimer;
  int _chatTimerSeconds = 0;
  int _dividerStep = 0;
  int _composeDividerStep = 0;
  bool _chatFooterUpdating = false;
  bool _composeFooterUpdating = false;
  bool _chatWorkingDividerRendered = false;

  bool _chatComposerOpen = false;
  _ComposerPhase? _composerPhase;
  String? _composerPrompt;
  int _composerSelection = 0;
  int _composeContentLineCount = 0;
  String? _chatTaskId;
  List<String> _chatLines = const <String>[];

  bool _voiceActive = false;
  bool _voiceForDraft = false;
  String? _voiceDemoPrompt;
  String? _voiceText;
  Timer? _voiceFirstTimer;
  Timer? _voiceFullTimer;

  HudScreen get screen => _screen;
  bool get isOpen => _open;
  List<SavedTask> get tasks => _tasks;
  int get taskIndex => _taskIndex;
  List<AutumnRow> get rows => _rows;
  int get rowIndex => _rowIndex;
  String? get outputKind => _outputKind;
  HudLayoutConfig get layout => _layout;
  bool get chatComposerOpen => _chatComposerOpen;
  bool get working => _workingTaskId != null;
  int get chatTimerSeconds => _chatTimerSeconds;

  AutumnRow? get _row =>
      _rows.isEmpty ? null : _rows[_rowIndex.clamp(0, _rows.length - 1)];

  String _entryBodyText() => entryBodyText(_entryData?.lines ?? const <String>[]);

  SavedTask? get _chatTask => _chatTaskId == null ? null : _taskById(_chatTaskId!);

  SavedTask? _taskById(String id) {
    for (final item in _tasks) {
      if (item.id == id) return item;
    }
    return null;
  }

  bool _isWorking(String? id) =>
      id != null && _workingTaskId != null && _workingTaskId == id;

  void setLayout(HudLayoutConfig layout) {
    _layout = layout;
  }

  Future<void> refreshLayout() async {
    if (!_open) return;
    for (var attempt = 0; attempt < 3 && _busy; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (_busy || !_open) return;
    if (_screen == HudScreen.tasks) {
      await _push(_taskContainers(), rebuild: true);
    } else if (_screen == HudScreen.results) {
      await _pushResultPage(rebuild: true);
    } else if (_screen == HudScreen.chat) {
      await _pushPage(_chatPage(), rebuild: true);
    }
  }

  Future<void> openTasks(
    List<SavedTask> tasks, {
    String? activeTaskId,
  }) async {
    _tasks = List<SavedTask>.from(tasks);
    _taskIndex = _taskIndexFor(activeTaskId);
    _draftTaskId = null;
    _draftPhase = null;
    _draftPrompt = null;
    _stopVoice();
    _resetChatState();
    _rows = const <AutumnRow>[];
    _outputKind = null;
    _outputSchema = null;
    _rowIndex = 0;
    _resetEntry();
    _screen = HudScreen.tasks;

    await _push(_taskContainers(), rebuild: _open);
    _open = true;
  }

  Future<void> showTaskResults(
    List<SavedTask> tasks, {
    required String taskId,
    int rowIndex = 0,
  }) async {
    _tasks = List<SavedTask>.from(tasks);
    _taskIndex = _taskIndexFor(taskId);
    _draftTaskId = null;
    _draftPhase = null;
    _draftPrompt = null;
    _stopVoice();
    _resetChatState();
    final item = _tasks[_taskIndex];
    _rows = item.rows;
    _outputKind = item.outputKind;
    _outputSchema = item.schema;
    _rowIndex = _rows.isEmpty ? 0 : rowIndex.clamp(0, _rows.length - 1);
    _resetEntry();
    _screen = HudScreen.results;

    final rebuild = _open;
    await _pushResultPage(rebuild: rebuild);
    _open = true;
  }

  Future<void> open({
    List<AutumnRow>? rows,
    int index = 0,
    String? kind,
    AutumnSchema? schema,
  }) async {
    _tasks = const <SavedTask>[];
    _taskIndex = 0;
    _resetChatState();
    if (rows != null) _rows = rows;
    _outputKind = kind;
    _outputSchema = schema;
    _rowIndex = _rows.isEmpty ? 0 : index.clamp(0, _rows.length - 1);
    _resetEntry();
    _screen = HudScreen.results;

    await _pushResultPage(rebuild: _open);
    _open = true;
  }

  Future<void> showResults(
    List<AutumnRow> rows, {
    int index = 0,
    String? kind,
    AutumnSchema? schema,
  }) async {
    _tasks = const <SavedTask>[];
    _taskIndex = 0;
    _resetChatState();
    _rows = rows;
    _outputKind = kind;
    _outputSchema = schema;
    _rowIndex = rows.isEmpty ? 0 : index.clamp(0, rows.length - 1);
    _resetEntry();
    _screen = HudScreen.results;

    if (_open) {
      await _pushResultPage(rebuild: true);
    } else {
      await open(rows: rows, index: index, kind: kind, schema: schema);
    }
  }

  Future<void> close() async {
    if (!_open) return;
    _stopVoice();
    _stopWorkingTimer();
    _stopDividerTimer();
    _stopChatTimer();
    await _glasses.shutdownPage();
    _open = false;
  }

  Future<void> dispose() async {
    _stopVoice();
    _stopWorkingTimer();
    _stopDividerTimer();
    _stopChatTimer();
    await _subscription?.cancel();
    _imageLoader.dispose();
  }

  void _resetChatState() {
    _previewExpanded = false;
    _stopDividerTimer();
    _stopChatTimer();
    _chatTimerSeconds = 0;
    _chatComposerOpen = false;
    _composerPhase = null;
    _composerPrompt = null;
    _composerSelection = 0;
    _composeContentLineCount = 0;
    _chatTaskId = null;
    _chatLines = const <String>[];
    _dividerStep = 0;
    _composeDividerStep = 0;
    _chatWorkingDividerRendered = false;
  }

  void _stopVoice() {
    _voiceFirstTimer?.cancel();
    _voiceFullTimer?.cancel();
    _voiceFirstTimer = null;
    _voiceFullTimer = null;
    _voiceActive = false;
    _voiceText = null;
    _voiceDemoPrompt = null;
    _voiceForDraft = false;
  }

  void _stopWorkingTimer() {
    _workingTimer?.cancel();
    _workingTimer = null;
  }

  bool get _workingDividerActive =>
      _open &&
      !_modelPickerOpen &&
      _screen == HudScreen.chat &&
      !_chatComposerOpen &&
      _isWorking(_chatTaskId);

  bool get _composeListeningDividerActive =>
      _open &&
      !_modelPickerOpen &&
      _screen == HudScreen.chat &&
      _chatComposerOpen &&
      _composerPhase == _ComposerPhase.listening;

  bool get _dividerActive =>
      _workingDividerActive || _composeListeningDividerActive;

  void _stopDividerTimer() {
    _dividerTimer?.cancel();
    _dividerTimer = null;
  }

  void _syncDividerTimer() {
    if (!_dividerActive) {
      _stopDividerTimer();
      return;
    }
    if (_dividerTimer != null) return;
    _scheduleDividerTick(const Duration(milliseconds: 100));
  }

  void _scheduleDividerTick(Duration delay) {
    _dividerTimer?.cancel();
    _dividerTimer = Timer(delay, () => unawaited(_tickDivider()));
  }

  Future<void> _tickDivider() async {
    _dividerTimer = null;
    if (!_dividerActive) return;
    if (_busy) {
      _scheduleDividerTick(const Duration(milliseconds: 50));
      return;
    }
    final stopwatch = Stopwatch()..start();
    if (_workingDividerActive && !_chatFooterUpdating) {
      _dividerStep = (_dividerStep + 1) % hudWorkingDividerSteps;
      await _refreshChatFooter();
    }
    if (_composeListeningDividerActive && !_composeFooterUpdating) {
      _composeDividerStep =
          (_composeDividerStep + 1) % composeListeningDividerSteps;
      await _refreshComposerFooter();
    }
    if (!_dividerActive) return;
    final remaining = 100 - stopwatch.elapsedMilliseconds;
    _scheduleDividerTick(
      Duration(milliseconds: remaining < 16 ? 16 : remaining),
    );
  }

  Future<void> _refreshChatFooter() async {
    if (_chatFooterUpdating) return;
    _chatFooterUpdating = true;
    try {
      await _updateContainerSafe(
        _chatFooterId,
        'chat-footer',
        _chatFooterFrameText(),
      );
    } finally {
      _chatFooterUpdating = false;
    }
  }

  void _stopChatTimer() {
    _chatTimer?.cancel();
    _chatTimer = null;
  }

  void _syncChatTimer() {
    if (_open && _screen == HudScreen.chat) {
      if (_chatTimer != null) return;
      _chatTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!_open || _screen != HudScreen.chat) {
          _stopChatTimer();
          return;
        }
        _chatTimerSeconds++;
        if (!_chatComposerOpen) {
          unawaited(_refreshChatFooter());
        }
      });
    } else {
      _stopChatTimer();
    }
  }

  void _syncWorkingTimer() {
    if (_workingTaskId != null && _open) {
      if (_workingTimer != null) return;
      _workingTimer = Timer.periodic(const Duration(milliseconds: 550), (_) {
        if (!_open || _workingTaskId == null) return;
        _workingTick++;
        unawaited(_refreshWorkingTick());
      });
    } else {
      _stopWorkingTimer();
    }
  }

  Future<void> _refreshWorkingTick() async {
    if (_screen == HudScreen.tasks && _draftTaskId == null) {
      await _updateContainerSafe(
        _previewId,
        'preview',
        _taskPreviewText(),
      );
    }
  }

  Future<void> _updateContainerSafe(
    int id,
    String name,
    String content,
  ) async {
    try {
      await _glasses.updateText(
        containerId: id,
        containerName: name,
        content: content,
      );
    } catch (_) {}
  }

  Future<void> updateTasks(
    List<SavedTask> tasks, {
    String? workingTaskId,
    bool working = false,
  }) async {
    _tasks = List<SavedTask>.from(tasks);
    if (_tasks.isEmpty) {
      _taskIndex = 0;
    } else {
      _taskIndex = _taskIndex.clamp(0, _tasks.length - 1);
    }
    if (workingTaskId != null) {
      _workingTaskId = workingTaskId;
      _workingTick = 0;
    } else if (!working) {
      _workingTaskId = null;
    }
    _syncWorkingTimer();
    if (!_open) return;
    if (_screen == HudScreen.tasks && _draftTaskId == null) {
      await _refreshTasksView();
    } else if (_screen == HudScreen.chat) {
      await _refreshChatView();
    } else if (_screen == HudScreen.results && _tasks.isNotEmpty) {
      final item = _tasks[_taskIndex];
      if (item.rows.length != _rows.length) {
        _rows = item.rows;
        _outputKind = item.outputKind;
        _outputSchema = item.schema;
        _rowIndex = _rows.isEmpty ? 0 : _rowIndex.clamp(0, _rows.length - 1);
        await _pushResultPage(rebuild: true);
      }
    }
    _syncDividerTimer();
  }

  Future<void> _refreshTasksView() async {
    await _updateContainerSafe(_navId, 'nav', _taskNavText());
    await _updateContainerSafe(_previewId, 'preview', _taskPreviewText());
  }

  Future<void> _refreshChatView() async {
    final item = _chatTask;
    if (item == null) return;
    _rebuildChatLines(item);
    if (_chatComposerOpen) {
      await _updateContainerSafe(_chatId, 'chat', _chatBackground());
    } else if (_isWorking(item.id) != _chatWorkingDividerRendered) {
      if (_isWorking(item.id)) _dividerStep = 0;
      await _pushPage(_chatPage(), rebuild: true);
    } else {
      await _updateContainerSafe(_chatId, 'chat', _chatPageText());
      await _refreshChatFooter();
    }
    _syncDividerTimer();
  }

  void _handle(GlassesInputEvent event) {
    if (!_open || _busy) return;
    if (event.kind == GlassesEventKind.menu) {
      if (_modelPickerOpen) return;
      _handleMenu(event.type);
      return;
    }

    final isClick =
        event.kind == GlassesEventKind.system && event.type == 0;
    final isDouble =
        event.kind == GlassesEventKind.system && event.type == 3;
    final isUp = event.kind == GlassesEventKind.text && event.type == 1;
    final isDown = event.kind == GlassesEventKind.text && event.type == 2;
    final isLong = event.kind == GlassesEventKind.system && event.type == 9;
    final isLongRelease =
        event.kind == GlassesEventKind.system && event.type == 10;

    if (_modelPickerOpen) {
      _handleModelPickerInput(
        isClick: isClick,
        isDouble: isDouble,
        isUp: isUp,
        isDown: isDown,
      );
      return;
    }

    switch (_screen) {
      case HudScreen.tasks:
        if (_draftTaskId != null) {
          if (_draftPhase == _ComposerPhase.listening) {
            if (isClick) {
              _finalizeDraft();
            } else if (isDouble) {
              _cancelDraft();
            }
          } else if (_draftPhase == _ComposerPhase.review) {
            if (isClick) {
              _sendDraft();
            } else if (isDouble) {
              _restartDraftVoice();
            }
          }
          return;
        }
        if (isUp) {
          _moveTask(-1);
        } else if (isDown) {
          _moveTask(1);
        } else if (isClick) {
          unawaited(_openTaskResults());
        }
        break;
      case HudScreen.results:
        if (isUp) {
          if (_previewExpanded) {
            unawaited(_advancePreviewEntry(-1));
          } else {
            _moveRow(-1);
          }
        } else if (isDown) {
          if (_previewExpanded) {
            unawaited(_advancePreviewEntry(1));
          } else {
            _moveRow(1);
          }
        } else if (isClick) {
          if (_rows.isEmpty && _tasks.isNotEmpty) {
            unawaited(_openChat());
          } else if (!_previewExpanded) {
            _previewExpanded = true;
            unawaited(_pushResultPage(rebuild: true));
          } else {
            unawaited(_openEntry());
          }
        } else if (isDouble) {
          if (_previewExpanded) {
            _previewExpanded = false;
            unawaited(_pushResultPage(rebuild: true));
          } else if (_tasks.isNotEmpty) {
            unawaited(_backToTasks());
          }
        }
        break;
      case HudScreen.entry:
        if (isDown) {
          unawaited(_nextEntry());
        } else if (isClick) {
          unawaited(_openChat());
        } else if (isDouble) {
          unawaited(_backToResults());
        }
        break;
      case HudScreen.chat:
        _handleChatInput(
          isClick: isClick,
          isDouble: isDouble,
          isUp: isUp,
          isDown: isDown,
          isLong: isLong,
          isLongRelease: isLongRelease,
        );
        break;
    }
  }

  void _handleMenu(int itemId) {
    if (itemId == _menuNewTaskId) {
      if (_draftTaskId != null) return;
      _screen = HudScreen.tasks;
      _rows = const <AutumnRow>[];
      _outputKind = null;
      _outputSchema = null;
      _rowIndex = 0;
      _resetEntry();
      _resetChatState();
      _startNewTaskDraft();
      return;
    }
    if (itemId == _menuSelectModelId) {
      unawaited(_openModelPicker());
    }
  }

  Future<void> _openModelPicker() async {
    if (_busy) return;
    final current = currentModelTier?.call() ?? autumnModelTiers.first.id;
    final index = autumnModelTiers.indexWhere((tier) => tier.id == current);
    _modelPickerIndex = index < 0 ? 0 : index;
    _modelPickerOpen = true;
    await _pushPage(_modelPickerPage(), rebuild: true);
  }

  void _handleModelPickerInput({
    required bool isClick,
    required bool isDouble,
    required bool isUp,
    required bool isDown,
  }) {
    if (isUp) {
      unawaited(_moveModelPicker(-1));
    } else if (isDown) {
      unawaited(_moveModelPicker(1));
    } else if (isClick) {
      final tier = autumnModelTiers[_modelPickerIndex];
      _modelPickerOpen = false;
      onSelectModelTier?.call(tier.id);
      unawaited(_refreshMenuPage());
    } else if (isDouble) {
      _modelPickerOpen = false;
      unawaited(_refreshMenuPage());
    }
  }

  Future<void> _moveModelPicker(int delta) async {
    if (_busy || !_modelPickerOpen) return;
    _modelPickerIndex =
        (_modelPickerIndex + delta) % autumnModelTiers.length;
    if (_modelPickerIndex < 0) _modelPickerIndex += autumnModelTiers.length;
    _busy = true;
    try {
      await _glasses.updateText(
        containerId: _modelPickerId,
        containerName: 'model-picker',
        content: _modelPickerText(),
      );
    } finally {
      _busy = false;
    }
  }

  String _modelPickerText() {
    final current = currentModelTier?.call() ?? autumnModelTiers.first.id;
    final lines = <String>[];
    for (var i = 0; i < autumnModelTiers.length; i++) {
      final tier = autumnModelTiers[i];
      final marker = i == _modelPickerIndex ? '> ' : '   ';
      final label = tier.id == current ? '[${tier.label}]' : tier.label;
      lines.add('$marker$label');
    }
    return lines.join('\n');
  }

  HudPage _modelPickerPage() {
    return HudPage(
      textContainers: <HudTextContainer>[
        HudTextContainer(
          id: _modelPickerId,
          name: 'model-picker',
          x: 150,
          y: 24,
          width: 276,
          height: 240,
          content: _modelPickerText(),
          capture: true,
          borderWidth: 1,
          borderColor: 8,
          borderRadius: 4,
          padding: 6,
        ),
      ],
      menuItems: _menuItems(),
    );
  }

  Future<void> _refreshMenuPage() async {
    if (_busy) return;
    switch (_screen) {
      case HudScreen.tasks:
        await _push(_taskContainers(), rebuild: true);
        break;
      case HudScreen.results:
        await _pushResultPage(rebuild: true);
        break;
      case HudScreen.entry:
        final data = _entryData;
        if (data == null) return;
        _busy = true;
        try {
          final image = await _loadEntryImage(data);
          await _renderEntryPage(data, image: image, rebuild: true);
        } finally {
          _busy = false;
        }
        break;
      case HudScreen.chat:
        await _pushPage(_chatPage(), rebuild: true);
        break;
    }
  }

  void _handleChatInput({
    required bool isClick,
    required bool isDouble,
    required bool isUp,
    required bool isDown,
    required bool isLong,
    required bool isLongRelease,
  }) {
    if (_chatComposerOpen) {
      if (_composerPhase == _ComposerPhase.listening) {
        if (isLongRelease) {
          _finishChatVoice();
        } else if (isDouble) {
          _cancelChatComposer();
        }
        return;
      }
      if (_composerPhase == _ComposerPhase.review) {
        if (isDown && _composerSelection != 1) {
          _composerSelection = 1;
          unawaited(_refreshComposerFooter());
        } else if (isUp && _composerSelection != 0) {
          _composerSelection = 0;
          unawaited(_refreshComposerFooter());
        } else if (isClick) {
          if (_composerSelection == 1) {
            _cancelChatComposer();
          } else {
            _sendChatComposer();
          }
        } else if (isDouble) {
          _cancelChatComposer();
        }
      }
      return;
    }
    final working = _isWorking(_chatTaskId);
    if (isLong) {
      if (working) {
        onStopWorkingTask?.call();
      } else {
        _openChatComposer();
      }
      return;
    }
    if (isDouble) {
      unawaited(_backFromChat());
    }
  }

  void _startNewTaskDraft() {
    final draft = onCreateDraftTask?.call();
    if (draft == null) return;
    if (!_tasks.any((item) => item.id == draft.id)) {
      _tasks = <SavedTask>[draft, ..._tasks];
    }
    _taskIndex = 0;
    _draftTaskId = draft.id;
    _draftPhase = _ComposerPhase.listening;
    _draftPrompt = null;
    _startVoice(
      prompt: _demoNewTaskPrompt,
      forDraft: true,
    );
    unawaited(_push(_taskContainers(), rebuild: true));
  }

  void _cancelDraft() {
    final id = _draftTaskId;
    _stopVoice();
    onMicStop?.call();
    _draftTaskId = null;
    _draftPhase = null;
    _draftPrompt = null;
    if (id != null) {
      _tasks = _tasks.where((item) => item.id != id).toList();
      onDiscardDraftTask?.call(id);
    }
    _taskIndex = 0;
    unawaited(_push(_taskContainers(), rebuild: true));
  }

  void _finalizeDraft() {
    if (_draftPhase != _ComposerPhase.listening) return;
    _voiceFirstTimer?.cancel();
    _voiceFullTimer?.cancel();
    _voiceActive = false;
    onMicStop?.call();
    final prompt = (_voiceText?.trim().isNotEmpty ?? false)
        ? _voiceText!.trim()
        : (_voiceDemoPrompt ?? _demoNewTaskPrompt);
    _draftPrompt = prompt;
    _draftPhase = _ComposerPhase.review;
    unawaited(_refreshDraftPreview());
  }

  void _restartDraftVoice() {
    if (_draftPhase != _ComposerPhase.review) return;
    _draftPrompt = null;
    _draftPhase = _ComposerPhase.listening;
    _startVoice(prompt: _demoNewTaskPrompt, forDraft: true);
    unawaited(_refreshDraftPreview());
  }

  void _sendDraft() {
    final id = _draftTaskId;
    final prompt = _draftPrompt?.trim() ?? '';
    if (id == null || prompt.isEmpty) return;
    _stopVoice();
    onMicStop?.call();
    _draftTaskId = null;
    _draftPhase = null;
    _draftPrompt = null;
    _workingTaskId = id;
    _workingTick = 0;
    _syncWorkingTimer();
    unawaited(onSendNewTask?.call(id, prompt) ?? Future<void>.value());
    unawaited(_push(_taskContainers(), rebuild: true));
  }

  Future<void> _refreshDraftPreview() async {
    await _updateContainerSafe(
      _previewId,
      'preview',
      _taskPreviewText(),
    );
  }

  void _startVoice({required String prompt, required bool forDraft}) {
    _stopVoice();
    _voiceActive = true;
    _voiceForDraft = forDraft;
    _voiceDemoPrompt = prompt;
    _voiceText = '';
    onMicStart?.call();
    final words = prompt.trim().split(RegExp(r'\s+'));
    final first = words.take(2).join(' ');
    _voiceFirstTimer = Timer(const Duration(milliseconds: 450), () {
      if (!_voiceActive) return;
      _voiceText = first;
      unawaited(_refreshVoiceView());
    });
    _voiceFullTimer = Timer(const Duration(milliseconds: 1050), () {
      if (!_voiceActive) return;
      _voiceText = prompt;
      unawaited(_refreshVoiceView());
    });
  }

  Future<void> _refreshVoiceView() async {
    if (_voiceForDraft && _draftTaskId != null) {
      await _updateContainerSafe(
        _previewId,
        'preview',
        _taskPreviewText(),
      );
      return;
    }
    if (_chatComposerOpen && _composerPhase == _ComposerPhase.listening) {
      await _refreshComposerContent();
    }
  }

  void _openChatComposer() {
    _chatComposerOpen = true;
    _composerPhase = _ComposerPhase.listening;
    _composeDividerStep = 0;
    _composerPrompt = null;
    _composerSelection = 0;
    _startVoice(prompt: _demoFollowUpPrompt, forDraft: false);
    unawaited(_pushPage(_chatPage(), rebuild: true));
  }

  void _finishChatVoice() {
    if (_composerPhase != _ComposerPhase.listening) return;
    _voiceFirstTimer?.cancel();
    _voiceFullTimer?.cancel();
    _voiceActive = false;
    onMicStop?.call();
    final prompt = (_voiceText?.trim().isNotEmpty ?? false)
        ? _voiceText!.trim()
        : (_voiceDemoPrompt ?? _demoFollowUpPrompt);
    _composerPrompt = prompt;
    _composerPhase = _ComposerPhase.review;
    _composerSelection = 0;
    unawaited(_refreshComposer());
  }

  void _cancelChatComposer() {
    _stopVoice();
    onMicStop?.call();
    _chatComposerOpen = false;
    _composerPhase = null;
    _composerPrompt = null;
    _composerSelection = 0;
    unawaited(_pushPage(_chatPage(), rebuild: true));
  }

  void _sendChatComposer() {
    final task = _chatTask;
    final prompt = _composerPrompt?.trim() ?? '';
    if (task == null || prompt.isEmpty) return;
    _stopVoice();
    onMicStop?.call();
    _chatComposerOpen = false;
    _composerPhase = null;
    _composerPrompt = null;
    _composerSelection = 0;
    _workingTaskId = task.id;
    _workingTick = 0;
    _dividerStep = 0;
    _syncWorkingTimer();
    unawaited(onSendFollowUp?.call(task.id, prompt) ?? Future<void>.value());
    _rebuildChatLines(task);
    unawaited(_pushPage(_chatPage(), rebuild: true));
  }

  Future<void> _refreshComposer() async {
    await _pushPage(_chatPage(), rebuild: true);
  }

  Future<void> _refreshComposerContent() async {
    final lines = _composeContentLines();
    if (lines.length != _composeContentLineCount) {
      await _pushPage(_chatPage(), rebuild: true);
      return;
    }
    await _updateContainerSafe(
      _composeId,
      'compose',
      lines.join('\n'),
    );
  }

  Future<void> _refreshComposerFooter() async {
    if (_composeFooterUpdating) return;
    _composeFooterUpdating = true;
    try {
      await _updateContainerSafe(
        _composeFooterId,
        'compose-footer',
        _composeFooterText(),
      );
    } finally {
      _composeFooterUpdating = false;
    }
  }

  List<String> _composeContentLines() {
    if (_composerPhase == _ComposerPhase.listening) {
      return composeListeningLines(_voiceText ?? '');
    }
    return composeReviewLines(_composerPrompt ?? '');
  }

  int _composeFooterLineCount() {
    return _composerPhase == _ComposerPhase.listening ? 2 : 3;
  }

  String _composeFooterText() {
    if (_composerPhase == _ComposerPhase.listening) {
      return composeListeningFooter(dividerStep: _composeDividerStep);
    }
    return composeReviewFooter(
      cancelSelected: _composerSelection == 1,
    );
  }

  Future<void> _openChat() async {
    if (_tasks.isEmpty) return;
    final item = _tasks[_taskIndex.clamp(0, _tasks.length - 1)];
    _chatTaskId = item.id;
    _chatComposerOpen = false;
    _composerPhase = null;
    _composerPrompt = null;
    _composerSelection = 0;
    _composeDividerStep = 0;
    _rebuildChatLines(item);
    _screen = HudScreen.chat;
    _chatTimerSeconds = 0;
    _syncChatTimer();
    await _pushPage(_chatPage(), rebuild: true);
  }

  void _rebuildChatLines(SavedTask item) {
    final responses = <String>[
      for (final response in item.responses)
        if (response.trim().isNotEmpty) response.trim(),
    ];
    if (responses.isEmpty) {
      final answer = item.answer?.trim();
      final message = item.lastMessage?.trim();
      if (answer != null && answer.isNotEmpty) {
        responses.add(answer);
      } else if (message != null && message.isNotEmpty) {
        responses.add(message);
      }
    }
    _chatLines = chatContentLines(
      prompts: item.prompts,
      responses: responses,
    );
  }

  Future<void> _backFromChat() async {
    final task = _chatTask;
    _stopVoice();
    onMicStop?.call();
    _resetChatState();
    if (task == null || _tasks.isEmpty) {
      _screen = HudScreen.tasks;
      await _push(_taskContainers(), rebuild: true);
      return;
    }
    _taskIndex = _tasks.indexWhere((item) => item.id == task.id);
    if (_taskIndex < 0) _taskIndex = 0;
    _rows = task.rows;
    _outputKind = task.outputKind;
    _outputSchema = task.schema;
    _rowIndex = 0;
    _resetEntry();
    _screen = HudScreen.results;
    await _pushResultPage(rebuild: true);
  }

  String _chatPageText() => chatPageText(_chatLines);

  String _chatFooterText() {
    return chatFooterText(
      working: _isWorking(_chatTaskId),
      elapsedSeconds: _chatTimerSeconds,
      dividerStep: _dividerStep,
    );
  }

  String _chatFooterFrameText() {
    return '${'\n' * _chatFooterBlankLines}${_chatFooterText()}';
  }

  String _chatHintText() {
    return chatHintText(working: _isWorking(_chatTaskId));
  }

  String _chatBackground() {
    if (_chatLines.isEmpty) return '';
    final start =
        _chatLines.length > 4 ? _chatLines.length - 4 : 0;
    return chatBackgroundText(_chatLines.sublist(start));
  }

  ({int top, int height, int footerY, int footerHeight}) _composeGeometry(
    List<String> contentLines,
    int footerLines,
  ) {
    final totalLines = contentLines.length + footerLines;
    final composeHeight = _composeChromePx + totalLines * _composeLinePx;
    final composeTop = _composeBottom - composeHeight;
    final footerLift =
        _composerPhase == _ComposerPhase.listening ? _composeFooterLiftPx : 0;
    final footerY =
        composeTop + 4 + contentLines.length * _composeLinePx - footerLift;
    final footerHeight = footerLines * _composeLinePx;
    return (
      top: composeTop,
      height: composeHeight,
      footerY: footerY,
      footerHeight: footerHeight,
    );
  }

  HudPage _chatPage() {
    return HudPage(
      textContainers: _chatContainers(),
      menuItems: _menuItems(),
    );
  }

  List<HudTextContainer> _chatContainers() {
    if (_chatComposerOpen) {
      final contentLines = _composeContentLines();
      final footerLines = _composeFooterLineCount();
      final geometry = _composeGeometry(contentLines, footerLines);
      final composeHeight = geometry.height;
      final composeTop = geometry.top;
      final footerY = geometry.footerY;
      final footerHeight = geometry.footerHeight;
      _composeContentLineCount = contentLines.length;
      return <HudTextContainer>[
        HudTextContainer(
          id: _chatId,
          name: 'chat',
          x: 0,
          y: 0,
          width: HudLayout.canvasWidth,
          height: HudLayout.canvasHeight,
          content: _chatBackground(),
          borderWidth: 0,
          borderColor: 8,
          borderRadius: 12,
          padding: 6,
          textColor: 2,
          zOrder: 0,
        ),
        HudTextContainer(
          id: _composeId,
          name: 'compose',
          x: _composeX,
          y: composeTop,
          width: _composeWidth,
          height: composeHeight,
          content: contentLines.join('\n'),
          capture: true,
          borderWidth: 1,
          borderColor: 8,
          borderRadius: 12,
          padding: 3,
          textColor: 4,
          zOrder: 1,
        ),
        HudTextContainer(
          id: _composeFooterId,
          name: 'compose-footer',
          x: _composeFooterX,
          y: footerY,
          width: _composeFooterWidth,
          height: footerHeight,
          content: _composeFooterText(),
          padding: 0,
          textColor: _composerPhase == _ComposerPhase.listening ? 1 : 4,
          zOrder: 2,
        ),
      ];
    }
    final working = _isWorking(_chatTaskId);
    _chatWorkingDividerRendered = working;
    final hint = _chatHintText();
    final hintWidth = g2TextWidthPx(hint);
    final hintX = HudLayout.canvasWidth - _chatFooterPadding - hintWidth;
    return <HudTextContainer>[
      HudTextContainer(
        id: _chatId,
        name: 'chat',
        x: 0,
        y: 0,
        width: HudLayout.canvasWidth,
        height: _chatFooterTop,
        content: _chatPageText(),
        capture: true,
        borderWidth: 0,
        borderColor: 8,
        borderRadius: 0,
        padding: 6,
        textColor: 4,
        zOrder: 0,
      ),
      HudTextContainer(
        id: _chatFooterId,
        name: 'chat-footer',
        x: 0,
        y: 0,
        width: HudLayout.canvasWidth,
        height: HudLayout.canvasHeight,
        content: _chatFooterFrameText(),
        padding: _chatFooterPadding,
        borderWidth: 1,
        borderColor: 8,
        borderRadius: 12,
        textColor: 2,
        zOrder: 1,
      ),
      HudTextContainer(
        id: _chatHintId,
        name: 'chat-hint',
        x: hintX,
        y: _chatFooterTop + _chatLinePx,
        width: hintWidth,
        height: _chatLinePx,
        content: hint,
        padding: 0,
        textColor: 1,
        zOrder: 2,
      ),
    ];
  }

  int _taskIndexFor(String? taskId) {
    if (_tasks.isEmpty) return 0;
    if (taskId != null) {
      final index = _tasks.indexWhere((item) => item.id == taskId);
      if (index >= 0) return index;
    }
    return 0;
  }

  void _moveTask(int delta) {
    if (_draftTaskId != null) return;
    if (_tasks.isEmpty) return;
    if (_tasks.length < 2) return;
    _taskIndex = (_taskIndex + delta) % _tasks.length;
    if (_taskIndex < 0) _taskIndex += _tasks.length;
    unawaited(_updateTaskSelection());
  }

  Future<void> _updateTaskSelection() async {
    if (_busy) return;
    _busy = true;
    try {
      await Future.wait(<Future<void>>[
        _glasses.updateText(
          containerId: _navId,
          containerName: 'nav',
          content: _taskNavText(),
        ),
        _glasses.updateText(
          containerId: _previewId,
          containerName: 'preview',
          content: _taskPreviewText(),
        ),
      ]);
    } finally {
      _busy = false;
    }
  }

  Future<void> _openTaskResults() async {
    if (_tasks.isEmpty || _busy) return;
    final item = _tasks[_taskIndex.clamp(0, _tasks.length - 1)];
    if (item.rows.isEmpty && (item.hasPrompted || _isWorking(item.id))) {
      _chatTaskId = item.id;
      _rebuildChatLines(item);
      _screen = HudScreen.chat;
      _chatTimerSeconds = 0;
      _syncChatTimer();
      await _pushPage(_chatPage(), rebuild: true);
      return;
    }
    _rows = item.rows;
    _outputKind = item.outputKind;
    _outputSchema = item.schema;
    _rowIndex = 0;
    _resetEntry();
    _screen = HudScreen.results;
    await _pushResultPage(rebuild: true);
  }

  Future<void> _backToTasks() async {
    _rows = const <AutumnRow>[];
    _outputKind = null;
    _outputSchema = null;
    _rowIndex = 0;
    _resetEntry();
    _resetChatState();
    _screen = HudScreen.tasks;
    await _push(_taskContainers(), rebuild: true);
  }

  Future<void> _advancePreviewEntry(int delta) async {
    if (_busy || _rows.length < 2) return;
    _rowIndex = (_rowIndex + delta) % _rows.length;
    if (_rowIndex < 0) _rowIndex += _rows.length;
    _previewExpanded = true;
    await _updateSelection();
  }

  void _moveRow(int delta) {
    if (_rows.length < 2) return;
    _rowIndex = (_rowIndex + delta) % _rows.length;
    if (_rowIndex < 0) _rowIndex += _rows.length;
    _previewExpanded = false;
    unawaited(_updateSelection());
  }

  Future<void> _updateSelection() async {
    if (_busy) return;
    _busy = true;
    try {
      final data = _previewEntryData();
      final image = data.images.isEmpty ? null : data.images.first;
      final hasImage = image != null;
      if (hasImage != _resultsHasImageLayout) {
        final page = await _buildResultPage();
        await _renderHudPage(page, rebuild: true);
        return;
      }
      final header = _previewHeaderText(data, withImage: hasImage);
      await Future.wait(<Future<void>>[
        _glasses.updateText(
          containerId: _navId,
          containerName: 'nav',
          content: _navText(),
        ),
        _glasses.updateText(
          containerId: _previewHeaderId,
          containerName: 'previewhdr',
          content: header,
        ),
        _glasses.updateText(
          containerId: _previewId,
          containerName: 'preview',
          content: _previewBodyText(data),
        ),
      ]);
      if (hasImage && image.url != _resultsPreviewImageUrl) {
        final loaded = await _loadImageString(
          image.url,
          kind: data.isCompany ? GlassesImageKind.logo : GlassesImageKind.face,
        );
        _resultsPreviewImageUrl = image.url;
        if (loaded != null) await _updatePreviewImage(loaded);
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _openEntry() async {
    if (_busy) return;
    final row = _row;
    if (row == null) return;
    final data = entryDataForRow(
      row,
      kind: _outputKind,
      schema: _outputSchema,
    );
    if (data.lines.isEmpty) return;

    _busy = true;
    try {
      final image = await _loadEntryImage(data);
      _entryData = data;
      _screen = HudScreen.entry;
      _entryMode = _modeFor(data, image != null);
      _entryImageUrl = image?.url;
      await _renderEntryPage(data, image: image, rebuild: true);
    } finally {
      _busy = false;
    }
  }

  Future<void> _nextEntry() async {
    if (_busy || _rows.length < 2 || _entryData == null) return;
    _busy = true;
    try {
      final next = (_rowIndex + 1) % _rows.length;
      final row = _rows[next];
      final data = entryDataForRow(
        row,
        kind: _outputKind,
        schema: _outputSchema,
      );
      if (data.lines.isEmpty) return;
      final previousData = _entryData!;
      final previousMode = _entryMode;
      final image = await _loadEntryImage(data);
      final mode = _modeFor(data, image != null);
      final previousImageUrl = _entryImageUrl;

      _rowIndex = next;
      _entryData = data;
      _entryMode = mode;
      _entryImageUrl = image?.url;

      final layoutChanged = mode != previousMode ||
          (data.header != null && data.isCompany != previousData.isCompany);
      if (layoutChanged) {
        await _renderEntryPage(data, image: image, rebuild: true);
        return;
      }
      await _writeEntryText();
      if (mode == _EntryMode.headerImage &&
          image != null &&
          image.url != previousImageUrl) {
        await _updateEntryImage(image, data);
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _writeEntryText() async {
    final data = _entryData;
    if (data == null) return;
    final header = data.header;
    if (header != null) {
      await _glasses.updateText(
        containerId: _profileHeaderId,
        containerName: _headerContainerName(data),
        content: header,
      );
    }
    await _glasses.updateText(
      containerId: _entryId,
      containerName: 'entry',
      content: _entryBodyText(),
    );
    await _glasses.updateText(
      containerId: _counterId,
      containerName: 'counter',
      content: _entryCounterText(),
    );
  }

  Future<void> _updateEntryImage(
    _LoadedImage image,
    HudEntryData data,
  ) async {
    final renderer = _glasses is HudImageRenderer
        ? _glasses as HudImageRenderer
        : null;
    if (renderer == null) return;
    try {
      await renderer.updateImageRawData(
        HudImageData(
          containerId: _headshotId,
          containerName: _entryImageContainerName(data),
          imageData: image.pixels,
        ),
      );
    } catch (_) {}
  }

  Future<void> _backToResults() async {
    _resetEntry();
    _screen = HudScreen.results;
    await _pushResultPage(rebuild: true);
  }

  void _resetEntry() {
    _previewExpanded = false;
    _entryData = null;
    _entryMode = _EntryMode.headerText;
    _entryImageUrl = null;
  }

  Future<_LoadedImage?> _loadEntryImage(HudEntryData data) async {
    if (data.header == null || data.images.isEmpty) return null;
    final image = data.images.first;
    return _loadImageString(
      image.url,
      kind: data.isCompany
          ? GlassesImageKind.logo
          : GlassesImageKind.face,
    );
  }

  Future<_LoadedImage?> _loadImageString(
    String source, {
    required GlassesImageKind kind,
  }) async {
    final url = source.trim();
    if (url.isEmpty) return null;
    final cacheKey = '${kind.name}:$url';
    final cached = _filteredImages[cacheKey];
    if (cached != null) return _LoadedImage(url, cached);
    final raw = await _imageLoader.load(url);
    if (raw == null || raw.isEmpty) return null;
    Uint8List processed;
    try {
      processed = await _imageFilter.process(raw, kind: kind);
    } on Object {
      processed = raw;
    }
    final pixels = _toGrayscalePixels(processed);
    _filteredImages[cacheKey] = pixels;
    return _LoadedImage(url, pixels);
  }

  Uint8List _toGrayscalePixels(Uint8List encoded) {
    const size = profileEntryImageSize;
    final pixels = Uint8List(size * size);
    final decoded = img.decodeImage(encoded);
    if (decoded == null) {
      final count = encoded.length < pixels.length
          ? encoded.length
          : pixels.length;
      for (var i = 0; i < count; i++) {
        pixels[i] = encoded[i];
      }
      return pixels;
    }
    final source = decoded.width == size && decoded.height == size
        ? decoded
        : img.copyResize(
            decoded,
            width: size,
            height: size,
            interpolation: img.Interpolation.linear,
          );
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final p = source.getPixel(x, y);
        pixels[y * size + x] = p.r.round().clamp(0, 255);
      }
    }
    return pixels;
  }

  _EntryMode _modeFor(HudEntryData data, bool hasImage) =>
      hasImage ? _EntryMode.headerImage : _EntryMode.headerText;

  String _headerContainerName(HudEntryData data) =>
      data.isCompany ? 'company' : 'profile';

  String _entryImageContainerName(HudEntryData data) =>
      data.isCompany ? 'logo' : 'headshot';

  HudImageContainer _headshotContainer(HudEntryData data) {
    return HudImageContainer(
      id: _headshotId,
      name: _entryImageContainerName(data),
      x: 6,
      y: 6,
      width: profileEntryImageSize,
      height: profileEntryImageSize,
    );
  }

  HudTextContainer _profileHeaderContainer(
    HudEntryData data, {
    required bool withImage,
  }) {
    final width = HudLayout.canvasWidth -
        HudLayoutConfig.counterWidth -
        (withImage ? 78 : 0) -
        HudLayoutConfig.gap;
    return HudTextContainer(
      id: _profileHeaderId,
      name: _headerContainerName(data),
      x: withImage ? 78 : 0,
      y: 0,
      width: width,
      height: 68,
      content: data.header ?? '',
      padding: 6,
    );
  }

  HudTextContainer _counterContainer(String content) {
    return HudTextContainer(
      id: _counterId,
      name: 'counter',
      x: HudLayout.canvasWidth - HudLayoutConfig.counterWidth,
      y: 0,
      width: HudLayoutConfig.counterWidth,
      height: HudLayoutConfig.counterHeight,
      content: content,
      padding: 6,
    );
  }

  HudTextContainer _entryContainer(String content) {
    return HudTextContainer(
      id: _entryId,
      name: 'entry',
      x: 0,
      y: 72,
      width: HudLayout.canvasWidth,
      height: 216,
      content: content,
      capture: true,
      padding: 6,
    );
  }

  HudPage _buildEntryPage(HudEntryData data, {_LoadedImage? image}) {
    final counter = _counterContainer(_entryCounterText());
    final body = _entryBodyText();
    switch (_entryMode) {
      case _EntryMode.headerText:
        return HudPage(
          textContainers: <HudTextContainer>[
            _profileHeaderContainer(data, withImage: false),
            _entryContainer(body),
            counter,
          ],
          menuItems: _menuItems(),
        );
      case _EntryMode.headerImage:
        final imageData = image == null
            ? null
            : HudImageData(
                containerId: _headshotId,
                containerName: _entryImageContainerName(data),
                imageData: image.pixels,
              );
        return HudPage(
          textContainers: <HudTextContainer>[
            _profileHeaderContainer(data, withImage: true),
            _entryContainer(body),
            counter,
          ],
          imageContainers: <HudImageContainer>[_headshotContainer(data)],
          imageData: <HudImageData>[?imageData],
          menuItems: _menuItems(),
        );
    }
  }

  Future<void> _renderEntryPage(
    HudEntryData data, {
    required _LoadedImage? image,
    required bool rebuild,
  }) async {
    final hudPage = _buildEntryPage(data, image: image);
    await _renderHudPage(hudPage, rebuild: rebuild);
  }

  Future<void> _renderHudPage(HudPage page, {required bool rebuild}) async {
    final renderer =
        _glasses is HudRenderer ? _glasses as HudRenderer : null;
    if (renderer == null) return;
    if (page.imageContainers.isNotEmpty && renderer is HudImageRenderer) {
      if (rebuild) {
        await renderer.rebuildImagePage(page);
      } else {
        await renderer.createImagePage(page);
      }
    } else if (rebuild) {
      await renderer.rebuildPage(
        page.textContainers,
        menuItems: page.menuItems,
      );
    } else {
      await renderer.createPage(
        page.textContainers,
        menuItems: page.menuItems,
      );
    }
    for (final container in page.textContainers) {
      if (container.content.runes.length <= hudPageContentLimit) continue;
      try {
        await _glasses.updateText(
          containerId: container.id,
          containerName: container.name,
          content: clampHudText(container.content),
        );
      } catch (_) {}
    }
  }

  Future<void> _updatePreviewImage(_LoadedImage image) async {
    final renderer = _glasses is HudImageRenderer
        ? _glasses as HudImageRenderer
        : null;
    if (renderer == null) return;
    try {
      await renderer.updateImageRawData(
        HudImageData(
          containerId: _headshotId,
          containerName: 'previewimg',
          imageData: image.pixels,
        ),
      );
    } catch (_) {
      // Text remains visible if an image update fails.
    }
  }

  List<HudMenuItem> _menuItems() => const <HudMenuItem>[
        HudMenuItem(id: _menuNewTaskId, name: 'New Task'),
        HudMenuItem(id: _menuSelectModelId, name: 'Select Model'),
      ];

  Future<void> _push(
    List<HudTextContainer> containers, {
    required bool rebuild,
  }) {
    return _pushPage(
      HudPage(
        textContainers: containers,
        imageContainers: _navFadeContainers(),
        imageData: _navFadeImageData(),
        menuItems: _menuItems(),
      ),
      rebuild: rebuild,
    );
  }

  Future<void> _pushPage(
    HudPage page, {
    required bool rebuild,
  }) async {
    if (_busy) return;
    _busy = true;
    try {
      await _renderHudPage(page, rebuild: rebuild);
    } finally {
      _busy = false;
      _syncDividerTimer();
    }
  }

  Future<void> _pushResultPage({required bool rebuild}) async {
    if (_busy) return;
    _busy = true;
    try {
      final page = await _buildResultPage();
      await _renderHudPage(page, rebuild: rebuild);
    } finally {
      _busy = false;
    }
  }

  String _taskNavText() {
    if (_tasks.isEmpty) return '(no tasks)';
    return windowedNav(
      _tasks.map((item) => item.title).toList(),
      _taskIndex,
      window: taskNavWindow,
      maxChars: _layout.navMaxChars,
      navWidth: _layout.navWidth,
    );
  }

  int get _previewColumns => _clampColumns((_layout.previewWidth - 12) ~/ 10);

  String _taskPreviewText() {
    if (_tasks.isEmpty) {
      return 'No tasks yet.\n\nUse the menu to start a new task.';
    }
    final index = _taskIndex.clamp(0, _tasks.length - 1);
    final item = _tasks[index];
    if (_draftTaskId != null && item.id == _draftTaskId) {
      return draftComposerText(
        prompt: _draftPhase == _ComposerPhase.review
            ? (_draftPrompt ?? '')
            : (_voiceText ?? ''),
        review: _draftPhase == _ComposerPhase.review,
        columns: _previewColumns,
      );
    }
    final working = _isWorking(item.id);
    return taskPreview(
      item,
      index,
      _tasks.length,
      maxChars: _layout.previewMaxChars,
      columns: _previewColumns,
      working: working,
      workingLabel: 'Working${workingDots(_workingTick)}',
    );
  }

  List<HudTextContainer> _taskContainers() => <HudTextContainer>[
        _navContainer(_taskNavText(), textColor: 4),
        _previewContainer(_taskPreviewText()),
        _captureBox(),
      ];

  String _navText() {
    return windowedNav(
      _rows.map((row) => row.title).toList(),
      _rowIndex,
      maxChars: _layout.navMaxChars,
      navWidth: _layout.navWidth,
    );
  }

  HudEntryData _previewEntryData() {
    final row = _row;
    if (row == null) {
      return const HudEntryData(
        header: 'No entries yet',
        lines: <String>['Ask Autumn on the phone, then open the HUD.'],
      );
    }
    return entryDataForRow(
      row,
      kind: _outputKind,
      schema: _outputSchema,
      columns: _previewColumns,
    );
  }

  String _entryCounterText() =>
      _rows.isEmpty ? '' : '${_rowIndex + 1}/${_rows.length}';

  String _previewHeaderText(HudEntryData data, {required bool withImage}) {
    final headerWidth = _layout.previewWidth - (withImage ? 78 : 0);
    final maxChars = _clampColumns((headerWidth - 12) ~/ 10);
    return (data.header ?? '')
        .split('\n')
        .map((line) => truncate(oneLine(line), maxChars))
        .join('\n');
  }

  String _previewBodyText(HudEntryData data) {
    final columns = _previewColumns;
    if (_previewExpanded) return entryBodyText(data.lines);
    return entryPreviewBody(
      data.lines,
      maxChars: _layout.previewMaxChars,
      columns: columns,
    );
  }

  int _clampColumns(int fit) {
    if (fit < 8) return 8;
    if (fit > 60) return 60;
    return fit;
  }

  Future<HudPage> _buildResultPage() async {
    final data = _previewEntryData();
    final image = data.images.isEmpty ? null : data.images.first;
    final hasImage = image != null;
    final nav = _navContainer(
      _navText(),
      textColor: 4,
      borderWidth: _previewExpanded ? 0 : 1,
    );
    final header = _previewHeaderText(data, withImage: hasImage);
    final body = _previewBodyText(data);
    final border = _previewExpanded ? _previewBorderContainer() : null;
    final navFades = _navFadeContainers();
    final navFadeData = _navFadeImageData();
    if (!hasImage) {
      _resultsHasImageLayout = false;
      _resultsPreviewImageUrl = null;
      return HudPage(
        textContainers: <HudTextContainer>[
          nav,
          _previewHeaderContainer(header, withImage: false),
          _previewContainer(
            body,
            compact: true,
            zOrder: 4,
            capture: _previewExpanded,
          ),
          ?border,
          if (!_previewExpanded) _captureBox(),
        ],
        imageContainers: navFades,
        imageData: navFadeData,
        menuItems: _menuItems(),
      );
    }
    final loaded = await _loadImageString(
      image.url,
      kind: data.isCompany ? GlassesImageKind.logo : GlassesImageKind.face,
    );
    _resultsHasImageLayout = true;
    _resultsPreviewImageUrl = image.url;
    final imageData = loaded == null
        ? null
        : HudImageData(
            containerId: _headshotId,
            containerName: 'previewimg',
            imageData: loaded.pixels,
          );
    return HudPage(
      textContainers: <HudTextContainer>[
        nav,
        _previewHeaderContainer(header, withImage: true),
        _previewContainer(
          body,
          compact: true,
          zOrder: 4,
          capture: _previewExpanded,
        ),
        ?border,
        if (!_previewExpanded) _captureBox(),
      ],
      imageContainers: <HudImageContainer>[
        ...navFades,
        _previewImageContainer(),
      ],
      imageData: <HudImageData>[
        ?imageData,
        ...navFadeData,
      ],
      menuItems: _menuItems(),
    );
  }

  HudTextContainer _navContainer(
    String content, {
    int? textColor,
    int borderWidth = 1,
  }) {
    return HudTextContainer(
      id: _navId,
      name: 'nav',
      x: 0,
      y: 0,
      width: _layout.navWidth,
      height: HudLayout.canvasHeight,
      content: content,
      borderWidth: borderWidth,
      borderColor: 8,
      borderRadius: 4,
      padding: 6,
      textColor: textColor,
      zOrder: 2,
    );
  }

  HudTextContainer _previewContainer(
    String content, {
    bool compact = false,
    int? textColor,
    int zOrder = 3,
    bool capture = false,
  }) {
    return HudTextContainer(
      id: _previewId,
      name: 'preview',
      x: _layout.navWidth + HudLayoutConfig.gap,
      y: compact ? 72 : 0,
      width: _layout.previewWidth,
      height: compact ? 216 : HudLayout.canvasHeight,
      content: content,
      capture: capture,
      padding: 6,
      textColor: textColor,
      zOrder: zOrder,
    );
  }

  HudTextContainer _captureBox() {
    return const HudTextContainer(
      id: _captureId,
      name: 'capture',
      x: 0,
      y: 0,
      width: HudLayout.canvasWidth,
      height: HudLayout.canvasHeight,
      content: '',
      capture: true,
      borderWidth: 0,
      borderColor: 8,
      borderRadius: 0,
      padding: 0,
      zOrder: 7,
    );
  }

  HudTextContainer _previewHeaderContainer(
    String content, {
    required bool withImage,
  }) {
    final inset = withImage ? 78 : 0;
    return HudTextContainer(
      id: _previewHeaderId,
      name: 'previewhdr',
      x: _layout.navWidth + HudLayoutConfig.gap + inset,
      y: 0,
      width: _layout.previewWidth - inset,
      height: 68,
      content: content,
      padding: 6,
      zOrder: 3,
    );
  }

  HudImageContainer _previewImageContainer() {
    return HudImageContainer(
      id: _headshotId,
      name: 'previewimg',
      x: _layout.navWidth + HudLayoutConfig.gap + 6,
      y: 6,
      width: profileEntryImageSize,
      height: profileEntryImageSize,
      zOrder: 6,
    );
  }

  HudTextContainer _previewBorderContainer() {
    return HudTextContainer(
      id: _previewBorderId,
      name: 'preview-border',
      x: _layout.navWidth + HudLayoutConfig.gap,
      y: 0,
      width: _layout.previewWidth,
      height: HudLayout.canvasHeight,
      content: '',
      borderWidth: 1,
      borderColor: 8,
      borderRadius: 4,
      padding: 0,
      zOrder: 5,
    );
  }

  List<HudImageContainer> _navFadeContainers() {
    final width = _layout.navWidth - _navFadeInset * 2;
    return <HudImageContainer>[
      HudImageContainer(
        id: _navFadeTopId,
        name: 'nav-fade-top',
        x: _navFadeInset,
        y: _navFadeInset,
        width: width,
        height: _navFadeHeight,
        zOrder: 0,
      ),
      HudImageContainer(
        id: _navFadeBottomId,
        name: 'nav-fade-bot',
        x: _navFadeInset,
        y: HudLayout.canvasHeight - _navFadeInset - _navFadeHeight,
        width: width,
        height: _navFadeHeight,
        zOrder: 1,
      ),
    ];
  }

  List<HudImageData> _navFadeImageData() {
    final width = _layout.navWidth - _navFadeInset * 2;
    return <HudImageData>[
      HudImageData(
        containerId: _navFadeTopId,
        containerName: 'nav-fade-top',
        imageData: _navFadeBytes(width, bottom: false),
      ),
      HudImageData(
        containerId: _navFadeBottomId,
        containerName: 'nav-fade-bot',
        imageData: _navFadeBytes(width, bottom: true),
      ),
    ];
  }
}
