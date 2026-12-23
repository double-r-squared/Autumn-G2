import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:autumn_g2/hud/hud_controller.dart';
import 'package:autumn_g2/hud/hud_text.dart';
import 'package:autumn_g2/models/saved_task.dart';
import 'package:autumn_g2/models/hud_layout.dart';
import 'package:autumn_g2/services/autumn/autumn_models.dart';
import 'package:autumn_g2/services/glasses/glasses_service.dart';
import 'package:autumn_g2/services/images/image_loader.dart';

class FakeGlasses implements GlassesService, HudRenderer, HudImageRenderer {
  final _states = StreamController<GlassesConnectionState>.broadcast();
  final _inputs = StreamController<GlassesInputEvent>.broadcast();

  List<HudTextContainer> lastPage = const <HudTextContainer>[];
  List<HudMenuItem> lastMenuItems = const <HudMenuItem>[];
  HudPage? lastHudPage;
  int createCalls = 0;
  int rebuildCalls = 0;
  final Map<int, String> updates = <int, String>{};
  final List<HudImageData> imageUpdates = <HudImageData>[];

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
  Future<void> createPage(
    List<HudTextContainer> containers, {
    List<HudMenuItem> menuItems = const <HudMenuItem>[],
  }) async {
    createCalls++;
    lastPage = containers;
    lastMenuItems = menuItems;
    lastHudPage = null;
  }

  @override
  Future<void> rebuildPage(
    List<HudTextContainer> containers, {
    List<HudMenuItem> menuItems = const <HudMenuItem>[],
  }) async {
    rebuildCalls++;
    lastPage = containers;
    lastMenuItems = menuItems;
    lastHudPage = null;
  }

  @override
  Future<void> createImagePage(HudPage page) async {
    createCalls++;
    lastHudPage = page;
    lastPage = page.textContainers;
    lastMenuItems = page.menuItems;
  }

  @override
  Future<void> rebuildImagePage(HudPage page) async {
    rebuildCalls++;
    lastHudPage = page;
    lastPage = page.textContainers;
    lastMenuItems = page.menuItems;
  }

  @override
  Future<void> updateImageRawData(HudImageData data) async {
    imageUpdates.add(data);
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

class _FakeImageLoader implements ImageLoader {
  final Map<String, List<int>> images;

  const _FakeImageLoader(this.images);

  @override
  Future<Uint8List?> load(String url) async {
    final bytes = images[url];
    return bytes == null ? null : Uint8List.fromList(bytes);
  }

  @override
  void dispose() {}
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

Uint8List solidPng(int value, {int size = 64}) {
  final image = img.Image(width: size, height: size, numChannels: 3);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      image.setPixelRgb(x, y, value, value, value);
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

HudTextContainer pageContainer(
  List<HudTextContainer> page,
  String name,
) =>
    page.firstWhere((container) => container.name == name);

void main() {
  AutumnRow row(String name, String description, {String? stage}) {
    return AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': name},
      'description': <String, dynamic>{
        'value': description,
        'source_id': 's1',
      },
      if (stage != null) 'stage': <String, dynamic>{'value': stage},
      '_sources': <String, dynamic>{'s1': 'https://example.com/$name'},
    });
  }

  test('navigates results -> full entry -> results with native scrolling', () async {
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
    expect(glasses.lastPage, hasLength(4));
    final nav = pageContainer(glasses.lastPage, 'nav');
    final previewHeader = pageContainer(glasses.lastPage, 'previewhdr');
    final preview = pageContainer(glasses.lastPage, 'preview');
    final capture = pageContainer(glasses.lastPage, 'capture');
    expect(nav.content, contains('> Modal Labs'));
    expect(nav.capture, isFalse);
    expect(previewHeader.content, 'Modal Labs\nDescription: Serverless GPUs');
    expect(previewHeader.capture, isFalse);
    expect(previewHeader.y, 0);
    expect(previewHeader.height, 68);
    expect(preview.capture, isFalse);
    expect(capture.capture, isTrue);
    expect(capture.content, isEmpty);
    expect(preview.y, 72);
    expect(preview.height, 216);
    expect(preview.content, contains('Source: https://example.com/Modal Labs'));
    expect(preview.content, isNot(contains('[1/2]')));
    expect(
      glasses.lastPage.any((container) => container.name == 'counter'),
      isFalse,
    );

    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.rowIndex, 1);
    expect(glasses.updates[1], contains('> Together AI'));
    expect(glasses.updates[7], 'Together AI\nDescription: Open-source inference');
    expect(glasses.updates[2], contains('Source: https://example.com/Together AI'));

    glasses.emit(GlassesEventKind.text, 1);
    await settle();
    expect(hud.rowIndex, 0);

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.results);
    expect(
      pageContainer(glasses.lastPage, 'nav').borderWidth,
      0,
    );
    expect(pageContainer(glasses.lastPage, 'nav').textColor, 4);
    expect(
      pageContainer(glasses.lastPage, 'preview-border').borderWidth,
      1,
    );
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.entry);
    expect(glasses.rebuildCalls, 2);
    expect(glasses.lastPage, hasLength(3));
    final entryHeader = pageContainer(glasses.lastPage, 'profile');
    final entry = pageContainer(glasses.lastPage, 'entry');
    final entryCounter = pageContainer(glasses.lastPage, 'counter');
    expect(entryHeader.id, 5);
    expect(entryHeader.x, 0);
    expect(entryHeader.y, 0);
    expect(entryHeader.width, HudLayout.canvasWidth - HudLayoutConfig.counterWidth - HudLayoutConfig.gap);
    expect(entryHeader.height, 68);
    expect(entryHeader.content, 'Modal Labs\nDescription: Serverless GPUs');
    expect(entry.id, 3);
    expect(entry.name, 'entry');
    expect(entry.x, 0);
    expect(entry.y, 72);
    expect(entry.width, HudLayout.canvasWidth);
    expect(entry.height, 216);
    expect(entry.capture, isTrue);
    expect(entry.content, contains('Source: https://example.com/Modal Labs'));
    expect(entry.content, isNot(contains('Description: Serverless GPUs')));
    expect(entry.content, isNot(contains('[1/2]')));
    expect(entry.content, isNot(contains('Name: Modal Labs')));
    expect(entryCounter.content, '1/2');
    expect(entryCounter.capture, isFalse);

    // Native boundary scroll at the bottom advances to the next entry.
    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.screen, HudScreen.entry);
    expect(hud.rowIndex, 1);
    expect(
      glasses.updates[5],
      'Together AI\nDescription: Open-source inference',
    );
    expect(
      glasses.updates[3],
      contains('Source: https://example.com/Together AI'),
    );
    expect(glasses.updates[6], '2/2');

