import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../models/saved_task.dart';
import '../models/hud_layout.dart';
import '../services/autumn/autumn_models.dart';
import '../services/autumn/autumn_schema.dart';
import '../services/glasses/glasses_service.dart';
import '../services/images/glasses_image_filter.dart';
import '../services/images/hud_spinner.dart';
import '../services/images/image_loader.dart';
import 'hud_text.dart';

enum HudScreen { tasks, results, entry, chat }

enum _EntryMode { generic, headerText, headerImage }

enum _ComposerPhase { listening, review }

class _LoadedImage {
  final String url;
  final Uint8List bytes;

  const _LoadedImage(this.url, this.bytes);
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
  static const int _tasksTitleId = 8;
  static const int _chatId = 3;
  static const int _composeId = 7;
  static const int _chatFooterId = 9;
  static const int _chatFooterHeight = 72;
  static const int _chatHintId = 13;
  static const int _chatSpinnerId = 12;
  static const int _spinnerSize = 20;
  static const int _chatSpinnerX = 7;
  static const int _chatSpinnerY = 253;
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
  static const int _tasksTitleHeight = 40;
  static const int _tasksButtonGap = 4;

  static const String _demoNewTaskPrompt =
      'find graph theory researchers working in Cascadia for at least five years';
  static const String _demoFollowUpPrompt =
      'also drop active professors and keep graph theory as the focus.';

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

  List<SavedTask> _tasks = const <SavedTask>[];
  int _taskIndex = 0;
  List<AutumnRow> _rows = const <AutumnRow>[];
  int _rowIndex = 0;
  List<HudEntryPage> _pages = const <HudEntryPage>[];
  int _pageIndex = 0;
  HudScreen _screen = HudScreen.tasks;
  String? _outputKind;
  AutumnSchema? _outputSchema;
  _EntryMode _entryMode = _EntryMode.generic;
  String? _entryImageUrl;
  bool _resultsHasImageLayout = false;
  String? _resultsPreviewImageUrl;
  bool _open = false;
  bool _busy = false;

  bool _newTaskFocused = false;
  String? _draftTaskId;
  _ComposerPhase? _draftPhase;
  String? _draftPrompt;

  String? _workingTaskId;
  int _workingTick = 0;
  Timer? _workingTimer;
  Timer? _spinnerTimer;
  Timer? _chatTimer;
  int _chatTimerSeconds = 0;
  int _spinnerFrame = 0;
  bool _spinnerUpdating = false;
  bool _chatFooterUpdating = false;
  bool _chatWorkingSpinnerRendered = false;

  bool _chatComposerOpen = false;
  _ComposerPhase? _composerPhase;
  String? _composerPrompt;
  int _composerSelection = 0;
  int _composeContentLineCount = 0;
  String? _chatTaskId;
  List<List<String>> _chatContentPages = const <List<String>>[];
  int _chatContentPageIndex = 0;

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
  int get pageIndex => _pageIndex;
  int get pageCount => _pages.length;
  String? get outputKind => _outputKind;
  HudLayoutConfig get layout => _layout;
  bool get newTaskFocused => _newTaskFocused;
  bool get chatComposerOpen => _chatComposerOpen;
  bool get working => _workingTaskId != null;
  int get chatTimerSeconds => _chatTimerSeconds;

  AutumnRow? get _row =>
      _rows.isEmpty ? null : _rows[_rowIndex.clamp(0, _rows.length - 1)];

