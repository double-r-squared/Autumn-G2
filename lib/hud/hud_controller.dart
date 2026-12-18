import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../models/saved_task.dart';
import '../models/hud_layout.dart';
import '../services/autumn/autumn_models.dart';
import '../services/glasses/glasses_service.dart';
import '../services/images/glasses_image_filter.dart';
import '../services/images/image_loader.dart';
import 'hud_text.dart';

enum HudScreen { tasks, results, entry }

enum _EntryMode { generic, headerText, headerImage }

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

  final GlassesService _glasses;
  final ImageLoader _imageLoader;
  final GlassesImageFilter _imageFilter;
  final Map<String, Uint8List> _filteredImages = <String, Uint8List>{};
  HudLayoutConfig _layout = const HudLayoutConfig();
  StreamSubscription<GlassesInputEvent>? _subscription;

  List<SavedTask> _tasks = const <SavedTask>[];
  int _taskIndex = 0;
  List<AutumnRow> _rows = const <AutumnRow>[];
  int _rowIndex = 0;
  List<HudEntryPage> _pages = const <HudEntryPage>[];
  int _pageIndex = 0;
  HudScreen _screen = HudScreen.tasks;
  String? _outputKind;
  _EntryMode _entryMode = _EntryMode.generic;
  String? _entryImageUrl;
  bool _open = false;
  bool _busy = false;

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

  AutumnRow? get _row =>
      _rows.isEmpty ? null : _rows[_rowIndex.clamp(0, _rows.length - 1)];

  HudEntryPage get _currentPage => _pages.isEmpty
      ? const HudEntryPage('No results yet.')
      : _pages[_pageIndex.clamp(0, _pages.length - 1)];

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
      await _push(_resultContainers(), rebuild: true);
    }
  }

  Future<void> openTasks(
    List<SavedTask> tasks, {
    String? activeTaskId,
  }) async {
    _tasks = List<SavedTask>.from(tasks);
    _taskIndex = _taskIndexFor(activeTaskId);
    _rows = const <AutumnRow>[];
    _outputKind = null;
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
    final item = _tasks[_taskIndex];
    _rows = item.rows;
    _outputKind = item.outputKind;
    _rowIndex = _rows.isEmpty ? 0 : rowIndex.clamp(0, _rows.length - 1);
    _resetEntry();
    _screen = HudScreen.results;

    final rebuild = _open;
    await _push(_resultContainers(), rebuild: rebuild);
    _open = true;
  }

  Future<void> open({
    List<AutumnRow>? rows,
    int index = 0,
    String? kind,
  }) async {
    _tasks = const <SavedTask>[];
    _taskIndex = 0;
    if (rows != null) _rows = rows;
    _outputKind = kind;
    _rowIndex = _rows.isEmpty ? 0 : index.clamp(0, _rows.length - 1);
    _resetEntry();
    _screen = HudScreen.results;

    await _push(_resultContainers(), rebuild: _open);
    _open = true;
  }

  Future<void> showResults(
    List<AutumnRow> rows, {
    int index = 0,
    String? kind,
  }) async {
    _tasks = const <SavedTask>[];
    _taskIndex = 0;
    _rows = rows;
    _outputKind = kind;
    _rowIndex = rows.isEmpty ? 0 : index.clamp(0, rows.length - 1);
    _resetEntry();
    _screen = HudScreen.results;

    if (_open) {
      await _push(_resultContainers(), rebuild: true);
    } else {
      await open();
    }
  }

  Future<void> close() async {
    if (!_open) return;
    await _glasses.shutdownPage();
    _open = false;
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _imageLoader.dispose();
  }

  void _handle(GlassesInputEvent event) {
    if (!_open || _busy) return;

    final isClick =
        event.kind == GlassesEventKind.system && event.type == 0;
    final isDouble =
        event.kind == GlassesEventKind.system && event.type == 3;
    final isUp = event.kind == GlassesEventKind.text && event.type == 1;
    final isDown = event.kind == GlassesEventKind.text && event.type == 2;

    switch (_screen) {
      case HudScreen.tasks:
        if (isUp) {
          _moveTask(-1);
        } else if (isDown) {
          _moveTask(1);
        } else if (isClick) {
          _openTaskResults();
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
          unawaited(_openEntry());
        } else if (isDouble) {
          if (_tasks.isNotEmpty) {
            _backToTasks();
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
        } else if (isDouble) {
          _backToResults();
        }
        break;
    }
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

  void _openTaskResults() {
    if (_tasks.isEmpty || _busy) return;
    final item = _tasks[_taskIndex.clamp(0, _tasks.length - 1)];
    _rows = item.rows;
    _outputKind = item.outputKind;
    _rowIndex = 0;
    _resetEntry();
    _screen = HudScreen.results;
    unawaited(_push(_resultContainers(), rebuild: true));
  }

  void _backToTasks() {
    _rows = const <AutumnRow>[];
    _outputKind = null;
    _rowIndex = 0;
    _resetEntry();
    _screen = HudScreen.tasks;
    unawaited(_push(_taskContainers(), rebuild: true));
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
      await Future.wait(<Future<void>>[
        _glasses.updateText(
          containerId: _navId,
          containerName: 'nav',
          content: _navText(),
        ),
        _glasses.updateText(
          containerId: _previewId,
          containerName: 'preview',
          content: _previewText(),
        ),
        _glasses.updateText(
          containerId: _counterId,
          containerName: 'counter',
          content: _entryCounterText(),
        ),
      ]);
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

  void _backToResults() {
    _resetEntry();
    _screen = HudScreen.results;
    unawaited(_push(_resultContainers(), rebuild: true));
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
    final url = image.url.trim();
    if (url.isEmpty) return null;
    final kind = page.isCompany
        ? GlassesImageKind.logo
        : GlassesImageKind.face;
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
    final renderer =
        _glasses is HudRenderer ? _glasses as HudRenderer : null;
    if (renderer == null) return;
    final hudPage = _buildEntryPage(page, image: image);
    if (hudPage.hasImages && renderer is HudImageRenderer) {
      final imageRenderer = renderer;
      if (rebuild) {
        await imageRenderer.rebuildImagePage(hudPage);
      } else {
        await imageRenderer.createImagePage(hudPage);
      }
      return;
    }
    if (rebuild) {
      await renderer.rebuildPage(hudPage.textContainers);
    } else {
      await renderer.createPage(hudPage.textContainers);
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
  }) async {
    if (_busy) return;
    final renderer =
        _glasses is HudRenderer ? _glasses as HudRenderer : null;
    if (renderer == null) return;
    _busy = true;
    try {
      if (rebuild) {
        await renderer.rebuildPage(containers);
      } else {
        await renderer.createPage(containers);
      }
    } finally {
      _busy = false;
    }
  }

  String _taskNavText() {
    if (_tasks.isEmpty) return '(no tasks)';
    return windowedNav(
      _tasks.map((item) => item.title).toList(),
      _taskIndex,
      maxChars: _layout.navMaxChars,
    );
  }

  String _taskPreviewText() {
    if (_tasks.isEmpty) {
      return 'No tasks yet.\n\nCreate a task on the phone, then open the HUD.';
    }
    final index = _taskIndex.clamp(0, _tasks.length - 1);
    return taskPreview(
      _tasks[index],
      index,
      _tasks.length,
      maxChars: _layout.previewMaxChars,
    );
  }

  List<HudTextContainer> _taskContainers() => <HudTextContainer>[
        _navContainer(_taskNavText()),
        _previewContainer(_taskPreviewText()),
      ];

  String _navText() {
    return windowedNav(
      _rows.map((row) => row.title).toList(),
      _rowIndex,
      maxChars: _layout.navMaxChars,
    );
  }

  String _previewText() {
    final row = _row;
    if (row == null) {
      return 'No entries yet.\n\nAsk Autumn on the phone, then open the HUD.';
    }
    return resultsPreview(
      row,
      _rowIndex,
      _rows.length,
      maxChars: _layout.previewMaxChars,
      titleMaxChars: _previewTitleMaxChars,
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
    final fit = available ~/ 8;
    if (fit < 8) return 8;
    if (fit > 60) return 60;
    return fit;
  }

  List<HudTextContainer> _resultContainers() => <HudTextContainer>[
        _navContainer(_navText()),
        _previewContainer(_previewText()),
        _counterContainer(_entryCounterText()),
      ];

  HudTextContainer _navContainer(String content) {
    return HudTextContainer(
      id: _navId,
      name: 'nav',
      x: 0,
      y: 0,
      width: _layout.navWidth,
      height: HudLayout.canvasHeight,
      content: content,
      borderWidth: 1,
      borderColor: 8,
      borderRadius: 12,
      padding: 6,
    );
  }

  HudTextContainer _previewContainer(String content) {
    return HudTextContainer(
      id: _previewId,
      name: 'preview',
      x: _layout.navWidth + HudLayoutConfig.gap,
      y: 0,
      width: _layout.previewWidth,
      height: HudLayout.canvasHeight,
      content: content,
      capture: true,
      padding: 6,
    );
  }
}
