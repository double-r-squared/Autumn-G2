import 'dart:convert';
import 'dart:typed_data';

const int hudPageContentLimit = 999;
const int hudUpgradeContentLimit = 1999;

String clampHudText(
  String value, {
  int maxChars = hudUpgradeContentLimit,
  bool keepTail = false,
}) {
  if (utf8.encode(value).length <= maxChars) return value;
  final runes = value.runes.toList();
  if (maxChars <= 3) {
    final budget = maxChars;
    final out = <String>[];
    var used = 0;
    if (keepTail) {
      for (var i = runes.length - 1; i >= 0; i--) {
        final ch = String.fromCharCode(runes[i]);
        final len = utf8.encode(ch).length;
        if (used + len > budget) break;
        out.add(ch);
        used += len;
      }
      return out.reversed.join();
    }
    for (final rune in runes) {
      final ch = String.fromCharCode(rune);
      final len = utf8.encode(ch).length;
      if (used + len > budget) break;
      out.add(ch);
      used += len;
    }
    return out.join();
  }
  final budget = maxChars - 3;
  final out = <String>[];
  var used = 0;
  if (keepTail) {
    for (var i = runes.length - 1; i >= 0; i--) {
      final ch = String.fromCharCode(runes[i]);
      final len = utf8.encode(ch).length;
      if (used + len > budget) break;
      out.add(ch);
      used += len;
    }
    return '...${out.reversed.join()}';
  }
  for (final rune in runes) {
    final ch = String.fromCharCode(rune);
    final len = utf8.encode(ch).length;
    if (used + len > budget) break;
    out.add(ch);
    used += len;
  }
  return '${out.join()}...';
}

class HudLayout {
  HudLayout._();

  static const int canvasWidth = 576;
  static const int canvasHeight = 288;

  static Map<String, dynamic> _menuPayload(List<HudMenuItem> items) =>
      <String, dynamic>{
        'menuItems': <Map<String, dynamic>>[
          for (final item in items) item.toJson(),
        ],
      };

  static Map<String, dynamic> pagePayload(
    List<HudTextContainer> containers, {
    List<HudMenuItem> menuItems = const <HudMenuItem>[],
  }) {
    final hasZOrder = containers.any((c) => c.zOrder != null);
    final textObjects = <Map<String, dynamic>>[];
    for (var i = 0; i < containers.length; i++) {
      final container = containers[i];
      final json = container.toJson();
      json['content'] = clampHudText(
        container.content,
        maxChars: hudPageContentLimit,
      );
      if (hasZOrder) {
        json['zOrderIndex'] = container.zOrder ?? i;
      }
      textObjects.add(json);
    }
    return <String, dynamic>{
      'containerTotalNum': containers.length,
      'textObject': textObjects,
      if (menuItems.isNotEmpty) 'menuObject': _menuPayload(menuItems),
    };
  }

  static Map<String, dynamic> pagePayloadWithImages(
    List<HudTextContainer> textContainers,
    List<HudImageContainer> imageContainers, {
    List<HudMenuItem> menuItems = const <HudMenuItem>[],
  }) {
    final hasZOrder = textContainers.any((c) => c.zOrder != null) ||
        imageContainers.any((c) => c.zOrder != null);
    final textObjects = <Map<String, dynamic>>[];
    for (var i = 0; i < textContainers.length; i++) {
      final json = textContainers[i].toJson();
      json['content'] = clampHudText(
        textContainers[i].content,
        maxChars: hudPageContentLimit,
      );
      if (hasZOrder) {
        json['zOrderIndex'] = textContainers[i].zOrder ?? i;
      }
      textObjects.add(json);
    }
    final imageObjects = <Map<String, dynamic>>[];
    for (var i = 0; i < imageContainers.length; i++) {
      final json = imageContainers[i].toJson();
      if (hasZOrder) {
        json['zOrderIndex'] =
            imageContainers[i].zOrder ?? textContainers.length + i;
      }
      imageObjects.add(json);
    }
    return <String, dynamic>{
      'containerTotalNum': textContainers.length + imageContainers.length,
      'textObject': textObjects,
      if (imageContainers.isNotEmpty) 'imageObject': imageObjects,
      if (menuItems.isNotEmpty) 'menuObject': _menuPayload(menuItems),
    };
  }
}

class HudMenuItem {
  final int id;
  final String name;

  const HudMenuItem({required this.id, required this.name});

  Map<String, dynamic> toJson() => <String, dynamic>{
        'itemID': id,
        'itemName': name,
      };
}

class HudPage {
  final List<HudTextContainer> textContainers;
  final List<HudImageContainer> imageContainers;
  final List<HudImageData> imageData;
  final List<HudMenuItem> menuItems;

  const HudPage({
    this.textContainers = const <HudTextContainer>[],
    this.imageContainers = const <HudImageContainer>[],
    this.imageData = const <HudImageData>[],
    this.menuItems = const <HudMenuItem>[],
  });

  bool get hasImages => imageContainers.isNotEmpty && imageData.isNotEmpty;
}

class HudImageContainer {
  final int id;
  final String name;
  final int x;
  final int y;
  final int width;
  final int height;
  final int? zOrder;

  const HudImageContainer({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.zOrder,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'xPosition': x,
      'yPosition': y,
      'width': width,
      'height': height,
      'containerID': id,
      'containerName': name,
      if (zOrder != null) 'zOrderIndex': zOrder,
    };
  }
}

class HudImageData {
  final int containerId;
  final String containerName;
  final Uint8List imageData;

  const HudImageData({
    required this.containerId,
    required this.containerName,
    required this.imageData,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'containerID': containerId,
      'containerName': containerName,
      'imageData': imageData.toList(),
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

  static const int defaultNavWidth = 160;
  static const int minNavWidth = 60;
  static const int maxNavWidth = 240;
  static const int navWidthStep = 4;
  static const int defaultPreviewChars = 330;
  static const int minPreviewChars = 60;
  static const int maxPreviewChars = 400;
  static const int previewCharsStep = 10;
  static const int gap = 4;
  static const int counterWidth = 64;
  static const int counterHeight = 40;

  int get previewWidth => HudLayout.canvasWidth - navWidth - gap;

  int get navMaxChars {
    final fit = (navWidth - 40) ~/ 10;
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
  final int? zOrder;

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
    this.zOrder,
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
      if (zOrder != null) 'zOrderIndex': zOrder,
    };
  }
}
