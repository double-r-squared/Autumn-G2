import 'dart:convert';

import '../models/saved_task.dart';
import '../models/hud_layout.dart';
import '../services/autumn/autumn_models.dart';
import '../services/autumn/autumn_schema.dart';
import '../services/autumn/company_schema.dart';
import '../services/autumn/entry_scaffold.dart';
import '../services/autumn/profile_schema.dart';

const int navWindow = 8;
const int taskNavWindow = 6;
const int navMaxChars = 24;
const int _navArrowWidthPx = 11;
const int _navTextPaddingPx = 6;
const int entryVisibleLines = 10;
const int entryLineMaxColumns = 62;
const int entryTitleMaxChars = 50;
const int profileHeaderNameMaxChars = 28;
const int profileHeaderHeadlineMaxChars = 48;
const int profileBodyMaxLines = 7;
const int previewBodyMaxLines = 7;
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
  int navWidth = 0,
  bool showSelection = true,
}) {
  if (labels.isEmpty) return '(no results)';

  final count = labels.length;
  final index = showSelection ? active.clamp(0, count - 1) : 0;
  final size = window < count ? window : count;

  var start = (index - size ~/ 2).clamp(0, count - size);
  var end = start + size < count ? start + size : count;

  if (start == 0 && end < count) end += 1;
  if (end == count && start > 0) start -= 1;

  final lines = <String>[];
  if (start > 0) lines.add(_centeredNavGlyph('↑', maxChars, navWidth));
  for (var i = start; i < end; i++) {
    final prefix = showSelection && i == index ? '> ' : '   ';
    lines.add('$prefix${truncate(oneLine(labels[i]), maxChars)}');
  }
  if (end < count) lines.add(_centeredNavGlyph('↓', maxChars, navWidth));

  return lines.join('\n');
}

String _centeredNavGlyph(String glyph, int maxChars, int navWidth) {
  if (navWidth > 0) {
    final targetLeft = (navWidth - _navArrowWidthPx) ~/ 2;
    final spaces = ((targetLeft - _navTextPaddingPx) / _g2SpacePx)
        .round()
        .clamp(0, 999)
        .toInt();
    return '${' ' * spaces}$glyph';
  }
  final columnChars = 2 + maxChars;
  final pad = ((columnChars - glyph.runes.length) ~/ 2)
      .clamp(0, 999)
      .toInt();
  return '${' ' * (pad * 2)}$glyph';
}

class HudPreview {
  final String header;
  final String body;
  final HudEntryImage? image;
  final bool isCompany;

  const HudPreview({
    this.header = '',
    required this.body,
    this.image,
    this.isCompany = false,
  });

  String get combined {
    final trimmedHeader = header.trim();
    final trimmedBody = body.trim();
    if (trimmedHeader.isEmpty) return body;
    if (trimmedBody.isEmpty) return trimmedHeader;
    return '$trimmedHeader\n\n$trimmedBody';
  }
}

