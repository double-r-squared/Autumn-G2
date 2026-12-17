import '../services/autumn/autumn_models.dart';

const int navWindow = 8;
const int navMaxChars = 24;

String oneLine(String value) {
  return value
      .replaceAll(RegExp(r'[\x00-\x1F\x7F]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String truncate(String value, int max) {
  final runes = value.runes.toList();
  if (runes.length <= max) return value;
  if (max <= 3) return String.fromCharCodes(runes.take(max));
  return '${String.fromCharCodes(runes.take(max - 3))}...';
}

String windowedNav(
  List<String> labels,
  int active, {
  int window = navWindow,
  int maxChars = navMaxChars,
}) {
  if (labels.isEmpty) return '(no results)';

  final count = labels.length;
  final index = active.clamp(0, count - 1);
  final size = window < count ? window : count;

  var start = (index - size ~/ 2).clamp(0, count - size);
  var end = start + size < count ? start + size : count;

  if (start == 0 && end < count) end += 1;
  if (end == count && start > 0) start -= 1;

  final lines = <String>[];
  if (start > 0) lines.add('  ^');
  for (var i = start; i < end; i++) {
    final prefix = i == index ? '> ' : '  ';
    lines.add('$prefix${truncate(oneLine(labels[i]), maxChars)}');
  }
  if (end < count) lines.add('  v');

  return lines.join('\n');
}

String resultsPreview(AutumnRow row, int index, int total) {
  final header = '[${index + 1}/$total] ${oneLine(row.title)}';
  final lines = row.columns
      .where((entry) => entry.value.value.isNotEmpty)
      .take(4)
      .map((entry) => '${oneLine(entry.key)}: ${oneLine(entry.value.value)}');
  return truncate('$header\n\n${lines.join('\n')}', 250);
}

String fieldPreview(String name, AutumnCell cell, String? source) {
  final sourceLine = source == null ? '' : '\n\nSource: ${oneLine(source)}';
  return truncate('${oneLine(name)}\n\n${oneLine(cell.value)}$sourceLine', 250);
}

String valueText(String name, AutumnCell cell, String? source) {
  final body = cell.value.replaceAll(
    RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'),
    '',
  );
  final sourceLine = source == null ? '' : '\n\nSource: $source';
  return truncate('${oneLine(name)}\n\n$body$sourceLine', 950);
}

String rowSubtitle(AutumnRow row) {
  final parts = row.columns
      .where((entry) => entry.value.value.isNotEmpty)
      .skip(1)
      .take(2)
      .map((entry) => '${entry.key}: ${oneLine(entry.value.value)}');
  return truncate(parts.join('  ·  '), 110);
}