  HudEntryPage get _currentPage => _pages.isEmpty
      ? const HudEntryPage('No results yet.')
      : _pages[_pageIndex.clamp(0, _pages.length - 1)];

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
    _newTaskFocused = _tasks.isEmpty;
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
    _newTaskFocused = false;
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
    _newTaskFocused = false;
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
    _newTaskFocused = false;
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
    _stopSpinnerTimer();
    _stopChatTimer();
    await _glasses.shutdownPage();
    _open = false;
  }

  Future<void> dispose() async {
    _stopVoice();
    _stopWorkingTimer();
    _stopSpinnerTimer();
    _stopChatTimer();
    await _subscription?.cancel();
    _imageLoader.dispose();
  }

  void _resetChatState() {
    _stopSpinnerTimer();
    _stopChatTimer();
    _chatTimerSeconds = 0;
    _chatComposerOpen = false;
    _composerPhase = null;
    _composerPrompt = null;
    _composerSelection = 0;
    _composeContentLineCount = 0;
    _chatTaskId = null;
    _chatContentPages = const <List<String>>[];
    _chatContentPageIndex = 0;
    _spinnerFrame = 0;
    _chatWorkingSpinnerRendered = false;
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

  ({int id, String name})? _spinnerTarget() {
    if (_screen != HudScreen.chat || _chatComposerOpen) return null;
    if (_isWorking(_chatTaskId)) {
      return (id: _chatSpinnerId, name: 'chat-spin');
    }
    return null;
  }

  void _stopSpinnerTimer() {
    _spinnerTimer?.cancel();
    _spinnerTimer = null;
  }

  void _syncSpinnerTimer() {
    final target = _open ? _spinnerTarget() : null;
    if (target == null) {
      _stopSpinnerTimer();
      return;
    }
    if (_spinnerTimer != null) return;
    _spinnerTimer = Timer.periodic(const Duration(milliseconds: 180), (_) {
      final current = _open ? _spinnerTarget() : null;
      if (current == null) {
        _stopSpinnerTimer();
        return;
      }
      if (_busy || _spinnerUpdating) return;
      _spinnerFrame = (_spinnerFrame + 1) % HudSpinner.frameSequence.length;
      unawaited(_sendSpinnerFrame(current));
    });
  }

  Future<void> _sendSpinnerFrame(({int id, String name}) target) async {
    final renderer =
        _glasses is HudImageRenderer ? _glasses as HudImageRenderer : null;
    if (renderer == null) return;
    _spinnerUpdating = true;
    try {
      await renderer.updateImageRawData(
        HudImageData(
          containerId: target.id,
          containerName: target.name,
          base64Data: HudSpinner.base64ForStep(_spinnerFrame),
        ),
      );
    } catch (_) {
      // Keep the text HUD usable if the animated frame fails.
    } finally {
      _spinnerUpdating = false;
    }
  }

  Future<void> _refreshChatFooter() async {
    if (_chatFooterUpdating) return;
    _chatFooterUpdating = true;
    try {
      await _updateContainerSafe(
        _chatFooterId,
        'chat-footer',
        _chatFooterText(),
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
    _syncSpinnerTimer();
  }

  Future<void> _refreshTasksView() async {
    await _updateContainerSafe(_navId, 'nav', _taskNavText());
    await _updateContainerSafe(_previewId, 'preview', _taskPreviewText());
  }

  Future<void> _refreshChatView() async {
    final item = _chatTask;
    if (item == null) return;
    final wasLast = _chatContentPageIndex >= _chatContentPages.length - 1;
    _rebuildChatPages(item);
    if (wasLast) _chatContentPageIndex = _chatContentPages.length - 1;
    if (_chatComposerOpen) {
      await _updateContainerSafe(_chatId, 'chat', _chatBackground());
    } else if (_isWorking(item.id) != _chatWorkingSpinnerRendered) {
      await _pushPage(_chatPage(), rebuild: true);
    } else {
      await _updateContainerSafe(_chatId, 'chat', _chatPageText());
      await _refreshChatFooter();
    }
    _syncSpinnerTimer();
  }

  void _handle(GlassesInputEvent event) {
    if (!_open || _busy) return;

    final isClick =
        event.kind == GlassesEventKind.system && event.type == 0;
    final isDouble =
        event.kind == GlassesEventKind.system && event.type == 3;
    final isUp = event.kind == GlassesEventKind.text && event.type == 1;
    final isDown = event.kind == GlassesEventKind.text && event.type == 2;
    final isLong = event.kind == GlassesEventKind.system && event.type == 9;
    final isLongRelease =
        event.kind == GlassesEventKind.system && event.type == 10;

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
          if (_newTaskFocused) {
            _startNewTaskDraft();
          } else {
            unawaited(_openTaskResults());
          }
        } else if (isDouble) {
          unawaited(close());
        }
        break;
      case HudScreen.results:
        if (isUp) {
          _moveRow(-1);
        } else if (isDown) {
          _moveRow(1);
        } else if (isClick) {
          if (_rows.isEmpty && _tasks.isNotEmpty) {
            unawaited(_openChat());
          } else {
            unawaited(_openEntry());
          }
        } else if (isDouble) {
          if (_tasks.isNotEmpty) {
            unawaited(_backToTasks());
          } else {
            unawaited(close());
          }
        }
        break;
      case HudScreen.entry:
        if (isDown) {
          unawaited(_scrollEntry(1));
        } else if (isUp) {
          unawaited(_scrollEntry(-1));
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
      return;
    }
    if (isDown) {
      unawaited(_scrollChat(1));
    } else if (isUp) {
      unawaited(_scrollChat(-1));
    }
  }

  void _startNewTaskDraft() {
    final draft = onCreateDraftTask?.call();
    if (draft == null) return;
    if (!_tasks.any((item) => item.id == draft.id)) {
      _tasks = <SavedTask>[draft, ..._tasks];
    }
    _taskIndex = 0;
    _newTaskFocused = false;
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
    _newTaskFocused = _tasks.isEmpty;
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
    _syncWorkingTimer();
    unawaited(onSendFollowUp?.call(task.id, prompt) ?? Future<void>.value());
    _rebuildChatPages(task);
    _chatContentPageIndex = _chatContentPages.length - 1;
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
    await _updateContainerSafe(
      _composeFooterId,
      'compose-footer',
      _composeFooterText(),
    );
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
      return composeListeningFooter();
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
    _rebuildChatPages(item);
    _chatContentPageIndex = _chatContentPages.length - 1;
    _screen = HudScreen.chat;
    _chatTimerSeconds = 0;
    _syncChatTimer();
    await _pushPage(_chatPage(), rebuild: true);
  }

  void _rebuildChatPages(SavedTask item) {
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
    final lines = chatContentLines(
      prompts: item.prompts,
      responses: responses,
    );
    _chatContentPages = paginateChatContent(lines);
  }

  Future<void> _scrollChat(int delta) async {
    if (_chatContentPages.length < 2) return;
    final next = (_chatContentPageIndex + delta)
        .clamp(0, _chatContentPages.length - 1);
    if (next == _chatContentPageIndex) return;
    _chatContentPageIndex = next;
    await _updateContainerSafe(_chatId, 'chat', _chatPageText());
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

  String _chatPageText() {
    final pages = _chatContentPages;
    if (pages.isEmpty) return chatPageText(const <String>[]);
    final index = _chatContentPageIndex.clamp(0, pages.length - 1);
    return chatPageText(pages[index]);
  }

  String _chatFooterText() {
    return chatFooterText(
      working: _isWorking(_chatTaskId),
      elapsedSeconds: _chatTimerSeconds,
    );
  }

  String _chatHintText() {
    return chatHintText(working: _isWorking(_chatTaskId));
  }

  String _chatBackground() {
    final pages = _chatContentPages;
    if (pages.isEmpty) return '';
    final index = _chatContentPageIndex.clamp(0, pages.length - 1);
    return chatBackgroundText(pages[index]);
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

  HudImageContainer? _spinnerImageContainer() {
    if (_spinnerTarget() == null) return null;
    return const HudImageContainer(
      id: _chatSpinnerId,
      name: 'chat-spin',
      x: _chatSpinnerX,
      y: _chatSpinnerY,
      width: _spinnerSize,
      height: _spinnerSize,
      zOrder: 3,
    );
  }

  HudPage _chatPage() {
    final texts = _chatContainers();
    final image = _spinnerImageContainer();
    if (image == null) return HudPage(textContainers: texts);
    return HudPage(
      textContainers: texts,
      imageContainers: <HudImageContainer>[image],
      imageData: <HudImageData>[
        HudImageData(
          containerId: image.id,
          containerName: image.name,
          base64Data: HudSpinner.base64ForStep(_spinnerFrame),
        ),
      ],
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
    _chatWorkingSpinnerRendered = working;
    final hint = _chatHintText();
    final hintWidth = g2TextWidthPx(hint);
    final hintX = HudLayout.canvasWidth - 7 - hintWidth;
    return <HudTextContainer>[
      HudTextContainer(
        id: _chatId,
        name: 'chat',
        x: 0,
        y: 0,
        width: HudLayout.canvasWidth,
        height: HudLayout.canvasHeight,
        content: _chatPageText(),
        capture: true,
        borderWidth: 1,
        borderColor: 8,
        borderRadius: 12,
        padding: 6,
        textColor: 4,
        zOrder: 0,
      ),
      HudTextContainer(
        id: _chatFooterId,
        name: 'chat-footer',
        x: 0,
        y: HudLayout.canvasHeight - _chatFooterHeight,
        width: HudLayout.canvasWidth,
        height: _chatFooterHeight,
        content: _chatFooterText(),
        padding: 7,
        textColor: 4,
        zOrder: 1,
      ),
      HudTextContainer(
        id: _chatHintId,
        name: 'chat-hint',
        x: hintX,
        y: 250,
        width: hintWidth,
        height: 27,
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
    if (_tasks.isEmpty) {
      _newTaskFocused = true;
      unawaited(_push(_taskContainers(), rebuild: true));
      return;
    }
    if (_newTaskFocused) {
      if (delta > 0) {
        _newTaskFocused = false;
        _taskIndex = 0;
        unawaited(_push(_taskContainers(), rebuild: true));
      }
      return;
    }
    if (delta < 0 && _taskIndex == 0) {
      _newTaskFocused = true;
      unawaited(_push(_taskContainers(), rebuild: true));
      return;
    }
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
      _rebuildChatPages(item);
      _chatContentPageIndex = _chatContentPages.length - 1;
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
    _newTaskFocused = _tasks.isEmpty;
    _resetEntry();
    _resetChatState();
    _screen = HudScreen.tasks;
    await _push(_taskContainers(), rebuild: true);
  }

  void _moveRow(int delta) {
    if (_rows.length < 2) return;
    _rowIndex = (_rowIndex + delta) % _rows.length;
    if (_rowIndex < 0) _rowIndex += _rows.length;
    unawaited(_updateSelection());
  }

  Future<void> _updateSelection() async {
    if (_busy) return;
    _busy = true;
    try {
      final preview = _previewContent();
      final image = preview.image;
      final hasImage = image != null;
      if (hasImage != _resultsHasImageLayout) {
        final page = await _buildResultPage();
        await _renderHudPage(page, rebuild: true);
        return;
      }
      final updates = <Future<void>>[
        _glasses.updateText(
          containerId: _navId,
          containerName: 'nav',
          content: _navText(),
        ),
        _glasses.updateText(
          containerId: _counterId,
          containerName: 'counter',
          content: _entryCounterText(),
        ),
        _glasses.updateText(
          containerId: _previewId,
          containerName: 'preview',
          content: preview.body,
        ),
      ];
      if (hasImage) {
        updates.add(
          _glasses.updateText(
            containerId: _previewHeaderId,
            containerName: 'previewhdr',
            content: preview.header,
          ),
        );
      }
      await Future.wait(updates);
      if (hasImage && image.url != _resultsPreviewImageUrl) {
        final loaded = await _loadImageString(
          image.url,
          kind: preview.isCompany ? GlassesImageKind.logo : GlassesImageKind.face,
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
    final pages = entryPages(
      row,
      index: _rowIndex,
      total: _rows.length,
      kind: _outputKind,
      schema: _outputSchema,
    );
    if (pages.isEmpty) return;

    _busy = true;
    try {
      final page = pages.first;
      final image = await _loadEntryImage(page);
      _pages = pages;
      _pageIndex = 0;
      _screen = HudScreen.entry;
      _entryMode = _modeFor(page, image != null);
      _entryImageUrl = image?.url;
      await _renderEntryPage(page, image: image, rebuild: true);
    } finally {
      _busy = false;
    }
  }

  Future<void> _scrollEntry(int delta) async {
    if (_busy || _rows.isEmpty || _pages.isEmpty) return;

    final nextPage = _pageIndex + delta;
    if (nextPage >= 0 && nextPage < _pages.length) {
      _pageIndex = nextPage;
      await _updateEntryText();
      return;
    }

    if (_rows.length < 2) return;
    _busy = true;
    try {
      final next = (_rowIndex + delta) % _rows.length;
      final nextRow = next < 0 ? next + _rows.length : next;
      final row = _rows[nextRow];
      final pages = entryPages(
        row,
        index: nextRow,
        total: _rows.length,
        kind: _outputKind,
        schema: _outputSchema,
      );
      if (pages.isEmpty) return;
      final nextPageIndex = delta > 0 ? 0 : pages.length - 1;
      final page = pages[nextPageIndex];
      final image = await _loadEntryImage(page);
      final mode = _modeFor(page, image != null);
      final previousCompany = _currentPage.isCompany;

      _rowIndex = nextRow;
      _pages = pages;
      _pageIndex = nextPageIndex;

      final layoutChanged = mode != _entryMode ||
          (page.header != null && page.isCompany != previousCompany);
      if (layoutChanged) {
        _entryMode = mode;
        _entryImageUrl = image?.url;
        await _renderEntryPage(page, image: image, rebuild: true);
        return;
      }

      final previousImageUrl = _entryImageUrl;
      _entryImageUrl = image?.url;
      await _writeEntryText();
      if (mode == _EntryMode.headerImage &&
          image != null &&
          image.url != previousImageUrl) {
        await _updateEntryImage(image, page);
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _updateEntryText() async {
    if (_busy || _pages.isEmpty) return;
    _busy = true;
    try {
      await _writeEntryText();
    } finally {
      _busy = false;
    }
  }

  Future<void> _writeEntryText() async {
    if (_pages.isEmpty) return;
    final page = _currentPage;
    if (_entryMode != _EntryMode.generic && page.header != null) {
      await _glasses.updateText(
        containerId: _profileHeaderId,
        containerName: _headerContainerName(page),
        content: page.header!,
      );
    }
    await _glasses.updateText(
      containerId: _entryId,
      containerName: 'entry',
      content: page.text,
    );
    await _glasses.updateText(
      containerId: _counterId,
      containerName: 'counter',
      content: _entryCounterText(),
    );
  }

  Future<void> _backToResults() async {
    _resetEntry();
    _screen = HudScreen.results;
    await _pushResultPage(rebuild: true);
  }

  void _resetEntry() {
    _pages = const <HudEntryPage>[];
    _pageIndex = 0;
    _entryMode = _EntryMode.generic;
    _entryImageUrl = null;
  }

  Future<_LoadedImage?> _loadEntryImage(HudEntryPage page) async {
    if (page.header == null || page.images.isEmpty) return null;
    final image = page.images.first;
    return _loadImageString(
      image.url,
      kind: page.isCompany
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
    _filteredImages[cacheKey] = processed;
    return _LoadedImage(url, processed);
  }

  _EntryMode _modeFor(HudEntryPage page, bool hasImage) {
    if (page.header == null) return _EntryMode.generic;
    return hasImage ? _EntryMode.headerImage : _EntryMode.headerText;
  }

  String _headerContainerName(HudEntryPage page) =>
      page.isCompany ? 'company' : 'profile';

  String _entryImageContainerName(HudEntryPage page) =>
      page.isCompany ? 'logo' : 'headshot';

  HudImageContainer _headshotContainer(HudEntryPage page) {
    return HudImageContainer(
      id: _headshotId,
      name: _entryImageContainerName(page),
      x: 6,
      y: 6,
      width: profileEntryImageSize,
      height: profileEntryImageSize,
    );
  }

  HudTextContainer _profileHeaderContainer(
    HudEntryPage page, {
    required bool withImage,
  }) {
    final width = HudLayout.canvasWidth -
        HudLayoutConfig.counterWidth -
        (withImage ? 78 : 0) -
        HudLayoutConfig.gap;
    return HudTextContainer(
      id: _profileHeaderId,
      name: _headerContainerName(page),
      x: withImage ? 78 : 0,
      y: 0,
      width: width,
      height: 68,
      content: page.header ?? '',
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

  HudTextContainer _entryContainer(String content, {required bool compact}) {
    return HudTextContainer(
      id: _entryId,
      name: 'entry',
      x: 0,
      y: compact ? 72 : 0,
      width: HudLayout.canvasWidth,
      height: compact ? 216 : HudLayout.canvasHeight,
      content: content,
      capture: true,
      padding: 6,
    );
  }

  HudPage _buildEntryPage(HudEntryPage page, {_LoadedImage? image}) {
    final counter = _counterContainer(_entryCounterText());
    switch (_entryMode) {
      case _EntryMode.generic:
        return HudPage(
          textContainers: <HudTextContainer>[
            _entryContainer(page.text, compact: false),
            counter,
          ],
        );
      case _EntryMode.headerText:
        return HudPage(
          textContainers: <HudTextContainer>[
            _profileHeaderContainer(page, withImage: false),
            _entryContainer(page.text, compact: true),
            counter,
          ],
        );
      case _EntryMode.headerImage:
        final data = image == null
            ? null
            : HudImageData(
                containerId: _headshotId,
                containerName: _entryImageContainerName(page),
                base64Data: base64Encode(image.bytes),
              );
        return HudPage(
          textContainers: <HudTextContainer>[
            _profileHeaderContainer(page, withImage: true),
            _entryContainer(page.text, compact: true),
            counter,
          ],
          imageContainers: <HudImageContainer>[_headshotContainer(page)],
          imageData: <HudImageData>[?data],
        );
    }
  }

  Future<void> _renderEntryPage(
    HudEntryPage page, {
    required _LoadedImage? image,
    required bool rebuild,
  }) async {
    final hudPage = _buildEntryPage(page, image: image);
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
      return;
    }
    if (rebuild) {
      await renderer.rebuildPage(page.textContainers);
    } else {
      await renderer.createPage(page.textContainers);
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
          base64Data: base64Encode(image.bytes),
        ),
      );
    } catch (_) {
      // Text remains visible if an image update fails.
    }
  }

  Future<void> _updateEntryImage(
    _LoadedImage image,
    HudEntryPage page,
  ) async {
    final renderer = _glasses is HudImageRenderer
        ? _glasses as HudImageRenderer
        : null;
    if (renderer == null) return;
    try {
      await renderer.updateImageRawData(
        HudImageData(
          containerId: _headshotId,
          containerName: _entryImageContainerName(page),
          base64Data: base64Encode(image.bytes),
        ),
      );
    } catch (_) {
      // Text remains visible if an image update fails.
    }
  }

  Future<void> _push(
    List<HudTextContainer> containers, {
    required bool rebuild,
  }) {
    return _pushPage(HudPage(textContainers: containers), rebuild: rebuild);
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
      _syncSpinnerTimer();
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
      _newTaskFocused ? -1 : _taskIndex,
      window: taskNavWindow,
      maxChars: _layout.navMaxChars,
      showSelection: !_newTaskFocused,
    );
  }

  String _taskPreviewText() {
    if (_newTaskFocused) return 'Press to start a new task.';
    if (_tasks.isEmpty) {
      return 'Press + New Task to create a new task.';
    }
    final index = _taskIndex.clamp(0, _tasks.length - 1);
    final item = _tasks[index];
    if (_draftTaskId != null && item.id == _draftTaskId) {
      return draftComposerText(
        prompt: _draftPhase == _ComposerPhase.review
            ? (_draftPrompt ?? '')
            : (_voiceText ?? ''),
        review: _draftPhase == _ComposerPhase.review,
      );
    }
    final working = _isWorking(item.id);
    return taskPreview(
      item,
      index,
      _tasks.length,
      maxChars: _layout.previewMaxChars,
      working: working,
      workingLabel: 'Working${workingDots(_workingTick)}',
    );
  }

  List<HudTextContainer> _taskContainers() => <HudTextContainer>[
        _tasksTitleContainer(),
        _navContainer(
          _taskNavText(),
          belowTitle: true,
          textColor: _newTaskFocused ? 2 : null,
          borderWidth: _newTaskFocused ? 0 : 1,
        ),
        _previewContainer(
          _taskPreviewText(),
          textColor: _newTaskFocused ? 3 : null,
        ),
      ];

  HudTextContainer _tasksTitleContainer() {
    return HudTextContainer(
      id: _tasksTitleId,
      name: 'tasks-title',
      x: 0,
      y: 0,
      width: _layout.navWidth,
      height: _tasksTitleHeight,
      content: _newTaskButtonContent(),
      borderWidth: _newTaskFocused ? 2 : 1,
      borderColor: _newTaskFocused ? 15 : 8,
      borderRadius: 12,
      padding: 4,
      textColor: _newTaskFocused ? 4 : 2,
    );
  }

  String _newTaskButtonContent() {
    const label = '+ New Task';
    final border = _newTaskFocused ? 2 : 1;
    final inner = _layout.navWidth - 2 * (4 + border);
    final leadingPx = ((inner - g2TextWidthPx(label)) / 2).clamp(0, inner);
    final spaces = (leadingPx / 5).round().clamp(0, 48);
    return '${'\u00A0' * spaces}$label';
  }

  String _navText() {
    return windowedNav(
      _rows.map((row) => row.title).toList(),
      _rowIndex,
      maxChars: _layout.navMaxChars,
    );
  }

  HudPreview _previewContent() {
    final row = _row;
    if (row == null) {
      return const HudPreview(
        body: 'No entries yet.\n\nAsk Autumn on the phone, then open the HUD.',
      );
    }
    final preview = buildResultsPreview(
      row,
      _rowIndex,
      _rows.length,
      maxChars: _layout.previewMaxChars,
      titleMaxChars: _previewTitleMaxChars,
      kind: _outputKind,
      schema: _outputSchema,
    );
    if (preview.image == null) return preview;
    final header = preview.header
        .split('\n')
        .map((line) => truncate(line, _previewHeaderMaxChars))
        .join('\n');
    return HudPreview(
      header: header,
      body: preview.body,
      image: preview.image,
      isCompany: preview.isCompany,
    );
  }

  String _entryCounterText() =>
      _rows.isEmpty ? '' : '${_rowIndex + 1}/${_rows.length}';

  int get _previewTitleMaxChars {
    const padding = 6;
    final available = HudLayout.canvasWidth -
        HudLayoutConfig.counterWidth -
        (_layout.navWidth + HudLayoutConfig.gap + padding) -
        HudLayoutConfig.gap -
        padding;
    return _clampColumns(available ~/ 8);
  }

  int get _previewHeaderMaxChars {
    final headerX = _layout.navWidth + HudLayoutConfig.gap + 78;
    final headerWidth = HudLayout.canvasWidth -
        HudLayoutConfig.counterWidth -
        HudLayoutConfig.gap -
        headerX;
    return _clampColumns((headerWidth - 12) ~/ 10);
  }

  int _clampColumns(int fit) {
    if (fit < 8) return 8;
    if (fit > 60) return 60;
    return fit;
  }

  Future<HudPage> _buildResultPage() async {
    final preview = _previewContent();
    final image = preview.image;
    final nav = _navContainer(_navText(), textColor: 2);
    final counter = _counterContainer(_entryCounterText());
    if (image == null) {
      _resultsHasImageLayout = false;
      _resultsPreviewImageUrl = null;
      return HudPage(
        textContainers: <HudTextContainer>[
          nav,
          _previewContainer(preview.body),
          counter,
        ],
      );
    }
    final loaded = await _loadImageString(
      image.url,
      kind: preview.isCompany ? GlassesImageKind.logo : GlassesImageKind.face,
    );
    _resultsHasImageLayout = true;
    _resultsPreviewImageUrl = image.url;
    final data = loaded == null
        ? null
        : HudImageData(
            containerId: _headshotId,
            containerName: 'previewimg',
            base64Data: base64Encode(loaded.bytes),
          );
    return HudPage(
      textContainers: <HudTextContainer>[
        nav,
        _previewHeaderContainer(preview.header),
        _previewContainer(preview.body, compact: true),
        counter,
      ],
      imageContainers: <HudImageContainer>[_previewImageContainer()],
      imageData: <HudImageData>[?data],
    );
  }

  HudTextContainer _navContainer(
    String content, {
    int? textColor,
    bool belowTitle = false,
    int borderWidth = 1,
  }) {
    final top = belowTitle ? _tasksTitleHeight + _tasksButtonGap : 0;
    return HudTextContainer(
      id: _navId,
      name: 'nav',
      x: 0,
      y: top,
      width: _layout.navWidth,
      height: HudLayout.canvasHeight - top,
      content: content,
      borderWidth: borderWidth,
      borderColor: 8,
      borderRadius: 12,
      padding: 6,
      textColor: textColor,
    );
  }

  HudTextContainer _previewContainer(
    String content, {
    bool compact = false,
    int? textColor,
  }) {
    return HudTextContainer(
      id: _previewId,
      name: 'preview',
      x: _layout.navWidth + HudLayoutConfig.gap,
      y: compact ? 72 : 0,
      width: _layout.previewWidth,
      height: compact ? 216 : HudLayout.canvasHeight,
      content: content,
      capture: true,
      padding: 6,
      textColor: textColor,
    );
  }

  HudTextContainer _previewHeaderContainer(String content) {
    final headerX = _layout.navWidth + HudLayoutConfig.gap + 78;
    final width = HudLayout.canvasWidth -
        HudLayoutConfig.counterWidth -
        HudLayoutConfig.gap -
        headerX;
    return HudTextContainer(
      id: _previewHeaderId,
      name: 'previewhdr',
      x: headerX,
      y: 0,
      width: width,
      height: 68,
      content: content,
      padding: 6,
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
    );
  }
}