HudPreview buildResultsPreview(
  AutumnRow row,
  int index,
  int total, {
  int maxChars = HudLayoutConfig.defaultPreviewChars,
  int titleMaxChars = 36,
  String? kind,
  AutumnSchema? schema,
}) {
  final title = oneLine(row.title);
  final profile = AutumnProfileSchema.tryParse(row, outputKind: kind);
  if (profile != null) {
    final imageUrl = profile.imageUrl?.trim();
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final header = <String>[
        truncate(oneLine(profile.name), titleMaxChars),
        if (profile.headline != null)
          truncate(oneLine(profile.headline!), titleMaxChars),
      ].join('\n');
      final bodyLines = <String>[
        if (profile.location != null)
          'LOCATION: ${oneLine(profile.location!)}',
        if (profile.about != null) oneLine(profile.about!),
      ];
      return HudPreview(
        header: header,
        body: truncate(bodyLines.join('\n\n'), maxChars),
        image: HudEntryImage(name: 'Headshot', url: imageUrl),
      );
    }
    final lines = <String>[
      if (profile.headline != null) oneLine(profile.headline!),
      if (profile.location != null)
        'LOCATION: ${oneLine(profile.location!)}',
      if (profile.about != null) oneLine(profile.about!),
    ];
    return HudPreview(
      body: truncate(
        '${truncate(title, titleMaxChars)}'
        '${lines.isEmpty ? '' : '\n\n${lines.join('\n')}'}',
        maxChars,
      ),
    );
  }

  final scaffold = AutumnEntryScaffold.fromRow(
    row,
    outputKind: kind,
    schema: schema,
  );
  final displayTitle = oneLine(scaffold.title);
  final company = AutumnCompanySchema.parse(
    row,
    outputKind: kind,
    schema: schema,
  );
  final logoUrl = scaffold.imageUrl ?? company.logoUrl?.trim();
  if (logoUrl != null && logoUrl.isNotEmpty) {
    final header = <String>[
      truncate(displayTitle, titleMaxChars),
      if (company.location != null)
        truncate(oneLine(company.location!), titleMaxChars),
    ].join('\n');
    final body = scaffold.fields
        .where((field) => oneLine(field.value) != displayTitle)
        .where(
          (field) =>
              company.location == null ||
              oneLine(field.value) != oneLine(company.location!),
        )
        .take(4)
        .map(
          (field) => truncate(
            '${oneLine(field.label)}: ${oneLine(field.value)}',
            48,
          ),
        )
        .join('\n');
    return HudPreview(
      header: header,
      body: truncate(body, maxChars),
      image: HudEntryImage(name: 'Logo', url: logoUrl),
      isCompany: true,
    );
  }

  final lines = scaffold.fields
      .where((field) => oneLine(field.value) != displayTitle)
      .take(4)
      .map(
        (field) => truncate(
          '${oneLine(field.label)}: ${oneLine(field.value)}',
          48,
        ),
      );
  final body = lines.isEmpty
      ? truncate(displayTitle, titleMaxChars)
      : '${truncate(displayTitle, titleMaxChars)}\n\n${lines.join('\n')}';
  return HudPreview(body: truncate(body, maxChars));
}

String resultsPreview(
  AutumnRow row,
  int index,
  int total, {
  int maxChars = HudLayoutConfig.defaultPreviewChars,
  int titleMaxChars = 36,
  String? kind,
  AutumnSchema? schema,
}) {
  return truncate(
    buildResultsPreview(
      row,
      index,
      total,
      maxChars: maxChars,
      titleMaxChars: titleMaxChars,
      kind: kind,
      schema: schema,
    ).combined,
    maxChars,
  );
}

String taskPreview(
  SavedTask item,
  int index,
  int total, {
  int maxChars = HudLayoutConfig.defaultPreviewChars,
  int? columns,
  bool working = false,
  String workingLabel = 'Working...',
}) {
  final count = item.resultCount;
  final title = truncate(oneLine(item.title), columns ?? 44);
  final countLine = working
      ? workingLabel
      : '$count ${count == 1 ? 'result' : 'results'}';
  final nameMax = columns == null
      ? 38
      : (columns - 2 < 8 ? 8 : columns - 2);
  final names = item.rows
      .map(
        (row) => truncate(
          oneLine(
            AutumnEntryScaffold.fromRow(row, schema: item.schema).title,
          ),
          nameMax,
        ),
      )
      .where((name) => name.isNotEmpty)
      .toList();
  final shown = names.take(4).map((name) => '· $name').toList();
  if (names.length > 4) shown.add('...');
  final nameList = shown.isEmpty ? '' : '\n\n${shown.join('\n')}';
  return truncate('$title\n$countLine$nameList', maxChars);
}

String workingDots(int tick) => '.' * ((tick % 3) + 1);

String hudPlainText(String input) {
  var text = preserveLines(input);
  text = text.replaceAllMapped(
    RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
    (match) => match.group(1) ?? '',
  );
  text = text.replaceAll(RegExp(r'\*\*|__|~~|`'), '');
  text = text.replaceAll(
    RegExp(r'^\s{0,3}#{1,6}\s*', multiLine: true),
    '',
  );
  return text.trim();
}

