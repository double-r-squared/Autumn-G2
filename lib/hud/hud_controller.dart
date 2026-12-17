import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../models/hud_layout.dart';
import '../services/autumn/autumn_models.dart';
import '../services/glasses/glasses_service.dart';
import '../services/images/image_loader.dart';
import 'hud_text.dart';

enum HudScreen { results, entry }

enum _EntryMode { generic, profileText, profileImage }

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
  }) : _imageLoader = imageLoader ?? HttpImageLoader() {
    _layout = layout;
    _subscription = _glasses.inputEvents.listen(_handle);
  }

  static const int _navId = 1;
  static const int _previewId = 2;
  static const int _entryId = 3;
  static const int _headshotId = 4;
  static const int _profileHeaderId = 5;

  final GlassesService _glasses;
  final ImageLoader _imageLoader;
  HudLayoutConfig _layout = const HudLayoutConfig();
  StreamSubscription<GlassesInputEvent>? _subscription;

  List<AutumnRow> _rows = const <AutumnRow>[];
  int _rowIndex = 0;
  List<HudEntryPage> _pages = const <HudEntryPage>[];
  int _pageIndex = 0;
  HudScreen _screen = HudScreen.results;
  String? _outputKind;
  _EntryMode _entryMode = _EntryMode.generic;
  String? _entryImageUrl;
  bool _open = false;
  bool _busy = false;

  HudScreen get screen => _screen;
  bool get isOpen => _open;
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
    if (!_open || _screen != HudScreen.results) return;
    for (var attempt = 0; attempt < 3 && _busy; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (_busy || !_open || _screen != HudScreen.results) return;
    await _push(_resultContainers(), rebuild: true);
  }

  Future<void> open({
    List<AutumnRow>? rows,
    int index = 0,
    String? kind,
  }) async {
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
      case HudScreen.results:
        if (isUp) {
          _moveRow(-1);
        } else if (isDown) {
          _moveRow(1);
        } else if (isClick) {
          unawaited(_openEntry());
        } else if (isDouble) {
          unawaited(close());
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
      final image = await _loadHeadshot(page);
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
      final image = await _loadHeadshot(page);
      final mode = _modeFor(page, image != null);

      _rowIndex = nextRow;
      _pages = pages;
      _pageIndex = nextPageIndex;

      if (mode != _entryMode) {
        _entryMode = mode;
        _entryImageUrl = image?.url;
        await _renderEntryPage(page, image: image, rebuild: true);
        return;
      }

      final previousImageUrl = _entryImageUrl;
      _entryImageUrl = image?.url;
      await _writeEntryText();
      if (mode == _EntryMode.profileImage &&
          image != null &&
          image.url != previousImageUrl) {
        await _updateHeadshot(image);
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
        containerName: 'profile',
        content: page.header!,
      );
    }
    await _glasses.updateText(
      containerId: _entryId,
      containerName: 'entry',
      content: page.text,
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

  Future<_LoadedImage?> _loadHeadshot(HudEntryPage page) async {
    if (page.header == null || page.images.isEmpty) return null;
    final image = page.images.first;
    final url = image.url.trim();
    if (url.isEmpty) return null;
    final bytes = await _imageLoader.load(url);
    if (bytes == null || bytes.isEmpty) return null;
    return _LoadedImage(url, bytes);
  }

  _EntryMode _modeFor(HudEntryPage page, bool hasImage) {
    if (page.header == null) return _EntryMode.generic;
    return hasImage ? _EntryMode.profileImage : _EntryMode.profileText;
  }

  HudImageContainer _headshotContainer() {
    return const HudImageContainer(
      id: _headshotId,
      name: 'headshot',
      x: 6,
      y: 6,
      width: profileEntryImageSize,
      height: profileEntryImageSize,
    );
  }

  HudTextContainer _profileHeaderContainer(String content, {required bool withImage}) {
    return HudTextContainer(
      id: _profileHeaderId,
      name: 'profile',
      x: withImage ? 78 : 0,
      y: 0,
      width: withImage ? 492 : HudLayout.canvasWidth,
      height: 68,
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
    switch (_entryMode) {
      case _EntryMode.generic:
        return HudPage(
          textContainers: <HudTextContainer>[
            _entryContainer(page.text, compact: false),
          ],
        );
      case _EntryMode.profileText:
        return HudPage(
          textContainers: <HudTextContainer>[
            _profileHeaderContainer(page.header ?? '', withImage: false),
            _entryContainer(page.text, compact: true),
          ],
        );
      case _EntryMode.profileImage:
        final data = image == null
            ? null
            : HudImageData(
                containerId: _headshotId,
                containerName: 'headshot',
                base64Data: base64Encode(image.bytes),
              );
        return HudPage(
          textContainers: <HudTextContainer>[
            _profileHeaderContainer(page.header ?? '', withImage: true),
            _entryContainer(page.text, compact: true),
          ],
          imageContainers: <HudImageContainer>[_headshotContainer()],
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

  Future<void> _updateHeadshot(_LoadedImage image) async {
    final renderer = _glasses is HudImageRenderer
        ? _glasses as HudImageRenderer
        : null;
    if (renderer == null) return;
    try {
      await renderer.updateImageRawData(
        HudImageData(
          containerId: _headshotId,
          containerName: 'headshot',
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
      return 'No results yet.\n\nAsk Autumn on the phone, then open the HUD.';
    }
    return resultsPreview(
      row,
      _rowIndex,
      _rows.length,
      maxChars: _layout.previewMaxChars,
    );
  }

  List<HudTextContainer> _resultContainers() => <HudTextContainer>[
        _navContainer(_navText()),
        _previewContainer(_previewText()),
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
