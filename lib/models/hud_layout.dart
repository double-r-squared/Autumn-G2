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