List<String> _prefixWrappedLines(
  String raw,
  String prefix, {
  int columns = entryLineMaxColumns,
  int maxLines = 999,
}) {
  final text = hudPlainText(raw);
  if (text.isEmpty) return <String>[];
  final wrapped = _wrapText(text, maxColumns: columns - 2);
  final out = <String>[];
  for (var i = 0; i < wrapped.length; i++) {
    out.add('${i == 0 ? prefix : '   '}${wrapped[i]}');
  }
  if (out.length > maxLines) {
    final clipped = out.take(maxLines).toList();
    final last = clipped.last;
    if (last.length > columns) {
      clipped[clipped.length - 1] = '${last.substring(0, columns - 3)}...';
    } else if (!last.endsWith('...')) {
      clipped[clipped.length - 1] = '$last...';
    }
    return clipped;
  }
  return out;
}

const int chatPageContentLines = 8;

// Pixel metrics from @evenrealities/pretext for the G2 firmware fonts.
// U+2500 box drawings light horizontal is in the G2 cn fallback font
// (20px advance) and tiles into a continuous solid rule.
const int _g2SpacePx = 5;
const String _g2RuleChar = '─';
const String _g2DoubleRuleChar = '═';
const String _g2HeavyRuleChar = '━';
const int chatDividerColumns = 28;
const int _workingCoreCells = 20;
const String _workingCore = '────════━━━━════────';
const int hudWorkingDividerSteps = 24;
const int _composeCenterColumns = 27;
const int composeListeningDividerSteps = 6;
const int composeLeftPadSpaces = 2;
final String chatDivider = _g2RuleChar * chatDividerColumns;
final String _composeDivider = _g2RuleChar * _composeCenterColumns;

/// Builds the one-way working divider: a stretched connected gradient wave
/// over the thinnest connected base rule (`─` cells).
String chatDividerForStep(int step) {
  final index = step % hudWorkingDividerSteps;
  final cells = List<String>.filled(chatDividerColumns, _g2RuleChar);
  if (index >= 20) return cells.join();
  final startIndex = -15 + 2 * index;
  for (var i = 0; i < _workingCoreCells; i++) {
    final cell = startIndex + i;
    if (cell < 0 || cell >= chatDividerColumns) continue;
    cells[cell] = _workingCore[i];
  }
  return cells.join();
}

/// Builds the centered listening divider: a connected thinnest base rule with
/// a thick center wave that grows outward and shrinks back in one cycle.
String composeListeningDividerForStep(int step) {
  const levels = <int>[3, 5, 7, 9];
  final sequence = <int>[
    ...levels,
    ...levels.sublist(1, levels.length - 1).reversed,
  ];
  final heavy = sequence[step % sequence.length];
  final cells = List<String>.filled(_composeCenterColumns, _g2RuleChar);
  const center = 13;
  const doubleWidth = 4;
  final heavyStart = center - (heavy - 1) ~/ 2;
  for (var i = 0; i < doubleWidth; i++) {
    cells[heavyStart - doubleWidth + i] = _g2DoubleRuleChar;
    cells[heavyStart + heavy + i] = _g2DoubleRuleChar;
  }
  for (var i = 0; i < heavy; i++) {
    cells[heavyStart + i] = _g2HeavyRuleChar;
  }
  return cells.join();
}

const Map<String, int> _g2TextWidthsPx = <String, int>{
  '+ New Task': 98,
  '/ Waiting input...': 139,
  '/ Working': 82,
  'Working...': 84,
  '[Tap & hold to input]': 178,
  '[Tap & hold to stop response]': 255,
  '[Release to finish recording]': 242,
};

int g2TextWidthPx(String text) {
  final exact = _g2TextWidthsPx[text];
  if (exact != null) return exact;
  if (text == _g2RuleChar) return 20;
  if (text.startsWith('/ Working')) {
    final dots = text.substring('/ Working'.length);
    if (dots.isEmpty || dots.split('').every((char) => char == '.')) {
      return _g2TextWidthsPx['/ Working']! + dots.length * 5;
    }
  }
  if (text.split('').every((char) => char == '\u00A0' || char == ' ')) {
    return text.length * _g2SpacePx;
  }
  return text.length * _g2SpacePx;
}

