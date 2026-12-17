import 'dart:async';

import '../models/hud_layout.dart';
import '../services/autumn/autumn_models.dart';
import '../services/glasses/glasses_service.dart';
import 'hud_text.dart';

enum HudScreen { results, fields, value }

class HudController {
  HudController(this._glasses) {
    _subscription = _glasses.inputEvents.listen(_handle);
  }

  static const int _navId = 1;
  static const int _previewId = 2;
  static const int _valueId = 3;
  static const int _navWidth = 224;
  static const int _gap = 4;
  static const int _previewWidth =
      HudLayout.canvasWidth - _navWidth - _gap;

  final GlassesService _glasses;
  StreamSubscription<GlassesInputEvent>? _subscription;

  List<AutumnRow> _rows = const <AutumnRow>[];
  int _rowIndex = 0;
  int _fieldIndex = 0;
  HudScreen _screen = HudScreen.results;
  bool _open = false;
  bool _busy = false;

  HudScreen get screen => _screen;
  bool get isOpen => _open;
  List<AutumnRow> get rows => _rows;
  int get rowIndex => _rowIndex;

  AutumnRow? get _row =>
      _rows.isEmpty ? null : _rows[_rowIndex.clamp(0, _rows.length - 1)];

  List<MapEntry<String, AutumnCell>> get _fields =>
      _row?.columns ?? const <MapEntry<String, AutumnCell>>[];

  Future<void> open({List<AutumnRow>? rows, int index = 0}) async {
    if (rows != null) _rows = rows;
    _rowIndex = _rows.isEmpty ? 0 : index.clamp(0, _rows.length - 1);
    _fieldIndex = 0;
    _screen = HudScreen.results;

    await _push(_resultContainers(), rebuild: _open);
    _open = true;
  }

  Future<void> showResults(List<AutumnRow> rows, {int index = 0}) async {
    _rows = rows;
    _rowIndex = rows.isEmpty ? 0 : index.clamp(0, rows.length - 1);
    _fieldIndex = 0;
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
          _enterFields();
        } else if (isDouble) {
          unawaited(close());
        }
        break;
      case HudScreen.fields:
        if (isUp) {
          _moveField(-1);
        } else if (isDown) {
          _moveField(1);
        } else if (isClick) {
          _enterValue();
        } else if (isDouble) {
          _backToResults();
        }
        break;
      case HudScreen.value:
        if (isDouble) _backToFields();
        break;
    }
  }

  void _moveRow(int delta) {
    if (_rows.length < 2) return;
    _rowIndex = (_rowIndex + delta) % _rows.length;
    if (_rowIndex < 0) _rowIndex += _rows.length;
    unawaited(_updateSelection());
  }

  void _moveField(int delta) {
    if (_fields.length < 2) return;
    _fieldIndex = (_fieldIndex + delta) % _fields.length;
    if (_fieldIndex < 0) _fieldIndex += _fields.length;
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

  void _enterFields() {
    if (_fields.isEmpty) return;
    _screen = HudScreen.fields;
    _fieldIndex = 0;
    unawaited(_push(_fieldContainers(), rebuild: true));
  }

  void _enterValue() {
    if (_fields.isEmpty) return;
    _screen = HudScreen.value;
    unawaited(_push(_valueContainers(), rebuild: true));
  }

  void _backToResults() {
    _screen = HudScreen.results;
    unawaited(_push(_resultContainers(), rebuild: true));
  }

  void _backToFields() {
    if (_fields.isEmpty) return;
    _screen = HudScreen.fields;
    unawaited(_push(_fieldContainers(), rebuild: true));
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
    return switch (_screen) {
      HudScreen.results =>
        windowedNav(_rows.map((row) => row.title).toList(), _rowIndex),
      HudScreen.fields =>
        windowedNav(_fields.map((field) => field.key).toList(), _fieldIndex),
      HudScreen.value => '',
    };
  }

  String _previewText() {
    final row = _row;
    if (row == null) {
      return 'No results yet.\n\nAsk Autumn on the phone, then open the HUD.';
    }

    if (_screen == HudScreen.fields && _fields.isNotEmpty) {
      final field = _fields[_fieldIndex.clamp(0, _fields.length - 1)];
      return fieldPreview(field.key, field.value, _sourceFor(field.value));
    }

    return resultsPreview(row, _rowIndex, _rows.length);
  }

  String? _sourceFor(AutumnCell cell) => _row?.sources[cell.sourceId];

  List<HudTextContainer> _resultContainers() => <HudTextContainer>[
        _navContainer(_navText()),
        _previewContainer(_previewText()),
      ];

  List<HudTextContainer> _fieldContainers() {
    if (_fields.isEmpty) return _resultContainers();
    final field = _fields[_fieldIndex.clamp(0, _fields.length - 1)];
    return <HudTextContainer>[
      _navContainer(_navText()),
      _previewContainer(
        fieldPreview(field.key, field.value, _sourceFor(field.value)),
      ),
    ];
  }

  List<HudTextContainer> _valueContainers() {
    if (_fields.isEmpty) return _resultContainers();
    final field = _fields[_fieldIndex.clamp(0, _fields.length - 1)];
    return <HudTextContainer>[
      HudTextContainer(
        id: _valueId,
        name: 'value',
        x: 0,
        y: 0,
        width: HudLayout.canvasWidth,
        height: HudLayout.canvasHeight,
        content: valueText(field.key, field.value, _sourceFor(field.value)),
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
      width: _navWidth,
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
      x: _navWidth + _gap,
      y: 0,
      width: _previewWidth,
      height: HudLayout.canvasHeight,
      content: content,
      capture: true,
      padding: 6,
    );
  }
}
