class HudLayout {
  HudLayout._();

  static const int canvasWidth = 576;
  static const int canvasHeight = 288;

  static Map<String, dynamic> pagePayload(List<HudTextContainer> containers) {
    return <String, dynamic>{
      'containerTotalNum': containers.length,
      'textObject': containers.map((c) => c.toJson()).toList(),
    };
  }
}

class HudLayoutConfig {
  final int navWidth;
  final int previewMaxChars;

  const HudLayoutConfig({
    this.navWidth = defaultNavWidth,
    this.previewMaxChars = defaultPreviewChars,
  });

  static const int defaultNavWidth = 224;
  static const int minNavWidth = 60;
  static const int maxNavWidth = 240;
  static const int navWidthStep = 4;
  static const int defaultPreviewChars = 250;
  static const int minPreviewChars = 60;
  static const int maxPreviewChars = 400;
  static const int previewCharsStep = 10;
  static const int gap = 4;

  int get previewWidth => HudLayout.canvasWidth - navWidth - gap;

  int get navMaxChars {
    final fit = (navWidth - 28) ~/ 8;
    if (fit < 4) return 4;
    if (fit > 24) return 24;
    return fit;
  }
}

class HudTextContainer {
  final int id;
  final String name;
  final int x;
  final int y;
  final int width;
  final int height;
  final String content;
  final bool capture;
  final int borderWidth;
  final int borderColor;
  final int borderRadius;
  final int padding;
  final int? textColor;

  const HudTextContainer({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.content,
    this.capture = false,
    this.borderWidth = 0,
    this.borderColor = 5,
    this.borderRadius = 0,
    this.padding = 4,
    this.textColor,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'xPosition': x,
      'yPosition': y,
      'width': width,
      'height': height,
      'borderWidth': borderWidth,
      'borderColor': borderColor,
      'borderRadius': borderRadius,
      'paddingLength': padding,
      'containerID': id,
      'containerName': name,
      'isEventCapture': capture ? 1 : 0,
      'content': content,
      if (textColor != null) 'textColor': textColor,
    };
  }
}