const int _chatFooterInsetPx = 7;
const int _chatHintGapPx = 10;
const String _timerChars = '0123456789:';
const List<int> _timerAdvances = <int>[
  192, 128, 192, 192, 208, 192, 192, 208, 192, 192, 64,
];
const List<List<int>> _timerKern = <List<int>>[
  <int>[0, -16, -16, 0, -16, 0, 0, -16, 0, 0, 0],
  <int>[0, -16, 0, 0, -16, 0, 0, -16, 0, 0, 0],
  <int>[0, -16, -16, 0, -16, 0, 0, -16, 0, 0, 0],
  <int>[0, -16, -16, 0, -16, 0, 0, -16, 0, 0, 0],
  <int>[-16, -32, -16, -16, -16, -16, -16, -32, -16, -16, 0],
  <int>[0, -16, -16, 0, -16, 0, 0, -16, 0, 0, 0],
  <int>[0, -16, -16, 0, -16, 0, 0, -16, 0, 0, 0],
  <int>[-16, -16, -16, -16, -48, -16, -16, -16, -16, -16, -16],
  <int>[0, -16, -16, 0, -16, 0, 0, -16, 0, 0, 0],
  <int>[0, -16, -16, 0, -16, 0, 0, -16, 0, 0, 0],
  <int>[0, -16, 0, 0, 0, 0, 0, -16, 0, 0, 0],
];

int g2TimerWidthPx(String text) {
  var total = 0;
  for (var i = 0; i < text.length; i++) {
    final index = _timerChars.indexOf(text[i]);
    if (index < 0) continue;
    final next = i + 1 < text.length ? _timerChars.indexOf(text[i + 1]) : -1;
    final kern = next < 0 ? 0 : _timerKern[index][next];
    total += (_timerAdvances[index] + kern + 8) >> 4;
  }
  return total;
}

String formatHudTimer(int seconds) {
  final total = seconds < 0 ? 0 : seconds;
  final minutes = total ~/ 60;
  final secs = (total % 60).toString().padLeft(2, '0');
  return '$minutes:$secs';
}

String chatFooterLine({required bool working, int elapsedSeconds = 0}) {
  if (!working) return '/ Waiting input...';
  const left = 'Working...';
  final hint = chatHintText(working: working);
  final hintX = HudLayout.canvasWidth - _chatFooterInsetPx - g2TextWidthPx(hint);
  final timer = formatHudTimer(elapsedSeconds);
  final timerRight = hintX - _chatHintGapPx;
  final timerStartInner =
      timerRight - g2TimerWidthPx(timer) - _chatFooterInsetPx;
  final statusEndInner = g2TextWidthPx(left);
  final gap = ((timerStartInner - statusEndInner) / _g2SpacePx).floor();
  return '$left${' ' * (gap < 1 ? 1 : gap)}$timer';
}

String chatHintText({required bool working}) {
  return working ? '[Tap & hold to stop response]' : '[Tap & hold to input]';
}

List<String> chatContentLines({
  required List<String> prompts,
  required List<String> responses,
}) {
  final lines = <String>[];
  for (final prompt in prompts) {
    lines.addAll(_prefixWrappedLines(prompt, '/ '));
  }
  for (final response in responses) {
    lines.addAll(_prefixWrappedLines(response, '> '));
  }
  return lines;
}

String chatPageText(List<String> contentLines) =>
    clampHudText(contentLines.join('\n'), keepTail: true);

String chatFooterText({
  required bool working,
  int elapsedSeconds = 0,
  int dividerStep = 0,
}) {
  final divider = working ? chatDividerForStep(dividerStep) : chatDivider;
  return '$divider\n'
      '${chatFooterLine(working: working, elapsedSeconds: elapsedSeconds)}';
}

String chatBackgroundText(List<String> contentChunk) {
  return contentChunk.take(4).join('\n');
}

const int composeVisiblePromptLines = 4;

List<String> _tailLines(List<String> lines, int maxLines) {
  if (lines.length <= maxLines) return lines;
  return lines.sublist(lines.length - maxLines);
}

List<String> _composePromptLines(String prompt) {
  final text = hudPlainText(prompt.trim());
  if (text.isEmpty) return const <String>[];
  return _wrapText(text, maxColumns: 58);
}