    // Top boundary stays on the current entry; bottom wraps around.
    glasses.emit(GlassesEventKind.text, 1);
    await settle();
    expect(hud.rowIndex, 1);
    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.rowIndex, 0);
    expect(glasses.updates[5], 'Modal Labs\nDescription: Serverless GPUs');
    expect(
      glasses.updates[3],
      contains('Source: https://example.com/Modal Labs'),
    );
    expect(glasses.updates[6], '1/2');

    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.screen, HudScreen.results);
    expect(glasses.rebuildCalls, 3);
    expect(glasses.lastPage, hasLength(4));
    expect(glasses.lastPage.first.content, contains('> Modal Labs'));
    expect(
      pageContainer(glasses.lastPage, 'previewhdr').content,
      'Modal Labs\nDescription: Serverless GPUs',
    );
    expect(
      pageContainer(glasses.lastPage, 'preview').content,
      contains('Source: https://example.com/Modal Labs'),
    );
    expect(
      glasses.lastPage.any((container) => container.name == 'counter'),
      isFalse,
    );

    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.isOpen, isTrue);
    expect(hud.screen, HudScreen.results);

    await hud.dispose();
    await glasses.dispose();
  });

  test('entry body uses one full native-scroll container', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    final longDescription = List<String>.generate(
      160,
      (i) => 'finding-$i',
    ).join(' ');
    final longRow = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Long Entry'},
      'stage': <String, dynamic>{'value': 'Seed'},
      'description': <String, dynamic>{
        'value': longDescription,
        'source_id': 's1',
      },
      '_sources': <String, dynamic>{
        's1': 'https://example.com/Long Entry',
      },
    });
    final rows = <AutumnRow>[
      longRow,
      row('Second Entry', 'Short'),
    ];

    await hud.open(rows: rows);
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.results);
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.entry);

    final body = pageContainer(glasses.lastPage, 'entry').content;
    expect(
      pageContainer(glasses.lastPage, 'profile').content,
      'Long Entry\nStage: Seed',
    );
    expect(body, startsWith('Description: finding-0'));
    expect(body, contains('finding-159'));
    expect(body, contains('Source: https://example.com/Long Entry'));
    expect(body, isNot(contains('[1/2]')));
    expect(pageContainer(glasses.lastPage, 'counter').content, '1/2');
    expect(body.runes.length, greaterThan(hudPageContentLimit));
    expect(
      glasses.updates[3],
      clampHudText(body),
    );
    expect(
      glasses.updates[3]!.runes.length,
      lessThanOrEqualTo(hudUpgradeContentLimit),
    );

    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.screen, HudScreen.entry);
    expect(hud.rowIndex, 1);
    expect(
      glasses.updates[5],
      'Second Entry\nDescription: Short',
    );
    expect(
      glasses.updates[3],
      startsWith('Source: https://example.com/Second Entry'),
    );
    expect(glasses.updates[6], '2/2');

    glasses.emit(GlassesEventKind.text, 1);
    await settle();
    expect(hud.rowIndex, 1);

    await hud.dispose();
    await glasses.dispose();
  });

  test('empty results render a placeholder preview', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);

    await hud.open();
    expect(glasses.lastPage.first.content, '(no results)');
    expect(
      pageContainer(glasses.lastPage, 'previewhdr').content,
      'No entries yet',
    );
    expect(
      pageContainer(glasses.lastPage, 'preview').content.replaceAll('\n', ' '),
      contains('Ask Autumn on the phone, then open the HUD.'),
    );
    expect(
      glasses.lastPage.any((container) => container.name == 'counter'),
      isFalse,
    );

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.results);

    await hud.dispose();
    await glasses.dispose();
  });

  test('chat history keeps the entire log in one native-scroll container', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    final prompts = <String>[
      for (var i = 0; i < 8; i++)
        'Find researchers line $i in Cascadia with enough words to wrap across the chat width',
    ];
    final responses = <String>[
      for (var i = 0; i < 8; i++)
        'Response $i with details about every matching row and source for review',
    ];
    final task = SavedTask(
      id: 'a',
      title: 'Task A',
      prompts: prompts,
      responses: responses,
      hasPrompted: true,
      createdAt: DateTime(2026, 12, 17),
    );
    await hud.openTasks(<SavedTask>[task], activeTaskId: 'a');
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.chat);

    final allLines = chatContentLines(prompts: prompts, responses: responses);
    final chat = pageContainer(glasses.lastPage, 'chat');
    expect(chat.content, chatPageText(allLines));
    expect(chat.content, contains('/ Find researchers line 0'));
    expect(chat.content, contains('> Response 7'));
    expect(chat.content.runes.length, greaterThan(1000));
    expect(glasses.updates[3], chatPageText(allLines));

    glasses.updates.remove(3);
    glasses.updates.remove(9);
    glasses.emit(GlassesEventKind.text, 1);
    await settle();
    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.screen, HudScreen.chat);
    expect(glasses.updates[3], isNull);
    expect(glasses.updates[9], isNull);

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
    var nav = pageContainer(glasses.lastPage, 'nav');
    var header = pageContainer(glasses.lastPage, 'previewhdr');
    var preview = pageContainer(glasses.lastPage, 'preview');
    expect(nav.x, 0);
    expect(nav.width, 144);
    expect(header.x, 148);
    expect(header.width, HudLayout.canvasWidth - 144 - 4);
    expect(preview.x, 148);
    expect(preview.y, 72);
    expect(preview.width, HudLayout.canvasWidth - 144 - 4);
    expect(nav.content.split('\n').first.length, 12);
    expect(nav.content.split('\n').first, endsWith('...'));
    expect(header.content, startsWith('A very long company title'));
    expect(header.content, contains('Description: detail-0'));
    expect(header.content, endsWith('...'));
    expect(
      preview.content.replaceAll('\n', ' '),
      contains('Source: https://example.com/A very long company title'),
    );

    hud.setLayout(
      const HudLayoutConfig(navWidth: 240, previewMaxChars: 300),
    );
    await hud.refreshLayout();
    expect(glasses.rebuildCalls, 1);
    nav = pageContainer(glasses.lastPage, 'nav');
    header = pageContainer(glasses.lastPage, 'previewhdr');
    preview = pageContainer(glasses.lastPage, 'preview');
    expect(nav.width, 240);
    expect(header.x, 244);
    expect(header.width, 576 - 240 - 4);
    expect(preview.x, 244);
    expect(preview.width, 576 - 240 - 4);
    expect(header.content, contains('A very long'));

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.results);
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

    final task = SavedTask(
      id: 't1',
      title: 'A very long task title',
      rows: rows,
      createdAt: DateTime(2026, 12, 17),
    );
    await hud.openTasks(<SavedTask>[task], activeTaskId: 't1');
    final taskPreview = pageContainer(glasses.lastPage, 'preview');
    expect(taskPreview.content.length, lessThanOrEqualTo(250));
    expect(taskPreview.content, startsWith('A very long task title\n2 results'));

    await hud.dispose();
    await glasses.dispose();
  });

  test('results preview truncates body by preview chars setting with ellipsis', () async {
    final glasses = FakeGlasses();
    final hud = HudController(
      glasses,
      layout: const HudLayoutConfig(previewMaxChars: 120),
    );
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Preview Row'},
      'summary': <String, dynamic>{
        'value': List<String>.filled(20, 'summary-word').join(' '),
      },
      'detail': <String, dynamic>{
        'value': List<String>.filled(20, 'detail-word').join(' '),
      },
      'stage': <String, dynamic>{'value': 'Series B'},
    });
    await hud.open(rows: <AutumnRow>[row]);
    final body = pageContainer(glasses.lastPage, 'preview').content;
    expect(body.runes.length, lessThanOrEqualTo(120));
    expect(body.split('\n').length, lessThanOrEqualTo(previewBodyMaxLines));
    expect(body, endsWith('...'));
    expect(
      pageContainer(glasses.lastPage, 'previewhdr').content,
      startsWith('Preview Row\nSummary:'),
    );
    expect(
      pageContainer(glasses.lastPage, 'preview').capture,
      isFalse,
    );
    expect(
      pageContainer(glasses.lastPage, 'capture').capture,
      isTrue,
    );

    await hud.dispose();
    await glasses.dispose();
  });

  test('preview body wraps at the preview width for both collapsed and expanded states', () async {
    final glasses = FakeGlasses();
    final hud = HudController(
      glasses,
      layout: const HudLayoutConfig(previewMaxChars: 120),
    );
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Preview Row'},
      'stage': <String, dynamic>{'value': 'Seed'},
      'description': <String, dynamic>{
        'value':
            'Graph theory focus: Graph algorithms for resilient networks; '
            'spectral graph theory; planar separators and a longer '
            'https://example.org/people/avery-chen profile link.',
      },
    });
    await hud.open(rows: <AutumnRow>[row]);
    final columns = ((HudLayout.canvasWidth -
                HudLayoutConfig.defaultNavWidth -
                HudLayoutConfig.gap -
                12) ~/
            10)
        .clamp(8, 60);
    final collapsed = pageContainer(glasses.lastPage, 'preview');
    expect(collapsed.capture, isFalse);
    expect(pageContainer(glasses.lastPage, 'capture').capture, isTrue);
    for (final line in collapsed.content.split('\n')) {
      expect(line.runes.length, lessThanOrEqualTo(columns));
    }

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    final expanded = pageContainer(glasses.lastPage, 'preview');
    expect(expanded.x, collapsed.x);
    expect(expanded.y, collapsed.y);
    expect(expanded.width, collapsed.width);
    expect(expanded.height, collapsed.height);
    expect(expanded.padding, collapsed.padding);
    expect(expanded.capture, isTrue);
    expect(
      glasses.lastPage.any((container) => container.name == 'capture'),
      isFalse,
    );
    for (final line in expanded.content.split('\n')) {
      expect(line.runes.length, lessThanOrEqualTo(columns));
    }
    expect(
      expanded.content.split('\n'),
      isNot(contains('resilient networks;')),
    );
    expect(
      expanded.content.replaceAll('\n', ' '),
      contains('resilient networks; spectral graph theory; planar separators'),
    );

    await hud.dispose();
    await glasses.dispose();
  });

  test('results click expands preview to full scrollable text then opens entry', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    final longRow = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Long Row'},
      'stage': <String, dynamic>{'value': 'Seed'},
      'description': <String, dynamic>{
        'value': List<String>.generate(120, (i) => 'finding-$i').join(' '),
        'source_id': 's1',
      },
      '_sources': <String, dynamic>{
        's1': 'https://example.com/Long Row',
      },
    });
    final rows = <AutumnRow>[
      longRow,
      row('Second', 'Short'),
    ];

    await hud.open(rows: rows);
    final truncated = pageContainer(glasses.lastPage, 'preview').content;
    expect(truncated, endsWith('...'));
    expect(
      truncated.runes.length,
      lessThanOrEqualTo(HudLayoutConfig.defaultPreviewChars),
    );
    expect(
      truncated.split('\n').length,
      lessThanOrEqualTo(previewBodyMaxLines),
    );

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.results);
    expect(
      pageContainer(glasses.lastPage, 'preview').content,
      contains('finding-119'),
    );
    expect(
      pageContainer(glasses.lastPage, 'preview-border').borderWidth,
      1,
    );
    expect(pageContainer(glasses.lastPage, 'nav').borderWidth, 0);
    expect(pageContainer(glasses.lastPage, 'nav').textColor, 4);

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.entry);
    expect(
      pageContainer(glasses.lastPage, 'entry').content,
      contains('finding-119'),
    );

    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.screen, HudScreen.results);
    expect(pageContainer(glasses.lastPage, 'preview').content, endsWith('...'));
    expect(
      glasses.lastPage.any((container) => container.name == 'preview-border'),
      isFalse,
    );
    expect(pageContainer(glasses.lastPage, 'nav').borderWidth, 1);
    expect(pageContainer(glasses.lastPage, 'nav').textColor, 4);

    // Double-click while expanded returns to the collapsed menu-focus state.
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(
      pageContainer(glasses.lastPage, 'preview-border').borderWidth,
      1,
    );
    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.screen, HudScreen.results);
    expect(pageContainer(glasses.lastPage, 'preview').content, endsWith('...'));
    expect(
      glasses.lastPage.any((container) => container.name == 'preview-border'),
      isFalse,
    );
    expect(pageContainer(glasses.lastPage, 'nav').borderWidth, 1);
    expect(pageContainer(glasses.lastPage, 'nav').textColor, 4);

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(
      pageContainer(glasses.lastPage, 'preview').content,
      contains('finding-119'),
    );
    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.rowIndex, 1);
    expect(glasses.updates[1], contains('> Second'));
    expect(glasses.updates[7], 'Second\nDescription: Short');
    expect(
      glasses.updates[2],
      contains('Source: https://example.com/Second'),
    );
    expect(glasses.updates[2], isNot(contains('finding-119')));
    expect(
      pageContainer(glasses.lastPage, 'preview-border').borderWidth,
      1,
    );
    expect(pageContainer(glasses.lastPage, 'nav').borderWidth, 0);
    expect(pageContainer(glasses.lastPage, 'nav').textColor, 4);

    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.rowIndex, 0);
    expect(glasses.updates[1], contains('> Long Row'));
    expect(glasses.updates[2], contains('finding-119'));
    expect(
      pageContainer(glasses.lastPage, 'preview-border').borderWidth,
      1,
    );

    await hud.dispose();
    await glasses.dispose();
  });

  test('tasks and results menus add top and bottom fade gradients', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    final task = SavedTask(
      id: 't1',
      title: 'Task A',
      rows: <AutumnRow>[row('Modal Labs', 'Serverless GPUs')],
      createdAt: DateTime(2026, 12, 17),
    );
    await hud.openTasks(<SavedTask>[task], activeTaskId: 't1');
    final tasksPage = glasses.lastHudPage!;
    expect(tasksPage.imageContainers.map((c) => c.name), <String>[
      'nav-fade-top',
      'nav-fade-bot',
    ]);
    final top = tasksPage.imageContainers.first;
    final bottom = tasksPage.imageContainers.last;
    expect(top.x, 1);
    expect(top.y, 1);
    expect(top.width, HudLayoutConfig.defaultNavWidth - 2);
    expect(top.height, 64);
    expect(top.zOrder, 0);
    expect(bottom.y, HudLayout.canvasHeight - 1 - 64);
    expect(bottom.zOrder, 1);
    expect(tasksPage.imageData, hasLength(2));
    expect(
      tasksPage.imageData.every((d) => d.imageData.isNotEmpty),
      isTrue,
    );
    expect(
      tasksPage.imageData.first.imageData.length,
      (HudLayoutConfig.defaultNavWidth - 2) * 64,
    );

    await hud.open(rows: <AutumnRow>[row('Modal Labs', 'Serverless GPUs')]);
    final resultsPage = glasses.lastHudPage!;
    expect(resultsPage.imageContainers.map((c) => c.name), <String>[
      'nav-fade-top',
      'nav-fade-bot',
    ]);
    expect(resultsPage.imageContainers.first.zOrder, 0);
    expect(resultsPage.imageContainers.last.zOrder, 1);
    expect(
      pageContainer(glasses.lastPage, 'nav').zOrder,
      2,
    );
    expect(
      pageContainer(glasses.lastPage, 'preview').zOrder,
      4,
    );

    await hud.dispose();
    await glasses.dispose();
  });

  test('profile entry renders headshot header and updates image across entries', () async {
    final glasses = FakeGlasses();
    final loader = _FakeImageLoader(<String, List<int>>{
      '/dev/a.png': solidPng(80),
      '/dev/b.png': solidPng(200),
    });
    final hud = HudController(glasses, imageLoader: loader);
    AutumnRow profile(String name, String image, String location) {
      return AutumnRow.fromJson(<String, dynamic>{
        'name': <String, dynamic>{'value': name},
        'headline': <String, dynamic>{'value': 'Sample headline for $name'},
        'image_url': <String, dynamic>{'value': image},
        'location': <String, dynamic>{'value': location},
        'about': <String, dynamic>{
          'value': List<String>.filled(6, 'About $name. ').join(),
        },
        'experience': <String, dynamic>{
          'value': <String>['Role one at $name', 'Role two at $name'],
        },
      });
    }

    final rows = <AutumnRow>[
      profile('Claude Shannon', '/dev/a.png', 'Cambridge, Massachusetts'),
      profile('Grace Hopper', '/dev/b.png', 'Arlington, Virginia'),
    ];

    await hud.open(rows: rows, kind: 'person');
    expect(glasses.lastPage.first.content, contains('> Claude Sh...'));
    expect(
      pageContainer(glasses.lastPage, 'previewhdr').content,
      contains('Sample headline'),
    );
    expect(
      pageContainer(glasses.lastPage, 'preview').content,
      contains('LOCATION: Cambridge'),
    );
    final resultsPage = glasses.lastHudPage!;
    expect(resultsPage.imageContainers, hasLength(3));
    final previewImage = resultsPage.imageContainers.firstWhere(
      (c) => c.name == 'previewimg',
    );
    expect(previewImage.id, 4);
    expect(resultsPage.imageContainers.map((c) => c.name), <String>[
      'nav-fade-top',
      'nav-fade-bot',
      'previewimg',
    ]);
    final previewData = resultsPage.imageData
        .firstWhere((data) => data.containerName == 'previewimg')
        .imageData;
    expect(previewData, hasLength(64 * 64));
    expect(previewData.any((value) => value > 0), isTrue);
    expect(
      resultsPage.textContainers.any((c) => c.name == 'previewhdr'),
      isTrue,
    );
    expect(pageContainer(glasses.lastPage, 'preview').y, 72);
    expect(pageContainer(glasses.lastPage, 'preview').height, 216);

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.results);
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    await settle();
    expect(hud.screen, HudScreen.entry);
    final page = glasses.lastHudPage;
    expect(page, isNotNull);
    expect(page!.imageContainers, hasLength(1));
    expect(page.imageContainers.single.id, 4);
    expect(page.imageContainers.single.name, 'headshot');
    expect(page.imageContainers.single.x, 6);
    expect(page.imageContainers.single.y, 6);
    expect(page.imageContainers.single.width, 64);
    expect(page.imageData, hasLength(1));
    expect(page.imageData.single.imageData, hasLength(64 * 64));
    expect(page.imageData.single.imageData.any((value) => value > 0), isTrue);

    final header = page.textContainers.first;
    expect(header.id, 5);
    expect(header.name, 'profile');
    expect(header.x, 78);
    expect(header.width, HudLayout.canvasWidth - 78 - HudLayoutConfig.counterWidth - HudLayoutConfig.gap);
    expect(header.capture, isFalse);
    expect(header.content, startsWith('Claude Shannon'));
    final body = page.textContainers.firstWhere((c) => c.id == 3);
    expect(body.id, 3);
    expect(body.name, 'entry');
    expect(body.y, 72);
    expect(body.height, 216);
    expect(body.capture, isTrue);
    expect(body.content, contains('LOCATION: Cambridge, Massachusetts'));
    expect(body.content, isNot(contains('Source:')));
    final counter = page.textContainers.firstWhere((c) => c.id == 6);
    expect(counter.name, 'counter');
    expect(counter.content, '1/2');
    expect(counter.capture, isFalse);

    // Bottom boundary advances to the next profile in place.
    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.screen, HudScreen.entry);
    expect(hud.rowIndex, 1);
    expect(glasses.updates[5], contains('Grace Hopper'));
    expect(
      glasses.updates[3],
      contains('LOCATION: Arlington, Virginia'),
    );
    expect(glasses.updates[6], '2/2');
    expect(glasses.imageUpdates, isNotEmpty);
    expect(glasses.imageUpdates.last.containerName, 'headshot');
    expect(glasses.imageUpdates.last.imageData, hasLength(64 * 64));
    expect(glasses.imageUpdates.last.imageData.any((value) => value > 0), isTrue);

    await hud.dispose();
    await glasses.dispose();
  });

  test('company logo entries use the header/logo containers and update across rows', () async {
    final glasses = FakeGlasses();
    final loader = _FakeImageLoader(<String, List<int>>{
      '/dev/modal.png': solidPng(120),
      '/dev/together.png': solidPng(220),
    });
    final hud = HudController(glasses, imageLoader: loader);
    AutumnRow company(String name, String logo, String location) {
      return AutumnRow.fromJson(<String, dynamic>{
        'name': <String, dynamic>{'value': name},
        'logo_url': <String, dynamic>{'value': logo},
        'location': <String, dynamic>{'value': location},
        'description': <String, dynamic>{'value': 'AI infrastructure.'},
      });
    }

    final rows = <AutumnRow>[
      company('Modal Labs', '/dev/modal.png', 'New York, NY'),
      company('Together AI', '/dev/together.png', 'San Francisco, CA'),
    ];

    await hud.open(rows: rows, kind: 'company');
    expect(glasses.lastPage.first.content, contains('> Modal Labs'));

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.results);
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    await settle();
    expect(hud.screen, HudScreen.entry);
    final page = glasses.lastHudPage;
    expect(page, isNotNull);
    expect(page!.imageContainers, hasLength(1));
    expect(page.imageContainers.single.id, 4);
    expect(page.imageContainers.single.name, 'logo');
    expect(page.imageContainers.single.x, 6);
    expect(page.imageContainers.single.y, 6);
    expect(page.imageContainers.single.width, 64);
    expect(page.imageData, hasLength(1));
    expect(page.imageData.single.imageData, hasLength(64 * 64));
    expect(page.imageData.single.containerName, 'logo');

    final header = page.textContainers.firstWhere((c) => c.id == 5);
    expect(header.name, 'company');
    expect(header.x, 78);
    expect(header.width, HudLayout.canvasWidth - 78 - HudLayoutConfig.counterWidth - HudLayoutConfig.gap);
    expect(header.capture, isFalse);
    expect(header.content, startsWith('Modal Labs'));
    expect(header.content, contains('New York, NY'));
    final body = page.textContainers.firstWhere((c) => c.id == 3);
    expect(body.name, 'entry');
    expect(body.y, 72);
    expect(body.height, 216);
    expect(body.capture, isTrue);
    expect(body.content, contains('Description: AI infrastructure.'));
    expect(body.content, isNot(contains('Name: Modal Labs')));
    expect(body.content, isNot(contains('Logo url')));
    expect(body.content, isNot(contains('New York, NY')));
    expect(page.textContainers.firstWhere((c) => c.id == 6).content, '1/2');

    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(hud.screen, HudScreen.entry);
    expect(hud.rowIndex, 1);
    expect(glasses.updates[5], contains('Together AI'));
    expect(glasses.updates[3], contains('Description: AI infrastructure.'));
    expect(glasses.updates[3], isNot(contains('Name: Together AI')));
    expect(glasses.updates[3], isNot(contains('San Francisco, CA')));
    expect(glasses.updates[6], '2/2');
    expect(glasses.imageUpdates, isNotEmpty);
    expect(glasses.imageUpdates.last.containerName, 'logo');
    expect(glasses.imageUpdates.last.imageData, hasLength(64 * 64));
    expect(glasses.imageUpdates.last.imageData.any((value) => value > 0), isTrue);

    await hud.dispose();
    await glasses.dispose();
  });

  test('tasks list navigates task -> results -> entry and back', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    final taskA = SavedTask(
      id: 'a',
      title: 'Task A',
      prompts: const <String>['Find Modal Labs'],
      rows: <AutumnRow>[row('Modal Labs', 'Serverless GPUs')],
      outputKind: 'research',
      createdAt: DateTime(2026, 12, 17),
    );
    final taskB = SavedTask(
      id: 'b',
      title: 'Task B',
      prompts: const <String>['Find Together AI'],
      rows: <AutumnRow>[row('Together AI', 'Open-source inference')],
      outputKind: 'research',
      createdAt: DateTime(2026, 12, 18),
    );

    await hud.openTasks(<SavedTask>[taskA, taskB], activeTaskId: 'b');
    expect(hud.screen, HudScreen.tasks);
    expect(hud.taskIndex, 1);
    expect(glasses.createCalls, 1);
    expect(glasses.lastPage, hasLength(3));
    final taskNav = pageContainer(glasses.lastPage, 'nav');
    expect(taskNav.x, 0);
    expect(taskNav.width, 160);
    expect(taskNav.y, 0);
    expect(taskNav.height, 288);
    expect(taskNav.borderWidth, 1);
    expect(taskNav.borderRadius, 4);
    expect(taskNav.padding, 6);
    expect(taskNav.content, contains('> Task B'));
    expect(taskNav.content, contains('   Task A'));
    expect(taskNav.textColor, 4);
    expect(glasses.lastMenuItems.map((item) => item.id), <int>[1, 2]);
    expect(glasses.lastMenuItems.map((item) => item.name), <String>[
      'New Task',
      'Select Model',
    ]);
    final taskPreviewContainer = pageContainer(glasses.lastPage, 'preview');
    expect(taskPreviewContainer.y, 0);
    expect(taskPreviewContainer.height, 288);
    expect(taskPreviewContainer.capture, isFalse);
    expect(
      pageContainer(glasses.lastPage, 'capture').capture,
      isTrue,
    );
    expect(taskPreviewContainer.content, startsWith('Task B\n1 result'));
    expect(taskPreviewContainer.content, contains('· Together AI'));
    expect(
      glasses.lastPage.any((container) => container.name == 'counter'),
      isFalse,
    );

    glasses.emit(GlassesEventKind.text, 1);
    await settle();
    expect(hud.taskIndex, 0);
    expect(glasses.updates[1], contains('> Task A'));
    expect(glasses.updates[2], startsWith('Task A\n1 result'));

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.results);
    expect(hud.rows.single.title, 'Modal Labs');
    expect(glasses.lastPage.first.content, contains('> Modal Labs'));
    expect(glasses.lastPage.first.textColor, 4);
    expect(
      pageContainer(glasses.lastPage, 'previewhdr').content,
      'Modal Labs\nDescription: Serverless GPUs',
    );
    expect(
      pageContainer(glasses.lastPage, 'preview').content,
      contains('Source: https://example.com/Modal Labs'),
    );
    expect(
      glasses.lastPage.any((container) => container.name == 'counter'),
      isFalse,
    );

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.results);
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.entry);
    expect(
      pageContainer(glasses.lastPage, 'profile').content,
      'Modal Labs\nDescription: Serverless GPUs',
    );
    expect(
      pageContainer(glasses.lastPage, 'entry').content,
      contains('Source: https://example.com/Modal Labs'),
    );
    expect(pageContainer(glasses.lastPage, 'counter').content, '1/1');

    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.screen, HudScreen.results);

    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.screen, HudScreen.tasks);
    final taskNavAgain = pageContainer(glasses.lastPage, 'nav');
    expect(taskNavAgain.content, contains('> Task A'));
    expect(taskNavAgain.textColor, 4);
    expect(
      glasses.lastPage.any((container) => container.name == 'counter'),
      isFalse,
    );

    // Double tap no longer turns the display off; the contextual menu owns it.
    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.isOpen, isTrue);
    expect(hud.screen, HudScreen.tasks);

    await hud.dispose();
    await glasses.dispose();
  });

  test('empty tasks screen shows a placeholder and stays open on double click', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);

    await hud.openTasks(const <SavedTask>[]);
    expect(hud.screen, HudScreen.tasks);
    expect(glasses.lastPage, hasLength(3));
    expect(pageContainer(glasses.lastPage, 'nav').content, '(no tasks)');
    expect(pageContainer(glasses.lastPage, 'nav').borderWidth, 1);
    expect(pageContainer(glasses.lastPage, 'nav').textColor, 4);
    expect(
      pageContainer(glasses.lastPage, 'preview').content,
      'No tasks yet.\n\nUse the menu to start a new task.',
    );
    expect(glasses.lastMenuItems.map((item) => item.id), <int>[1, 2]);
    expect(
      glasses.lastPage.any((container) => container.name == 'counter'),
      isFalse,
    );

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.tasks);

    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.isOpen, isTrue);

    await hud.dispose();
    await glasses.dispose();
  });

  test('showTaskResults jumps to a task results view and back to tasks', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    final taskA = SavedTask(
      id: 'a',
      title: 'Task A',
      rows: <AutumnRow>[row('Modal Labs', 'Serverless GPUs')],
      outputKind: 'research',
      createdAt: DateTime(2026, 12, 17),
    );
    final taskB = SavedTask(
      id: 'b',
      title: 'Task B',
      rows: <AutumnRow>[
        row('Together AI', 'Open-source inference'),
        row('Baseten', 'Model serving'),
      ],
      outputKind: 'research',
      createdAt: DateTime(2026, 12, 18),
    );

    await hud.showTaskResults(
      <SavedTask>[taskA, taskB],
      taskId: 'b',
      rowIndex: 1,
    );    expect(hud.screen, HudScreen.results);
    expect(hud.rows, hasLength(2));
    expect(hud.rowIndex, 1);
    expect(glasses.lastPage.first.content, contains('> Baseten'));
    expect(
      pageContainer(glasses.lastPage, 'previewhdr').content,
      'Baseten\nDescription: Model serving',
    );
    expect(
      pageContainer(glasses.lastPage, 'preview').content,
      contains('Source: https://example.com/Baseten'),
    );
    expect(
      glasses.lastPage.any((container) => container.name == 'counter'),
      isFalse,
    );

    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    expect(hud.screen, HudScreen.tasks);
    expect(pageContainer(glasses.lastPage, 'nav').content, contains('> Task B'));
    expect(
      glasses.lastPage.any((container) => container.name == 'counter'),
      isFalse,
    );
    expect(pageContainer(glasses.lastPage, 'preview').y, 0);
    expect(pageContainer(glasses.lastPage, 'preview').height, 288);

    await hud.dispose();
    await glasses.dispose();
  });

  test('task nav windows to six rows and shows overflow arrows', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    final tasks = List<SavedTask>.generate(
      9,
      (i) => SavedTask(
        id: 't$i',
        title: 'Task $i',
        rows: <AutumnRow>[row('Row $i', 'Details')],
        createdAt: DateTime(2026, 12, 17),
      ),
    );

    await hud.openTasks(tasks, activeTaskId: 't4');
    final nav = pageContainer(glasses.lastPage, 'nav');
    expect(nav.y, 0);
    expect(nav.height, 288);
    expect(nav.borderWidth, 1);
    expect(nav.content, contains('> Task 4'));
    expect(nav.content, contains('↑'));
    expect(nav.content, contains('↓'));
    expect(nav.content.split('\n'), hasLength(8));
    expect(glasses.lastMenuItems, hasLength(2));
    expect(glasses.lastMenuItems.first.id, 1);
    expect(glasses.lastMenuItems.first.name, 'New Task');
    expect(glasses.lastMenuItems.last.id, 2);
    expect(glasses.lastMenuItems.last.name, 'Select Model');

    await hud.dispose();
    await glasses.dispose();
  });

  test('contextual Select Model opens an on-screen picker container', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    var tier = 'ranger';
    hud.currentModelTier = () => tier;
    hud.onSelectModelTier = (value) => tier = value;
    final task = SavedTask(
      id: 'a',
      title: 'Task A',
      rows: <AutumnRow>[row('Modal Labs', 'Serverless GPUs')],
      createdAt: DateTime(2026, 12, 17),
    );
    await hud.openTasks(<SavedTask>[task], activeTaskId: 'a');
    expect(glasses.lastMenuItems.map((item) => item.name), <String>[
      'New Task',
      'Select Model',
    ]);

    // Select Model opens an on-screen picker container, not menu items.
    glasses.emit(GlassesEventKind.menu, 2);
    await settle();
    await settle();
    expect(glasses.lastMenuItems.map((item) => item.name), <String>[
      'New Task',
      'Select Model',
    ]);
    var picker = pageContainer(glasses.lastPage, 'model-picker');
    expect(picker.id, 17);
    expect(picker.capture, isTrue);
    expect(picker.borderWidth, 1);
    expect(picker.content, '> [Ranger]\n   Scout\n   Magpie');
    expect(picker.content, isNot(contains('Select Model')));
    expect(picker.content, isNot(contains('Tap: select')));
    expect(picker.content, isNot(contains('Double-tap: back')));

    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(glasses.updates[17], contains('> Scout'));
    expect(glasses.updates[17], contains('   [Ranger]'));
    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(glasses.updates[17], contains('> Magpie'));
    glasses.emit(GlassesEventKind.text, 1);
    await settle();
    expect(glasses.updates[17], contains('> Scout'));

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    await settle();
    expect(tier, 'scout');
    expect(glasses.lastPage.first.name, 'nav');
    expect(glasses.lastMenuItems.map((item) => item.name), <String>[
      'New Task',
      'Select Model',
    ]);

    // Reopen, verify current bracket, then double-click cancels.
    glasses.emit(GlassesEventKind.menu, 2);
    await settle();
    await settle();
    picker = pageContainer(glasses.lastPage, 'model-picker');
    expect(picker.content, '   Ranger\n> [Scout]\n   Magpie');
    glasses.emit(GlassesEventKind.system, 3);
    await settle();
    await settle();
    expect(tier, 'scout');
    expect(glasses.lastPage.first.name, 'nav');

    await hud.dispose();
    await glasses.dispose();
  });

  test('contextual menu starts a new task, drafts, and sends from preview', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    SavedTask? draft;
    String? sentId;
    String? sentPrompt;
    hud.onCreateDraftTask = () {
      draft = SavedTask(
        id: 'draft-1',
        title: 'New task',
        isDraft: true,
        createdAt: DateTime(2026, 12, 18),
      );
      return draft!;
    };
    hud.onSendNewTask = (taskId, prompt) async {
      sentId = taskId;
      sentPrompt = prompt;
    };

    final taskA = SavedTask(
      id: 'a',
      title: 'Task A',
      prompts: const <String>['Find Modal Labs'],
      rows: <AutumnRow>[row('Modal Labs', 'Serverless GPUs')],
      createdAt: DateTime(2026, 12, 17),
    );
    await hud.openTasks(<SavedTask>[taskA], activeTaskId: 'a');
    expect(glasses.lastMenuItems.map((item) => item.name), <String>[
      'New Task',
      'Select Model',
    ]);
    final taskNav = pageContainer(glasses.lastPage, 'nav');
    expect(taskNav.borderWidth, 1);
    expect(taskNav.borderRadius, 4);
    expect(taskNav.padding, 6);
    expect(taskNav.x, 0);
    expect(taskNav.content, contains('> Task A'));

    // Unknown contextual-menu ids are ignored; tasks stay in the on-screen nav.
    glasses.emit(GlassesEventKind.menu, 99);
    await settle();
    expect(hud.taskIndex, 0);

    // The New Task contextual-menu item opens the draft composer.
    glasses.emit(GlassesEventKind.menu, 1);
    await settle();
    await settle();
    expect(draft, isNotNull);
    final draftNav = pageContainer(glasses.lastPage, 'nav');
    expect(draftNav.borderWidth, 1);
    expect(draftNav.content, contains('> New task'));
    expect(
      pageContainer(glasses.lastPage, 'preview').content,
      contains('Speak now'),
    );
    expect(
      glasses.lastPage.any((container) => container.name == 'tasks-title'),
      isFalse,
    );

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    await settle();
    expect(glasses.updates[2], contains('[ Send ]'));

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    await settle();
    expect(sentId, 'draft-1');
    expect(sentPrompt, isNotEmpty);
    expect(hud.working, isTrue);
    expect(
      pageContainer(glasses.lastPage, 'preview').content,
      contains('Working'),
    );

    await hud.dispose();
    await glasses.dispose();
  });

  test('chat terminal opens, hold-to-talk overlays composer, and send/cancel work', () async {
    final glasses = FakeGlasses();
    final hud = HudController(glasses);
    String? followUp;
    var stopCalls = 0;
    hud.onSendFollowUp = (taskId, prompt) async {
      followUp = prompt;
    };
    hud.onStopWorkingTask = () => stopCalls++;

    final task = SavedTask(
      id: 'a',
      title: 'Task A',
      prompts: const <String>['Find researchers'],
      responses: const <String>['Found 1 result.'],
      rows: <AutumnRow>[row('Avery Chen', 'Graph theory')],
      createdAt: DateTime(2026, 12, 17),
    );
    await hud.openTasks(<SavedTask>[task], activeTaskId: 'a');
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.results);
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.results);
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    expect(hud.screen, HudScreen.entry);

    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    const footerPrefix = '\n\n\n\n\n\n\n\n';
    expect(hud.screen, HudScreen.chat);
    expect(glasses.lastPage, hasLength(3));
    final chat = pageContainer(glasses.lastPage, 'chat');
    expect(chat.name, 'chat');
    expect(chat.id, 3);
    expect(chat.capture, isTrue);
    expect(chat.borderWidth, 0);
    expect(chat.borderRadius, 0);
    expect(chat.textColor, 4);
    expect(chat.zOrder, 0);
    expect(chat.height, 224);
    expect(chat.content, '/ Find researchers\n> Found 1 result.');
    expect(chat.content, isNot(contains('/ Waiting input...')));
    final chatFooter = pageContainer(glasses.lastPage, 'chat-footer');
    expect(chatFooter.id, 9);
    expect(chatFooter.x, 0);
    expect(chatFooter.y, 0);
    expect(chatFooter.width, HudLayout.canvasWidth);
    expect(chatFooter.height, HudLayout.canvasHeight);
    expect(chatFooter.capture, isFalse);
    expect(chatFooter.borderWidth, 1);
    expect(chatFooter.borderRadius, 12);
    expect(chatFooter.padding, 8);
    expect(chatFooter.textColor, 2);
    expect(chatFooter.zOrder, 1);
    expect(
      chatFooter.content,
      '$footerPrefix$chatDivider\n'
      '/ Waiting input...',
    );
    final chatHint = pageContainer(glasses.lastPage, 'chat-hint');
    expect(chatHint.id, 13);
    expect(chatHint.x, HudLayout.canvasWidth - 8 - 178);
    expect(chatHint.y, 251);
    expect(chatHint.width, 178);
    expect(chatHint.height, 27);
    expect(chatHint.capture, isFalse);
    expect(chatHint.borderWidth, 0);
    expect(chatHint.padding, 0);
    expect(chatHint.textColor, 1);
    expect(chatHint.zOrder, 2);
    expect(chatHint.content, '[Tap & hold to input]');
    expect(glasses.lastHudPage, isNull);

    // Hold to talk opens the bottom composer over the dimmed chat.
    glasses.emit(GlassesEventKind.system, 9);
    await settle();
    await settle();
    expect(hud.chatComposerOpen, isTrue);
    expect(glasses.lastPage, hasLength(3));
    final dimChat = pageContainer(glasses.lastPage, 'chat');
    final compose = pageContainer(glasses.lastPage, 'compose');
    final composeFooter = pageContainer(glasses.lastPage, 'compose-footer');
    expect(
      glasses.lastPage.any((container) => container.name == 'chat-footer'),
      isFalse,
    );
    expect(dimChat.capture, isFalse);
    expect(dimChat.borderWidth, 0);
    expect(dimChat.textColor, 2);
    expect(dimChat.zOrder, 0);
    expect(compose.capture, isTrue);
    expect(compose.borderWidth, 1);
    expect(compose.padding, 3);
    expect(compose.textColor, 4);
    expect(compose.zOrder, 1);
    expect(compose.y, 195);
    expect(compose.height, 89);
    final pad = '\u00A0' * composeLeftPadSpaces;
    expect(compose.content, '${pad}Listening...');
    expect(compose.content, isNot(contains('Release to finish')));
    expect(glasses.lastHudPage, isNull);
    expect(composeFooter.id, 10);
    expect(composeFooter.x, 18);
    expect(composeFooter.y, 220);
    expect(composeFooter.width, 540);
    expect(composeFooter.height, 54);
    expect(composeFooter.capture, isFalse);
    expect(composeFooter.borderWidth, 0);
    expect(composeFooter.padding, 0);
    expect(composeFooter.textColor, 1);
    expect(composeFooter.zOrder, 2);
    expect(
      composeFooter.content,
      '${composeListeningDividerForStep(0)}\n[Release to finish recording]',
    );

    // The listening divider animates via text updates while held open.
    final initialListeningDivider = composeFooter.content;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await settle();
    expect(glasses.imageUpdates, isEmpty);
    expect(
      glasses.updates[10] ?? _lastComposerFooterContent(glasses),
      isNot(initialListeningDivider),
    );

    // Release swaps the Listening line for Send/Cancel controls; box stays
    // anchored at the bottom.
    glasses.emit(GlassesEventKind.system, 10);
    await settle();
    final reviewCompose = pageContainer(glasses.lastPage, 'compose');
    expect(reviewCompose.y, 141);
    expect(reviewCompose.height, 143);
    expect(
      reviewCompose.content,
      startsWith('${pad}also drop active professors'),
    );
    expect(reviewCompose.content.split('\n'), hasLength(2));
    expect(reviewCompose.content, isNot(contains('·')));
    expect(reviewCompose.content, isNot(contains('Send')));
    final reviewFooter = pageContainer(glasses.lastPage, 'compose-footer');
    expect(reviewFooter.y, 199);
    expect(reviewFooter.height, 81);
    expect(reviewFooter.x, 18);
    expect(reviewFooter.width, 540);
    expect(reviewFooter.padding, 0);
    expect(reviewFooter.textColor, 4);
    expect(reviewFooter.content, '${'─' * 27}\n> Send\n  Cancel');

    // Scroll down selects Cancel; scroll up goes back to Send.
    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    expect(
      glasses.updates[10] ?? _lastComposerFooterContent(glasses),
      contains('> Cancel'),
    );
    expect(
      glasses.updates[10] ?? _lastComposerFooterContent(glasses),
      contains('  Send'),
    );
    glasses.emit(GlassesEventKind.text, 1);
    await settle();
    expect(
      glasses.updates[10] ?? _lastComposerFooterContent(glasses),
      contains('> Send'),
    );

    // Send collapses the overlay and shows the working state.
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    await settle();
    expect(followUp, isNotEmpty);
    expect(hud.chatComposerOpen, isFalse);
    expect(hud.working, isTrue);
    expect(glasses.lastPage, hasLength(3));
    final workingChat = pageContainer(glasses.lastPage, 'chat');
    expect(workingChat.capture, isTrue);
    expect(workingChat.content, isNot(contains('Working')));
    expect(workingChat.content, contains('/ Find researchers'));
    expect(workingChat.content, contains('> Found 1 result.'));
    final workingFooter = pageContainer(glasses.lastPage, 'chat-footer');
    expect(
      workingFooter.content,
      '$footerPrefix${chatDividerForStep(0)}\n'
      'Working...${' ' * 34}'
      '${formatHudTimer(hud.chatTimerSeconds)}',
    );
    final workingHint = pageContainer(glasses.lastPage, 'chat-hint');
    expect(workingHint.x, HudLayout.canvasWidth - 8 - 255);
    expect(workingHint.width, 255);
    expect(workingHint.textColor, 1);
    expect(workingHint.content, '[Tap & hold to stop response]');
    expect(glasses.lastHudPage, isNull);

    // The divider animates via fast text updates, not image updates.
    final initialWorkingFooter = workingFooter.content;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await settle();
    expect(glasses.imageUpdates, isEmpty);
    expect(glasses.updates[9], isNotNull);
    expect(glasses.updates[9], isNot(initialWorkingFooter));
    expect(glasses.updates[9], contains('═'));

    // Holding while working requests stop.
    glasses.emit(GlassesEventKind.system, 9);
    await settle();
    expect(stopCalls, 1);

    // Cancel path returns to idle chat and requires another hold.
    await hud.updateTasks(<SavedTask>[task], workingTaskId: null, working: false);
    glasses.emit(GlassesEventKind.system, 9);
    await settle();
    await settle();
    expect(hud.chatComposerOpen, isTrue);
    glasses.emit(GlassesEventKind.system, 10);
    await settle();
    glasses.emit(GlassesEventKind.text, 2);
    await settle();
    glasses.emit(GlassesEventKind.system, 0);
    await settle();
    await settle();
    expect(hud.chatComposerOpen, isFalse);
    expect(glasses.lastPage, hasLength(3));
    final idleChat = pageContainer(glasses.lastPage, 'chat');
    expect(idleChat.capture, isTrue);
    expect(idleChat.content, isNot(contains('/ Waiting input...')));
    final idleFooter = pageContainer(glasses.lastPage, 'chat-footer');
    expect(idleFooter.content, startsWith('$footerPrefix$chatDivider\n'));
    expect(idleFooter.content, contains('/ Waiting input...'));
    expect(idleFooter.content, isNot(contains('Tap & hold')));
    final idleHint = pageContainer(glasses.lastPage, 'chat-hint');
    expect(idleHint.content, '[Tap & hold to input]');
    expect(idleHint.textColor, 1);

    await hud.dispose();
    await glasses.dispose();
  });
}

String _lastComposerFooterContent(FakeGlasses glasses) => glasses.lastPage
    .firstWhere((container) => container.name == 'compose-footer')
    .content;
