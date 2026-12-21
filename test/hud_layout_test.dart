import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/models/hud_layout.dart';

void main() {
  test('page payload serializes text containers', () {
    final payload = HudLayout.pagePayload(const <HudTextContainer>[
      HudTextContainer(
        id: 1,
        name: 'nav',
        x: 0,
        y: 0,
        width: 224,
        height: 288,
        content: 'rows',
        borderWidth: 1,
        borderColor: 8,
        borderRadius: 12,
        padding: 6,
      ),
      HudTextContainer(
        id: 2,
        name: 'preview',
        x: 228,
        y: 0,
        width: 348,
        height: 288,
        content: 'body',
        capture: true,
      ),
    ]);

    expect(payload['containerTotalNum'], 2);

    final texts = (payload['textObject'] as List).cast<Map<String, dynamic>>();
    expect(texts, hasLength(2));
    expect(texts[0]['isEventCapture'], 0);
    expect(texts[0]['borderColor'], 8);
    expect(texts[1]['isEventCapture'], 1);
    expect(texts[1]['containerName'], 'preview');
    expect(texts[0].containsKey('textColor'), isFalse);
  });

  test('page payload clamps create/rebuild content to the SDK limit', () {
    final long = List<String>.filled(300, 'word').join(' ');
    final payload = HudLayout.pagePayload(<HudTextContainer>[
      HudTextContainer(
        id: 1,
        name: 'entry',
        x: 0,
        y: 72,
        width: 576,
        height: 216,
        content: long,
        capture: true,
      ),
    ]);
    final texts = (payload['textObject'] as List).cast<Map<String, dynamic>>();
    final content = texts.single['content'] as String;
    expect(content.runes.length, lessThanOrEqualTo(hudPageContentLimit));
    expect(content, endsWith('...'));
    expect(clampHudText(long), long);
    expect(clampHudText(long, maxChars: 20), endsWith('...'));
    expect(clampHudText(long, maxChars: 20, keepTail: true), startsWith('...'));
  });

  test('menu payload serializes contextual menu items', () {
    final payload = HudLayout.pagePayload(
      const <HudTextContainer>[
        HudTextContainer(
          id: 1,
          name: 'nav',
          x: 0,
          y: 0,
          width: 168,
          height: 288,
          content: 'rows',
        ),
      ],
      menuItems: const <HudMenuItem>[
        HudMenuItem(id: 1, name: 'New Task'),
        HudMenuItem(id: 2, name: 'Task A'),
      ],
    );

    final menu = payload['menuObject'] as Map<String, dynamic>;
    final items = (menu['menuItems'] as List).cast<Map<String, dynamic>>();
    expect(items, <Map<String, dynamic>>[
      <String, dynamic>{'itemID': 1, 'itemName': 'New Task'},
      <String, dynamic>{'itemID': 2, 'itemName': 'Task A'},
    ]);
  });

  test('default split layout uses the narrower menu and wider preview', () {
    const layout = HudLayoutConfig();
    expect(layout.navWidth, 160);
    expect(layout.previewWidth, HudLayout.canvasWidth - 160 - HudLayoutConfig.gap);
    expect(layout.previewMaxChars, 330);
  });

  test('image page payload carries shared z-order for layered containers', () {
    final payload = HudLayout.pagePayloadWithImages(
      const <HudTextContainer>[
        HudTextContainer(
          id: 3,
          name: 'chat',
          x: 0,
          y: 0,
          width: 576,
          height: 288,
          content: 'body',
          zOrder: 0,
        ),
        HudTextContainer(
          id: 9,
          name: 'chat-footer',
          x: 0,
          y: 216,
          width: 576,
          height: 72,
          content: 'footer',
          zOrder: 1,
        ),
      ],
      const <HudImageContainer>[
        HudImageContainer(
          id: 12,
          name: 'chat-spin',
          x: 7,
          y: 253,
          width: 20,
          height: 20,
          zOrder: 2,
        ),
      ],
    );

    expect(payload['containerTotalNum'], 3);
    final texts = (payload['textObject'] as List).cast<Map<String, dynamic>>();
    final images = (payload['imageObject'] as List).cast<Map<String, dynamic>>();
    expect(texts.map((item) => item['zOrderIndex']), <int>[0, 1]);
    expect(images.single['zOrderIndex'], 2);
    expect(images.single['containerName'], 'chat-spin');
  });
}