List<String> composeListeningLines(String transcript) {
  final promptLines = _composePromptLines(transcript);
  final lines = promptLines.isEmpty
      ? <String>['Listening...']
      : _tailLines(promptLines, composeVisiblePromptLines);
  final pad = '\u00A0' * composeLeftPadSpaces;
  return lines.map((line) => '$pad$line').toList();
}

String composeListeningContent(String transcript) {
  return composeListeningLines(transcript).join('\n');
}

String composeListeningFooter({int dividerStep = 0}) {
  return '${composeListeningDividerForStep(dividerStep)}\n'
      '[Release to finish recording]';
}

List<String> composeReviewLines(String prompt) {
  final pad = '\u00A0' * composeLeftPadSpaces;
  return _tailLines(_composePromptLines(prompt), composeVisiblePromptLines)
      .map((line) => '$pad$line')
      .toList();
}

String composeReviewContent(String prompt) {
  return composeReviewLines(prompt).join('\n');
}

String composeReviewFooter({required bool cancelSelected}) {
  return '$_composeDivider\n'
      '${cancelSelected ? '  Send' : '> Send'}\n'
      '${cancelSelected ? '> Cancel' : '  Cancel'}';
}

String draftComposerText({
  required String prompt,
  required bool review,
  int columns = 46,
}) {
  final text = prompt.trim();
  final lines = <String>['New task', ''];
  if (!review && text.isEmpty) {
    lines.add('● Speak now ...');
  } else if (text.isNotEmpty) {
    lines.addAll(
      _prefixWrappedLines(
        text,
        '· ',
        columns: columns,
        maxLines: 3,
      ),
    );
  }
  lines.add('');
  if (review) {
    lines.add('[ Send ]   Tap: send');
    lines.add('Double-tap: record again');
  } else {
    lines.add('Tap to finish · Double-tap: cancel');
  }
  return lines.join('\n');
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
      .take(1)
      .map(
        (entry) =>
            '${autumnFieldLabel(entry.key)}: ${oneLine(entry.value.value)}',
      );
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
  final bool isRule;
  final bool isRuleMatch;

  const HudEntryBlock({
    required this.label,
    required this.value,
    this.source,
    this.isRule = false,
    this.isRuleMatch = false,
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

class HudEntryData {
  final String? header;
  final List<String> lines;
  final List<HudEntryImage> images;
  final bool isCompany;

  const HudEntryData({
    this.header,
    required this.lines,
    this.images = const <HudEntryImage>[],
    this.isCompany = false,
  });

  bool get hasProfileHeader => header != null;
}

HudEntryDocument entryDocumentForRow(
  AutumnRow row, {
  bool skipLogoFields = false,
  bool skipNameFields = false,
  Set<String> skipKeys = const <String>{},
  AutumnSchema? schema,
}) {
  final scaffold = AutumnEntryScaffold.fromRow(row, schema: schema);
  final blocks = <HudEntryBlock>[];
  for (final field in scaffold.fields) {
    if (skipKeys.contains(field.key)) continue;
    if (skipLogoFields && AutumnCompanySchema.isLogoKey(field.key)) continue;
    if (skipNameFields && AutumnCompanySchema.isNameKey(field.key)) continue;
    blocks.add(
      HudEntryBlock(
        label: field.label,
        value: field.value,
        source: field.source,
        isRule: field.isRule,
        isRuleMatch: field.isRuleMatch,
      ),
    );
  }
  return HudEntryDocument(
    title: scaffold.title,
    sections: <HudEntrySection>[HudEntrySection(blocks: blocks)],
  );
}

HudEntryData entryDataForRow(
  AutumnRow row, {
  String? kind,
  AutumnSchema? schema,
  int columns = entryLineMaxColumns,
}) {
  final profile = AutumnProfileSchema.tryParse(row, outputKind: kind);
  if (profile != null) return _profileEntryData(profile, columns: columns);
  final company = AutumnCompanySchema.parse(
    row,
    outputKind: kind,
    schema: schema,
  );
  if (company.logoUrl != null) {
    return _companyEntryData(
      row,
      company,
      schema: schema,
      columns: columns,
    );
  }
  final scaffold = AutumnEntryScaffold.fromRow(
    row,
    outputKind: kind,
    schema: schema,
  );
  final title = truncate(oneLine(scaffold.title), entryTitleMaxChars);
  final fields = scaffold.fields;
  final first = fields.isEmpty ? null : fields.first;
  final headerLines = <String>[
    title,
    if (first != null)
      truncate(
        oneLine('${first.label}: ${first.value}'),
        profileHeaderHeadlineMaxChars,
      ),
  ];
  final segments = <List<String>>[];
  if (first != null &&
      first.source != null &&
      oneLine(first.source!).isNotEmpty) {
    segments.add(
      _wrapText(
        'Source: ${oneLine(first.source!)}',
        maxColumns: columns,
      ),
    );
  }
  if (fields.length > 1) {
    segments.addAll(
      _entrySegments(
        HudEntryDocument(
          title: title,
          sections: <HudEntrySection>[
            HudEntrySection(
              blocks: <HudEntryBlock>[
                for (final field in fields.skip(1))
                  HudEntryBlock(
                    label: field.label,
                    value: field.value,
                    source: field.source,
                    isRule: field.isRule,
                    isRuleMatch: field.isRuleMatch,
                  ),
              ],
            ),
          ],
        ),
        columns: columns,
      ),
    );
  }
  final body = _flattenSegments(segments);
  return HudEntryData(
    header: headerLines.join('\n'),
    lines: body.isEmpty ? const <String>['(no fields)'] : body,
  );
}

List<String> entryDocumentLines(HudEntryDocument document) {
  final title = truncate(oneLine(document.title), entryTitleMaxChars);
  final body = _flattenSegments(_entrySegments(document));
  return <String>[
    title,
    '',
    if (body.isEmpty) '(no fields)' else ...body,
  ];
}

HudEntryData _companyEntryData(
  AutumnRow row,
  AutumnCompany company, {
  AutumnSchema? schema,
  int columns = entryLineMaxColumns,
}) {
  final name = truncate(oneLine(company.name), profileHeaderNameMaxChars);
  final location = company.location == null
      ? ''
      : truncate(oneLine(company.location!), profileHeaderHeadlineMaxChars);
  final header = <String>[
    name,
    if (location.isNotEmpty) location,
  ].join('\n');
  final document = entryDocumentForRow(
    row,
    skipLogoFields: true,
    skipNameFields: true,
    skipKeys: <String>{
      if (company.locationKey != null) company.locationKey!,
    },
    schema: schema,
  );
  final body = _flattenSegments(_entrySegments(document, columns: columns));
  return HudEntryData(
    header: header,
    lines: body.isEmpty ? const <String>['(no fields)'] : body,
    images: <HudEntryImage>[
      HudEntryImage(name: 'Logo', url: company.logoUrl!),
    ],
    isCompany: true,
  );
}

HudEntryData _profileEntryData(
  AutumnProfile profile, {
  int columns = entryLineMaxColumns,
}) {
  final name = truncate(oneLine(profile.name), profileHeaderNameMaxChars);
  final headline = profile.headline == null
      ? ''
      : truncate(oneLine(profile.headline!), profileHeaderHeadlineMaxChars);
  final headerLines = <String>[
    name,
    if (headline.isNotEmpty) headline,
  ];
  final body = _flattenSegments(_profileSegments(profile, columns: columns));
  return HudEntryData(
    header: headerLines.join('\n'),
    lines: body.isEmpty ? const <String>['(no profile details)'] : body,
    images: <HudEntryImage>[
      if (profile.imageUrl != null)
        HudEntryImage(name: 'Headshot', url: profile.imageUrl!),
    ],
  );
}

List<List<String>> _profileSegments(
  AutumnProfile profile, {
  int columns = entryLineMaxColumns,
}) {
  final segments = <List<String>>[];
  if (profile.location != null) {
    segments.add(
      _wrapText(
        'LOCATION: ${oneLine(profile.location!)}',
        maxColumns: columns,
      ),
    );
  }
  if (profile.about != null) {
    segments.add(_wrapText(profile.about!, maxColumns: columns));
  }
  if (profile.experience.isNotEmpty) {
    segments.add(<String>[
      'EXPERIENCE',
      for (final item in profile.experience)
        ..._bulletLines(item, columns: columns),
    ]);
  }
  if (profile.education.isNotEmpty) {
    segments.add(<String>[
      'EDUCATION',
      for (final item in profile.education)
        ..._bulletLines(item, columns: columns),
    ]);
  }
  if (profile.highlights.isNotEmpty) {
    segments.add(<String>[
      'NOTES',
      for (final item in profile.highlights)
        ..._bulletLines(item, columns: columns),
    ]);
  }
  for (final extra in profile.extras) {
    segments.add(
      _wrapText(
        '${extra.label.toUpperCase()}: ${preserveLines(extra.value)}',
        maxColumns: columns,
      ),
    );
  }
  return segments;
}

List<String> _bulletLines(
  String item, {
  int columns = entryLineMaxColumns,
}) {
  final width = columns - 2 < 8 ? 8 : columns - 2;
  final wrapped = _wrapText(
    preserveLines(item),
    maxColumns: width,
  );
  if (wrapped.isEmpty) return const <String>[];
  return <String>[
    '- ${wrapped.first}',
    for (final line in wrapped.skip(1)) '  $line',
  ];
}

String entryBodyText(List<String> lines) => clampHudText(lines.join('\n'));

String entryPreviewBody(
  List<String> lines, {
  required int maxChars,
  required int columns,
  int maxLines = previewBodyMaxLines,
}) {
  final wrapped = <String>[];
  for (final line in lines) {
    if (line.trim().isEmpty) {
      wrapped.add('');
    } else {
      wrapped.addAll(_wrapLine(line, maxColumns: columns));
    }
  }
  final full = wrapped.join('\n');
  if (wrapped.length <= maxLines && full.runes.length <= maxChars) {
    return full;
  }
  if (maxChars <= 3) return truncate(full, maxChars);

  final kept = <String>[];
  var used = 0;
  for (final line in wrapped) {
    if (kept.length >= maxLines) break;
    final extra = kept.isEmpty ? 0 : 1;
    if (used + extra + line.runes.length > maxChars - 3) break;
    kept.add(line);
    used += extra + line.runes.length;
  }
  if (kept.isEmpty) return truncate(wrapped.first, maxChars);

  final last = kept.removeLast();
  final prefix = kept.isEmpty ? '' : '${kept.join('\n')}\n';
  final lastBudget = maxChars - prefix.runes.length;
  final widthBudget = columns < lastBudget ? columns : lastBudget;
  final clipped = _clipWithEllipsis(last, widthBudget);
  return '$prefix$clipped';
}

String _clipWithEllipsis(String value, int maxChars) {
  final runes = value.runes.toList();
  if (maxChars <= 3) return String.fromCharCodes(runes.take(maxChars));
  if (runes.length <= maxChars - 3) return '$value...';
  return '${String.fromCharCodes(runes.take(maxChars - 3))}...';
}

List<List<String>> _entrySegments(
  HudEntryDocument document, {
  int columns = entryLineMaxColumns,
}) {
  final segments = <List<String>>[];
  for (final section in document.sections) {
    final heading = section.heading == null ? '' : oneLine(section.heading!);
    if (heading.isNotEmpty) {
      segments.add(_wrapText(heading, maxColumns: columns));
    }
    for (final block in section.blocks) {
      final lines = <String>[];
      final label = oneLine(block.label);
      final value = preserveLines(block.value);
      final rendered = value.isEmpty ? '(empty)' : value;
      lines.addAll(
        _wrapText(
          label.isEmpty ? rendered : '$label: $rendered',
          maxColumns: columns,
        ),
      );
      final source = block.source == null ? '' : oneLine(block.source!);
      if (source.isNotEmpty) {
        lines.addAll(
          _wrapText('Source: $source', maxColumns: columns),
        );
      }
      if (lines.isNotEmpty) segments.add(lines);
    }
  }
  return segments;
}

List<String> _flattenSegments(List<List<String>> segments) {
  final lines = <String>[];
  for (final segment in segments) {
    if (segment.isEmpty) continue;
    if (lines.isNotEmpty) lines.add('');
    lines.addAll(segment);
  }
  return lines;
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
