class HudLayout {
  HudLayout._();

  static const int canvasWidth = 576;
  static const int canvasHeight = 288;

  static const int defaultContainerId = 1;
  static const String defaultContainerName = 'main';

  static Map<String, dynamic> startupPagePayload({
    required int containerId,
    required String containerName,
    required String content,
  }) {
    return <String, dynamic>{
      'containerTotalNum': 1,
      'textObject': <Map<String, dynamic>>[
        <String, dynamic>{
          'xPosition': 0,
          'yPosition': 0,
          'width': canvasWidth,
          'height': canvasHeight,
          'borderWidth': 0,
          'borderColor': 5,
          'paddingLength': 8,
          'containerID': containerId,
          'containerName': containerName,
          'isEventCapture': 1,
          'content': content,
        },
      ],
    };
  }

  static Map<String, dynamic> textUpgradePayload({
    required int containerId,
    required String containerName,
    required String content,
  }) {
    return <String, dynamic>{
      'containerID': containerId,
      'containerName': containerName,
      'content': content,
    };
  }
}
