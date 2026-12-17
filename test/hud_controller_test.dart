import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/hud/hud_controller.dart';
import 'package:autumn_g2/hud/hud_text.dart';
import 'package:autumn_g2/models/hud_layout.dart';
import 'package:autumn_g2/services/autumn/autumn_models.dart';
import 'package:autumn_g2/services/glasses/glasses_service.dart';

class FakeGlasses implements GlassesService, HudRenderer {
  final _states = StreamController<GlassesConnectionState>.broadcast();
  final _inputs = StreamController<GlassesInputEvent>.broadcast();

  List<HudTextContainer> lastPage = const <HudTextContainer>[];
  int createCalls = 0;
  int rebuildCalls = 0;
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
    createCalls++;
    lastPage = containers;
  }

  @override
  Future<void> rebuildPage(List<HudTextContainer> containers) async {
    rebuildCalls++;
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
  AutumnRow row(String name, String description, {String? stage}) {
    return AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': name, 'source_id': 's1'},
      'description': <String, dynamic>{'value': description},
      if (stage != null) 'stage': <String, dynamic>{'value': stage},
      '_sources': <String, dynamic>{'s1': 'https://example.com/$name'},
    });
  }

  test('navigates results -> flat entry -> cross-entry scroll -> results', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    final rows = <AutumnRow>[
      row('Modal Labs', 'Serverless GPUs'),
      row('Together AI', 'Open-source inference'),
    ];

    await hud.open(rows: rows);
    expect(hud.screen, HudScreen.results);
    expect(glasses.createCalls, 1);
    expect(glasses.rebuildCalls, 0);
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
    expect(glasses.updates[2], contains('description: Open-source inference'));

    glasses.emit(GlassesEventKind.text, 1);
    await settle();
    expect(hud.rowIndex, 0);

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.entry);
    expect(glasses.rebuildCalls, 1);
    expect(hud.pageCount, 1);
    expect(glasses.lastPage, hasLength(1));
    final entry = glasses.lastPage.single;
    expect(entry.id, 3);
    expect(entry.name, 'entry');
    expect(entry.x, 0);
    expect(entry.y, 0);
    expect(entry.width, HudLayout.canvasWidth);
    expect(entry.height, HudLayout.canvasHeight);
    expect(entry.capture, isTrue);
    expect(entry.content, contains('[1/2] Modal Labs'));
    expect(entry.content, contains('name\nModal Labs'));
    expect(entry.content, contains('description\nServerless GPUs'));
    expect(entry.content, contains('Source: https://example.com/Modal Labs'));

    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.screen, HudScreen.entry);
    expect(hud.rowIndex, 1);
    expect(hud.pageIndex, 0);
    expect(glasses.updates[3], contains('[2/2] Together AI'));
    expect(glasses.updates[3], contains('description\nOpen-source inference'));

    glasses.emit(GlassesEventKind.text, 1);
    await settle();
    expect(hud.rowIndex, 0);
    expect(glasses.updates[3], contains('[1/2] Modal Labs'));
    expect(glasses.updates[3], contains('description\nServerless GPUs'));

    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.rowIndex, 1);
    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.rowIndex, 0);

    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.rowIndex, 1);
    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.screen, HudScreen.results);
    expect(glasses.rebuildCalls, 2);
    expect(glasses.lastPage, hasLength(2));
    expect(glasses.lastPage.first.content, contains('> Together AI'));
    expect(glasses.lastPage.last.content, contains('[2/2] Together AI'));

    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.isOpen, isFalse);

    await hud.dispose();
    await glasses.dispose();
  });

  test('entry pagination scrolls across pages and entries', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    final longDescription = List<String>.generate(
      160,
      (i) => 'finding-$i',
    ).join(' ');
    final rows = <AutumnRow>[
      row('Long Entry', longDescription, stage: 'Seed'),
      row('Second Entry', 'Short'),
    ];

    await hud.open(rows: rows);
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.entry);
    expect(hud.pageCount, greaterThan(1));
    expect(hud.pageIndex, 0);

    final firstPage = glasses.lastPage.single.content;
    expect(firstPage, contains('· 1/${hud.pageCount}'));
    expect(utf8ByteLength(firstPage), lessThanOrEqualTo(entryPageMaxBytes));
    expect(
      firstPage.split('\n').length,
      lessThanOrEqualTo(entryPageMaxLines),
    );

    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.rowIndex, 0);
    expect(hud.pageIndex, 1);
    expect(glasses.updates[3], contains('· 2/${hud.pageCount}'));
    expect(utf8ByteLength(glasses.updates[3]!), lessThanOrEqualTo(entryPageMaxBytes));
    expect(
      glasses.updates[3]!.split('\n').length,
      lessThanOrEqualTo(entryPageMaxLines),
    );

    while (hud.pageIndex < hud.pageCount - 1) {
      glasses.emit(GlassesEventKind.text, 2);
      await settle();
    }
    expect(hud.rowIndex, 0);

    final lastPage = hud.pageCount;
    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.rowIndex, 1);
    expect(hud.pageIndex, 0);
    expect(glasses.updates[3], contains('[2/2] Second Entry'));

    glasses.emit(GlassesEventKind.text, 1);
    await settle();
    expect(hud.rowIndex, 0);
    expect(hud.pageCount, lastPage);
    expect(hud.pageIndex, hud.pageCount - 1);
    expect(
      glasses.updates[3],
      contains('· ${hud.pageCount}/${hud.pageCount}'),
    );

    await hud.dispose();
    await glasses.dispose();
  });

  test('empty results render a placeholder preview', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);

    await hud.open();
    expect(glasses.lastPage.first.content, '(no results)');
    expect(glasses.lastPage.last.content, contains('No results yet'));

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.results);

    await hud.dispose();
    await glasses.dispose();
  });

  test('layout config updates split widths and text budgets', () async {
    final glasses = FakeGlasses();
    final hud = HudController(
      glasses,
      layout: const HudLayoutConfig(navWidth: 144, previewMaxChars: 100),
    );
    final rows = <AutumnRow>[
      row(
        'A very long company title',
        List<String>.generate(30, (i) => 'detail-$i').join(' '),
      ),
      row('Second', 'Short'),
    ];

    await hud.open(rows: rows);
    expect(glasses.createCalls, 1);
    var nav = glasses.lastPage.first;
    var preview = glasses.lastPage.last;
    expect(nav.width, 144);
    expect(preview.x, 148);
    expect(preview.width, HudLayout.canvasWidth - 144 - 4);
    expect(nav.content.split('\n').first.length, 16);
    expect(nav.content.split('\n').first, endsWith('...'));
    expect(preview.content.length, 100);
    expect(preview.content, endsWith('...'));

    hud.setLayout(
      const HudLayoutConfig(navWidth: 240, previewMaxChars: 300),
    );
    await hud.refreshLayout();
    expect(glasses.rebuildCalls, 1);
    nav = glasses.lastPage.first;
    preview = glasses.lastPage.last;
    expect(nav.width, 240);
    expect(preview.x, 244);
    expect(preview.width, 576 - 240 - 4);
    expect(preview.content.length, greaterThan(100));

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.entry);
    final rebuildsInEntry = glasses.rebuildCalls;
    hud.setLayout(const HudLayoutConfig(navWidth: 144, previewMaxChars: 250));
    await hud.refreshLayout();
    expect(glasses.rebuildCalls, rebuildsInEntry);

    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.screen, HudScreen.results);
    expect(glasses.lastPage.first.width, 144);

    await hud.dispose();
    await glasses.dispose();
  });
}
