import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/hud/hud_text.dart';
import 'package:autumn_g2/services/autumn/autumn_models.dart';

void main() {
  test('windowed nav marks the active row and shows overflow', () {
    final labels = List<String>.generate(12, (i) => 'Row $i');

    final first = windowedNav(labels, 0);
    expect(first, contains('> Row 0'));
    expect(first, contains('v'));

    final middle = windowedNav(labels, 6);
    expect(middle, contains('> Row 6'));
    expect(middle, contains('^'));
    expect(middle, contains('v'));
    expect(middle.split('\n').length, lessThanOrEqualTo(10));
  });

  test('truncate keeps short strings and ellipsizes long ones', () {
    expect(truncate('short', 10), 'short');
    expect(truncate('a very long label', 10), 'a very ...');
  });

  test('results preview includes position and title', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Modal Labs'},
      'stage': <String, dynamic>{'value': 'Series B'},
    });

    final preview = resultsPreview(row, 0, 3);
    expect(preview, contains('[1/3] Modal Labs'));
    expect(preview, contains('stage: Series B'));
  });

  test('short entry fits one flat page with all fields and sources', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Modal Labs', 'source_id': 's1'},
      'stage': <String, dynamic>{'value': 'Series B'},
      '_sources': <String, dynamic>{'s1': 'https://modal.com'},
    });

    final pages = entryPages(row, index: 0, total: 3);
    expect(pages, hasLength(1));
    final text = pages.single.text;
    expect(text, startsWith('[1/3] Modal Labs'));
    expect(text, contains('name\nModal Labs'));
    expect(text, contains('Source: https://modal.com'));
    expect(text, contains('stage\nSeries B'));
    expect(text.split('\n').length, lessThanOrEqualTo(entryPageMaxLines));
    expect(pages.single.images, isEmpty);
  });

  test('longer entries paginate without dropping fields or exceeding lines', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Modal Labs'},
      'description': <String, dynamic>{
        'value': 'Serverless GPU compute for AI inference and training.',
      },
      'stage': <String, dynamic>{'value': 'Series B'},
    });

    final pages = entryPages(row, index: 0, total: 2);
    expect(pages.length, greaterThan(1));

    final joined = pages.map((page) => page.text).join('\n');
    expect(joined, contains('name\nModal Labs'));
    expect(joined, contains('description'));
    expect(joined, contains('training.'));
    expect(joined, contains('stage\nSeries B'));

    for (var i = 0; i < pages.length; i++) {
      final text = pages[i].text;
      expect(text, startsWith('[1/2] Modal Labs'));
      expect(text, contains('· ${i + 1}/${pages.length}'));
      expect(text.split('\n').length, lessThanOrEqualTo(entryPageMaxLines));
      expect(utf8ByteLength(text), lessThanOrEqualTo(entryPageMaxBytes));
      for (final line in text.split('\n')) {
        expect(line.runes.length, lessThanOrEqualTo(60));
      }
    }
  });

  test('entry pagination stays under byte budget for long text', () {
    final long = List<String>.generate(200, (i) => 'finding-$i').join(' ');
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Long Entry'},
      'description': <String, dynamic>{'value': long},
      'stage': <String, dynamic>{'value': 'Seed'},
    });

    final pages = entryPages(row, index: 0, total: 2);
    expect(pages.length, greaterThan(1));
    final joined = pages.map((page) => page.text).join('\n');
    expect(joined, contains('stage\nSeed'));

    for (var i = 0; i < pages.length; i++) {
      final text = pages[i].text;
      expect(text, startsWith('[1/2] Long Entry'));
      expect(text, contains('· ${i + 1}/${pages.length}'));
      expect(text.split('\n').length, lessThanOrEqualTo(entryPageMaxLines));
      expect(utf8ByteLength(text), lessThanOrEqualTo(entryPageMaxBytes));
    }
  });

  test('nested sections and images are preserved for future formats', () {
    const document = HudEntryDocument(
      title: 'Research Brief',
      sections: <HudEntrySection>[
        HudEntrySection(
          heading: 'Overview',
          blocks: <HudEntryBlock>[
            HudEntryBlock(label: 'Summary', value: 'Line one\nLine two'),
          ],
        ),
        HudEntrySection(
          heading: 'People',
          blocks: <HudEntryBlock>[
            HudEntryBlock(
              label: 'Founder',
              value: 'Ada Lovelace',
              source: 'https://example.com/ada',
            ),
          ],
        ),
      ],
      images: <HudEntryImage>[
        HudEntryImage(name: 'Chart', url: 'https://example.com/chart.png'),
      ],
    );

    final pages = paginateEntryDocument(document, index: 1, total: 4);
    final joined = pages.map((page) => page.text).join('\n');
    expect(joined, contains('[2/4] Research Brief'));
    expect(joined, contains('Overview'));
    expect(joined, contains('Summary\nLine one\nLine two'));
    expect(joined, contains('People'));
    expect(joined, contains('Founder\nAda Lovelace'));
    expect(joined, contains('Source: https://example.com/ada'));
    expect(pages.first.images, hasLength(1));
    expect(pages.first.images.single.name, 'Chart');
    for (final page in pages.skip(1)) {
      expect(page.images, isEmpty);
    }
  });

  test('value text preserves line breaks and flattens labels', () {
    expect(preserveLines('line one\r\nline two'), 'line one\nline two');
    expect(oneLine(' line   one\nline two '), 'line one line two');
  });
}
