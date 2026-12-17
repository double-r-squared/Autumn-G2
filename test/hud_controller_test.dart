import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/hud/hud_controller.dart';
import 'package:autumn_g2/models/hud_layout.dart';
import 'package:autumn_g2/services/autumn/autumn_models.dart';
import 'package:autumn_g2/services/glasses/glasses_service.dart';

class FakeGlasses implements GlassesService, HudRenderer {
  final _states = StreamController<GlassesConnectionState>.broadcast();
  final _inputs = StreamController<GlassesInputEvent>.broadcast();

  List<HudTextContainer> lastPage = const <HudTextContainer>[];
  final Map<int, String> updates = <int, String>{};

  @override
  bool get requiresManualPairing => false;

  @override
  Stream<GlassesConnectionState> get connectionState => _states.stream;

  @override
  Stream<GlassesInputEvent> get inputEvents => _inputs.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> createStartupPage({
    required int containerId,
    required String containerName,
    required String content,
  }) async {}

  @override
  Future<void> createPage(List<HudTextContainer> containers) async {
    lastPage = containers;
  }

  @override
  Future<void> rebuildPage(List<HudTextContainer> containers) async {
    lastPage = containers;
  }

  @override
  Future<void> updateText({
    required int containerId,
    required String containerName,
    required String content,
  }) async {
    updates[containerId] = content;
  }

  @override
  Future<void> shutdownPage() async {}

  @override
  Future<void> dispose() async {
    await _states.close();
    await _inputs.close();
  }

  void emit(GlassesEventKind kind, int type) {
    _inputs.add(GlassesInputEvent(kind: kind, type: type));
  }
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  AutumnRow row(String name, String description) {
    return AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': name, 'source_id': 's1'},
      'description': <String, dynamic>{'value': description},
      '_sources': <String, dynamic>{'s1': 'https://example.com/$name'},
    });
  }

  test('navigates results -> fields -> value and back', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    final rows = <AutumnRow>[
      row('Modal Labs', 'Serverless GPUs'),
      row('Together AI', 'Open-source inference'),
    ];

    await hud.open(rows: rows);
    expect(hud.screen, HudScreen.results);
    expect(glasses.lastPage, hasLength(2));
    final nav = glasses.lastPage.first;
    final preview = glasses.lastPage.last;
    expect(nav.content, contains('> Modal Labs'));
    expect(nav.capture, isFalse);
    expect(preview.capture, isTrue);
    expect(preview.content, contains('[1/2] Modal Labs'));

    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.rowIndex, 1);
    expect(glasses.updates[1], contains('> Together AI'));
    expect(glasses.updates[2], contains('[2/2] Together AI'));

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.fields);
    expect(glasses.lastPage, hasLength(2));
    expect(glasses.lastPage.first.content, contains('> name'));
    expect(glasses.lastPage.last.content, contains('Together AI'));

    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(glasses.updates[1], contains('> description'));
    expect(glasses.updates[2], contains('Open-source inference'));

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.value);
    expect(glasses.lastPage, hasLength(1));
    expect(glasses.lastPage.single.width, HudLayout.canvasWidth);
    expect(glasses.lastPage.single.capture, isTrue);
    expect(glasses.lastPage.single.content, contains('Open-source inference'));

    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.screen, HudScreen.fields);

    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.screen, HudScreen.results);
    expect(glasses.lastPage.first.content, contains('> Together AI'));

    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.isOpen, isFalse);

    await hud.dispose();
    await glasses.dispose();
  });

  test('empty results render a placeholder preview', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);

    await hud.open();
    expect(glasses.lastPage.first.content, '(no results)');
    expect(glasses.lastPage.last.content, contains('No results yet'));

    await hud.dispose();
    await glasses.dispose();
  });
}
