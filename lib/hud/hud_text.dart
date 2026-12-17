import 'dart:convert';

import '../models/autumn_case.dart';
import '../models/hud_layout.dart';
import '../services/autumn/autumn_models.dart';
import '../services/autumn/profile_schema.dart';

const int navWindow = 8;
const int navMaxChars = 24;
const int entryPageMaxBytes = 960;
const int entryPageMaxLines = 10;
const int entryHeaderLines = 2;
const int entryBodyMaxLines = entryPageMaxLines - entryHeaderLines;
const int entryLineMaxColumns = 52;
const int entryTitleMaxChars = 24;
const int profileHeaderNameMaxChars = 28;
const int profileHeaderHeadlineMaxChars = 48;
const int profileBodyMaxLines = 7;
const int profileEntryImageSize = 64;

String oneLine(String value) {
  return value
      .replaceAll(RegExp(r'[\x00-\x1F\x7F]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String preserveLines(String value) {
  return value
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '')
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

String resultsPreview(
  AutumnRow row,
  int index,
  int total, {
  int maxChars = HudLayoutConfig.defaultPreviewChars,
}) {
  final title = oneLine(row.title);
  final header = '[${index + 1}/$total] $title';
  final profile = AutumnProfileSchema.tryParse(row);
  if (profile != null) {
    final lines = <String>[
      if (profile.headline != null) oneLine(profile.headline!),
      if (profile.location != null)
        'LOCATION: ${oneLine(profile.location!)}',
      if (profile.about != null) oneLine(profile.about!),
    ];
    final body = lines.isEmpty ? '' : '\n\n${lines.join('\n')}';
    return truncate('$header$body', maxChars);
  }
  final lines = row.columns
      .where((entry) => entry.value.value.isNotEmpty)
      .where((entry) => oneLine(entry.value.value) != title)
      .take(4)
      .map((entry) => '${oneLine(entry.key)}: ${oneLine(entry.value.value)}');
  final body = lines.isEmpty ? '' : '\n\n${lines.join('\n')}';
  return truncate('$header$body', maxChars);
}

String casePreview(
  AutumnCase item,
  int index,
  int total, {
  int maxChars = HudLayoutConfig.defaultPreviewChars,
}) {
  final header = '[${index + 1}/$total] ${oneLine(item.title)}';
  final kind = item.outputKind == null ? '' : oneLine(item.outputKind!);
  final status = item.rows.isEmpty
      ? 'No entries yet'
      : '${item.rows.length} ${item.rows.length == 1 ? 'entry' : 'entries'}'
          '${kind.isEmpty ? '' : ' · $kind'}';
  final prompt = item.prompts.isEmpty ? '' : oneLine(item.prompts.last);
  final lastPrompt =
      prompt.isEmpty || prompt == oneLine(item.title) ? '' : '\n\nLast prompt: $prompt';
  return truncate('$header\n\n$status$lastPrompt', maxChars);
}

String rowSubtitle(AutumnRow row) {
  final profile = AutumnProfileSchema.tryParse(row);
  if (profile != null) {
    final parts = <String>[
      if (profile.headline != null) profile.headline!,
      if (profile.location != null) profile.location!,
    ];
    if (parts.isNotEmpty) return truncate(parts.join('  ·  '), 110);
  }
  final parts = row.columns
      .where((entry) => entry.value.value.isNotEmpty)
      .skip(1)
      .take(2)
      .map((entry) => '${entry.key}: ${oneLine(entry.value.value)}');
  return truncate(parts.join('  ·  '), 110);
}

class HudEntryImage {
  final String name;
  final String url;

  const HudEntryImage({required this.name, required this.url});
}

class HudEntryBlock {
  final String label;
  final String value;
  final String? source;

  const HudEntryBlock({
    required this.label,
    required this.value,
    this.source,
  });
}

class HudEntrySection {
  final String? heading;
  final List<HudEntryBlock> blocks;

  const HudEntrySection({this.heading, required this.blocks});
}

class HudEntryDocument {
  final String title;
  final List<HudEntrySection> sections;
  final List<HudEntryImage> images;

  const HudEntryDocument({
    required this.title,
    required this.sections,
    this.images = const <HudEntryImage>[],
  });
}

class HudEntryPage {
  final String text;
  final String? header;
  final List<HudEntryImage> images;

  const HudEntryPage(
    this.text, {
    this.header,
    this.images = const <HudEntryImage>[],
  });

  bool get hasProfileHeader => header != null;
}

HudEntryDocument entryDocumentForRow(AutumnRow row) {
  final blocks = <HudEntryBlock>[];
  for (final entry in row.columns) {
    final cell = entry.value;
    final source = cell.sourceId == null ? null : row.sources[cell.sourceId];
    blocks.add(
      HudEntryBlock(label: entry.key, value: cell.value, source: source),
    );
  }
  return HudEntryDocument(
    title: row.title,
    sections: <HudEntrySection>[HudEntrySection(blocks: blocks)],
  );
}

List<HudEntryPage> entryPages(
  AutumnRow row, {
  required int index,
  required int total,
  String? kind,
  int maxBytes = entryPageMaxBytes,
}) {
  final profile = AutumnProfileSchema.tryParse(row, outputKind: kind);
  if (profile != null) {
    return profileEntryPages(
      profile,
      index: index,
      total: total,
      maxBytes: maxBytes,
    );
  }
  return paginateEntryDocument(
    entryDocumentForRow(row),
    index: index,
    total: total,
    maxBytes: maxBytes,
  );
}

List<HudEntryPage> profileEntryPages(
  AutumnProfile profile, {
  required int index,
  required int total,
  int maxBytes = entryPageMaxBytes,
}) {
  final name = truncate(oneLine(profile.name), profileHeaderNameMaxChars);
  final headline = profile.headline == null
      ? ''
      : truncate(oneLine(profile.headline!), profileHeaderHeadlineMaxChars);
  final headerReserve = utf8ByteLength('$name\n$headline · 999/999') + 4;
  final bodyBudget = maxBytes - headerReserve;
  final bodyByteLimit = bodyBudget < 64 ? 64 : bodyBudget;
  final segments = _profileSegments(profile);
  final bodyPages = segments.isEmpty
      ? const <List<String>>[
          <String>['(no profile details)'],
        ]
      : _paginateSegments(
          segments,
          maxLines: profileBodyMaxLines,
          maxBytes: bodyByteLimit,
        );

  final images = <HudEntryImage>[
    if (profile.imageUrl != null)
      HudEntryImage(name: 'Headshot', url: profile.imageUrl!),
  ];

  final pages = <HudEntryPage>[];
  for (var i = 0; i < bodyPages.length; i++) {
    final pageLabel = bodyPages.length > 1
        ? '${i + 1}/${bodyPages.length}'
        : null;
    final headerLines = <String>[name];
    if (pageLabel != null) {
      final suffix = ' · $pageLabel';
      final maxHeadline = profileHeaderHeadlineMaxChars - suffix.length;
      final shortHeadline = headline.isEmpty
          ? ''
          : maxHeadline > 0
              ? truncate(headline, maxHeadline)
              : '';
      headerLines.add('$shortHeadline$suffix'.trim());
    } else if (headline.isNotEmpty) {
      headerLines.add(headline);
    }
    pages.add(
      HudEntryPage(
        bodyPages[i].join('\n'),
        header: headerLines.join('\n'),
        images: images,
      ),
    );
  }
  return pages;
}

List<List<String>> _profileSegments(AutumnProfile profile) {
  final segments = <List<String>>[];
  if (profile.location != null) {
    segments.add(
      _wrapText('LOCATION: ${oneLine(profile.location!)}'),
    );
  }
  if (profile.about != null) {
    segments.add(_wrapText(profile.about!));
  }
  if (profile.experience.isNotEmpty) {
    segments.add(<String>[
      'EXPERIENCE',
      for (final item in profile.experience) ..._bulletLines(item),
    ]);
  }
  if (profile.education.isNotEmpty) {
    segments.add(<String>[
      'EDUCATION',
      for (final item in profile.education) ..._bulletLines(item),
    ]);
  }
  if (profile.highlights.isNotEmpty) {
    segments.add(<String>[
      'NOTES',
      for (final item in profile.highlights) ..._bulletLines(item),
    ]);
  }
  for (final extra in profile.extras) {
    segments.add(
      _wrapText('${extra.label.toUpperCase()}: ${preserveLines(extra.value)}'),
    );
  }
  return segments;
}

List<String> _bulletLines(String item) {
  final wrapped = _wrapText(
    preserveLines(item),
    maxColumns: entryLineMaxColumns - 2,
  );
  if (wrapped.isEmpty) return const <String>[];
  return <String>[
    '- ${wrapped.first}',
    for (final line in wrapped.skip(1)) '  $line',
  ];
}

List<HudEntryPage> paginateEntryDocument(
  HudEntryDocument document, {
  required int index,
  required int total,
  int maxBytes = entryPageMaxBytes,
}) {
  final baseHeader =
      '[${index + 1}/$total] ${truncate(oneLine(document.title), entryTitleMaxChars)}';
  final headerReserve = utf8ByteLength('$baseHeader · 9999/9999') + 2;
  final bodyBudget = maxBytes - headerReserve;
  final bodyByteLimit = bodyBudget < 64 ? 64 : bodyBudget;
  final segments = _entrySegments(document);
  final bodyPages = segments.isEmpty
      ? const <List<String>>[
          <String>['(no fields)'],
        ]
      : _paginateSegments(
          segments,
          maxLines: entryBodyMaxLines,
          maxBytes: bodyByteLimit,
        );

  final pages = <HudEntryPage>[];
  for (var i = 0; i < bodyPages.length; i++) {
    final header = bodyPages.length > 1
        ? '$baseHeader · ${i + 1}/${bodyPages.length}'
        : baseHeader;
    pages.add(HudEntryPage('$header\n\n${bodyPages[i].join('\n')}'));
  }

  if (document.images.isNotEmpty) {
    final first = pages.first;
    pages[0] = HudEntryPage(first.text, images: document.images);
  }
  return pages;
}

List<List<String>> _entrySegments(HudEntryDocument document) {
  final segments = <List<String>>[];
  for (final section in document.sections) {
    final heading = section.heading == null ? '' : oneLine(section.heading!);
    if (heading.isNotEmpty) {
      segments.add(_wrapText(heading));
    }
    for (final block in section.blocks) {
      final lines = <String>[];
      final label = oneLine(block.label);
      if (label.isNotEmpty) lines.addAll(_wrapText(label));
      final value = preserveLines(block.value);
      lines.addAll(_wrapText(value.isEmpty ? '(empty)' : value));
      final source = block.source == null ? '' : oneLine(block.source!);
      if (source.isNotEmpty) lines.addAll(_wrapText('Source: $source'));
      if (lines.isNotEmpty) segments.add(lines);
    }
  }
  return segments;
}

List<List<String>> _paginateSegments(
  List<List<String>> segments, {
  required int maxLines,
  required int maxBytes,
}) {
  final pages = <List<String>>[];
  var current = <String>[];

  bool fits(List<String> lines) =>
      lines.length <= maxLines && utf8ByteLength(lines.join('\n')) <= maxBytes;

  void flush() {
    if (current.isEmpty) return;
    pages.add(current);
    current = <String>[];
  }

  for (final segment in segments) {
    final withGap = <String>[
      ...current,
      if (current.isNotEmpty) '',
      ...segment,
    ];
    if (fits(withGap)) {
      current = withGap;
      continue;
    }
    if (fits(segment)) {
      flush();
      current = <String>[...segment];
      continue;
    }
    flush();
    for (final line in segment) {
      final next = <String>[...current, line];
      if (current.isNotEmpty && !fits(next)) {
        flush();
      }
      current.add(line);
    }
  }
  flush();
  return pages;
}

List<String> _wrapText(String text, {int maxColumns = entryLineMaxColumns}) {
  final result = <String>[];
  for (final rawLine in text.split('\n')) {
    final line = rawLine.trimRight();
    if (line.isEmpty) {
      result.add('');
      continue;
    }
    result.addAll(_wrapLine(line, maxColumns: maxColumns));
  }
  return result;
}

List<String> _wrapLine(String line, {int maxColumns = entryLineMaxColumns}) {
  final lines = <String>[];
  var current = StringBuffer();
  var columns = 0;

  void flush() {
    final value = current.toString().trimRight();
    if (value.isNotEmpty) lines.add(value);
    current = StringBuffer();
    columns = 0;
  }

  for (final word in line.split(RegExp(r'\s+'))) {
    if (word.isEmpty) continue;
    final wordColumns = _textColumns(word);
    if (columns > 0 && columns + 1 + wordColumns <= maxColumns) {
      current.write(' ');
      current.write(word);
      columns += 1 + wordColumns;
      continue;
    }
    if (columns > 0) flush();
    if (wordColumns <= maxColumns) {
      current.write(word);
      columns = wordColumns;
      continue;
    }
    for (final rune in word.runes) {
      final width = _runeColumns(rune);
      if (columns > 0 && columns + width > maxColumns) flush();
      current.write(String.fromCharCode(rune));
      columns += width;
    }
  }
  flush();
  return lines.isEmpty ? const <String>[''] : lines;
}

int _textColumns(String value) =>
    value.runes.fold<int>(0, (total, rune) => total + _runeColumns(rune));

int _runeColumns(int rune) {
  final wide = (rune >= 0x1100 && rune <= 0x115F) ||
      (rune >= 0x2E80 && rune <= 0xA4CF) ||
      (rune >= 0xAC00 && rune <= 0xD7A3) ||
      (rune >= 0xF900 && rune <= 0xFAFF) ||
      (rune >= 0xFE30 && rune <= 0xFE6F) ||
      (rune >= 0xFF00 && rune <= 0xFF60) ||
      (rune >= 0xFFE0 && rune <= 0xFFE6) ||
      (rune >= 0x1F300 && rune <= 0x1FAFF) ||
      (rune >= 0x20000 && rune <= 0x3FFFD);
  return wide ? 2 : 1;
}

int utf8ByteLength(String value) => utf8.encode(value).length;
