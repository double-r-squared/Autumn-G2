import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/models/hud_layout.dart';

void main() {
  test('startup payload fills the 576x288 canvas and captures events', () {
    final payload = HudLayout.startupPagePayload(
      containerId: HudLayout.defaultContainerId,
      containerName: HudLayout.defaultContainerName,
      content: 'hello',
    );

    expect(payload['containerTotalNum'], 1);

    final textObjects = payload['textObject'] as List<Map<String, dynamic>>;
    expect(textObjects, hasLength(1));

    final container = textObjects.single;
    expect(container['width'], HudLayout.canvasWidth);
    expect(container['height'], HudLayout.canvasHeight);
    expect(container['isEventCapture'], 1);
    expect(container['containerName'], HudLayout.defaultContainerName);
    expect(container.containsKey('textColor'), isFalse);
  });

  test('text upgrade payload targets an existing container', () {
    final payload = HudLayout.textUpgradePayload(
      containerId: HudLayout.defaultContainerId,
      containerName: HudLayout.defaultContainerName,
      content: 'counter: 1',
    );

    expect(payload['containerID'], HudLayout.defaultContainerId);
    expect(payload['containerName'], HudLayout.defaultContainerName);
    expect(payload['content'], 'counter: 1');
  });
}
