import 'dart:async';

import '../models/hud_layout.dart';
import '../services/autumn/autumn_models.dart';
import '../services/glasses/glasses_service.dart';
import 'hud_text.dart';

enum HudScreen { results, entry }

class HudController {
  HudController(
    this._glasses, {
    HudLayoutConfig layout = const HudLayoutConfig(),
  }) {
    _layout = layout;
    _subscription = _glasses.inputEvents.listen(_handle);
  }

  static const int _navId = 1;
  static const int _previewId = 2;
  static const int _entryId = 3;

  final GlassesService _glasses;
  HudLayoutConfig _layout = const HudLayoutConfig();
  StreamSubscription<GlassesInputEvent>? _subscription;

  List<AutumnRow> _rows = const <AutumnRow>[];
  int _rowIndex = 0;
  List<HudEntryPage> _pages = const <HudEntryPage>[];
  int _pageIndex = 0;
  HudScreen _screen = HudScreen.results;
  bool _open = false;
  bool _busy = false;

  HudScreen get screen => _screen;
  bool get isOpen => _open;
  List<AutumnRow> get rows => _rows;
  int get rowIndex => _rowIndex;
  int get pageIndex => _pageIndex;
  int get pageCount => _pages.length;
  HudLayoutConfig get layout => _layout;

  AutumnRow? get _row =>
      _rows.isEmpty ? null : _rows[_rowIndex.clamp(0, _rows.length - 1)];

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

  Future<void> open({List<AutumnRow>? rows, int index = 0}) async {
    if (rows != null) _rows = rows;
    _rowIndex = _rows.isEmpty ? 0 : index.clamp(0, _rows.length - 1);
    _resetEntry();
    _screen = HudScreen.results;

    await _push(_resultContainers(), rebuild: _open);
    _open = true;
  }

  Future<void> showResults(List<AutumnRow> rows, {int index = 0}) async {
    _rows = rows;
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
          _openEntry();
        } else if (isDouble) {
          unawaited(close());
        }
        break;
      case HudScreen.entry:
        if (isDown) {
          _scrollEntry(1);
        } else if (isUp) {
          _scrollEntry(-1);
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

  void _openEntry() {
    final row = _row;
    if (row == null) return;
    final pages = entryPages(row, index: _rowIndex, total: _rows.length);
    if (pages.isEmpty) return;
    _pages = pages;
    _pageIndex = 0;
    _screen = HudScreen.entry;
    unawaited(_push(_entryContainers(), rebuild: true));
  }

  void _scrollEntry(int delta) {
    if (_rows.isEmpty || _pages.isEmpty) return;

    final nextPage = _pageIndex + delta;
    if (nextPage >= 0 && nextPage < _pages.length) {
      _pageIndex = nextPage;
      unawaited(_updateEntryText());
      return;
    }

    final nextRow = (_rowIndex + delta) % _rows.length;
    if (_rows.length < 2) return;
    _rowIndex = nextRow < 0 ? nextRow + _rows.length : nextRow;
    final row = _rows[_rowIndex];
    _pages = entryPages(row, index: _rowIndex, total: _rows.length);
    _pageIndex = delta > 0 ? 0 : _pages.length - 1;
    unawaited(_updateEntryText());
  }

  Future<void> _updateEntryText() async {
    if (_busy || _pages.isEmpty) return;
    _busy = true;
    try {
      await _glasses.updateText(
        containerId: _entryId,
        containerName: 'entry',
        content: _pages[_pageIndex.clamp(0, _pages.length - 1)].text,
      );
    } finally {
      _busy = false;
    }
  }

  void _backToResults() {
    _resetEntry();
    _screen = HudScreen.results;
    unawaited(_push(_resultContainers(), rebuild: true));
  }

  void _resetEntry() {
    _pages = const <HudEntryPage>[];
    _pageIndex = 0;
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

  List<HudTextContainer> _entryContainers() {
    final page = _pages.isEmpty
        ? const HudEntryPage('No results yet.')
        : _pages[_pageIndex.clamp(0, _pages.length - 1)];
    return <HudTextContainer>[
      HudTextContainer(
        id: _entryId,
        name: 'entry',
        x: 0,
        y: 0,
        width: HudLayout.canvasWidth,
        height: HudLayout.canvasHeight,
        content: page.text,
        capture: true,
        padding: 6,
      ),
    ];
  }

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
