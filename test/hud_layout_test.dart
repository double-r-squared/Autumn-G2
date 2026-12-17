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

  test('default split layout uses the narrower menu and wider preview', () {
    const layout = HudLayoutConfig();
    expect(layout.navWidth, 128);
    expect(layout.previewWidth, HudLayout.canvasWidth - 128 - HudLayoutConfig.gap);
    expect(layout.previewMaxChars, 330);
  });
}
