import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/hud/hud_text.dart';
import 'package:autumn_g2/models/hud_layout.dart';
import 'package:autumn_g2/models/saved_task.dart';
import 'package:autumn_g2/services/autumn/autumn_models.dart';

void main() {
  test('windowed nav marks the active row and shows arrows for overflow', () {
    final labels = List<String>.generate(12, (i) => 'Row $i');

    final first = windowedNav(labels, 0, navWidth: 160);
    expect(first, contains('> Row 0'));
    expect(first, contains('   Row 1'));
    expect(first, contains('↓'));
    expect(first, isNot(contains('↑')));
    expect(first.split('\n').length, 10);

    final middle = windowedNav(labels, 6, navWidth: 160);
    expect(middle, contains('> Row 6'));
    expect(middle, contains('↑'));
    expect(middle, contains('↓'));
    expect(middle.split('\n').length, lessThanOrEqualTo(10));
    expect(middle.split('\n').where((line) => line.startsWith('>')).length, 1);

    for (final arrow in <String>['↑', '↓']) {
      final line = middle.split('\n').firstWhere((line) => line.contains(arrow));
      expect(line, '${' ' * 14}$arrow');
    }
    final narrow = windowedNav(labels, 0, navWidth: 148);
    expect(narrow.split('\n').last, '${' ' * 12}↓');
  });

  test('truncate keeps short strings and ellipsizes long ones', () {
    expect(truncate('short', 10), 'short');
    expect(truncate('a very long label', 10), 'a very ...');
  });

  test('task preview puts count on its own line and lists a few names', () {
    AutumnRow row(String name) =>
        AutumnRow.fromJson(<String, dynamic>{
          'name': <String, dynamic>{'value': name},
        });
    final task = SavedTask(
      id: 't1',
      title: 'Find AI infrastructure startups',
      prompts: const <String>['Find AI infrastructure startups'],
      rows: <AutumnRow>[
        row('Modal Labs'),
        row('Together AI'),
        row('Groq'),
        row('Cerebras'),
        row('CoreWeave'),
      ],
      createdAt: DateTime(2026, 12, 17),
    );

    final preview = taskPreview(task, 0, 2);
    final lines = preview.split('\n');
    expect(lines[0], 'Find AI infrastructure startups');
    expect(lines[1], '5 results');
    expect(preview, isNot(contains('[1/2]')));
    expect(preview, contains('· Modal Labs'));
    expect(preview, contains('· Together AI'));
    expect(preview, contains('· Groq'));
    expect(preview, contains('· Cerebras'));
    expect(preview, isNot(contains('· CoreWeave')));
    expect(preview, contains('...'));
    expect(preview, isNot(contains('Last prompt')));
  });

  test('task preview keeps the title on one line and count underneath', () {
    final task = SavedTask(
      id: 't1',
      title: 'A very long task name ' * 5,
      rows: const <AutumnRow>[],
      createdAt: DateTime(2026, 12, 17),
    );
    final preview = taskPreview(task, 0, 1);
    final lines = preview.split('\n');
    expect(lines[0].length, lessThanOrEqualTo(44));
    expect(lines[0], endsWith('...'));
    expect(lines[1], '0 results');
  });

  test('results preview includes title without the entry counter', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Modal Labs'},
      'stage': <String, dynamic>{'value': 'Series B'},
    });

    final preview = resultsPreview(row, 0, 3);
    expect(preview, startsWith('Modal Labs'));
    expect(preview, isNot(contains('[1/3]')));
    expect(preview, contains('Stage: Series B'));
  });

  test('results preview truncates long titles before the counter container', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{
        'value': 'A very long company title that would collide with the counter',
      },
    });

    final preview = resultsPreview(row, 0, 3, titleMaxChars: 20);
    expect(preview.split('\n').first, 'A very long compa...');
  });

  test('short entry keeps all fields and sources in one line list', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Modal Labs'},
      'stage': <String, dynamic>{'value': 'Series B', 'source_id': 's1'},
      '_sources': <String, dynamic>{'s1': 'https://modal.com'},
    });

    final data = entryDataForRow(row);
    expect(data.header, 'Modal Labs\nStage: Series B');
    final text = data.lines.join('\n');
    expect(text, contains('Source: https://modal.com'));
    expect(text, isNot(contains('[1/3]')));
    expect(text, isNot(contains('name\nModal Labs')));
    expect(text, isNot(contains('Stage: Series B')));
    expect(data.images, isEmpty);
  });

  test('long entry data stays in one scrollable line list', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Modal Labs'},
      'stage': <String, dynamic>{'value': 'Series B'},
      'description': <String, dynamic>{
        'value': List<String>.filled(
          16,
          'Serverless GPU compute for AI inference and training.',
        ).join(' '),
      },
    });

    final data = entryDataForRow(row);
    expect(data.header, 'Modal Labs\nStage: Series B');
    expect(data.lines.length, greaterThan(profileBodyMaxLines));
    final text = entryBodyText(data.lines);
    expect(text, data.lines.join('\n'));
    expect(text, isNot(contains('name\nModal Labs')));
    expect(text, contains('Description:'));
    expect(text, contains('training.'));
    expect(text, isNot(contains('Stage: Series B')));
    for (final line in data.lines) {
      expect(line.runes.length, lessThanOrEqualTo(entryLineMaxColumns));
    }
  });

  test('entry body keeps all lines in one native-scroll string', () {
    final long = List<String>.generate(50, (i) => 'finding-$i').join(' ');
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Long Entry'},
      'stage': <String, dynamic>{'value': 'Seed'},
      'description': <String, dynamic>{'value': long},
    });

    final data = entryDataForRow(row);
    expect(data.header, 'Long Entry\nStage: Seed');
    expect(data.lines.length, greaterThan(profileBodyMaxLines));
    final body = entryBodyText(data.lines);
    expect(body, contains('Description: finding-0'));
    expect(body, contains('finding-49'));
    expect(body.runes.length, lessThanOrEqualTo(hudUpgradeContentLimit));
  });

  test('preview body truncates to the char budget and line window with ellipsis', () {
    final lines = <String>[
      'Line one has several words to wrap in the narrow preview pane',
      'Line two keeps going with more details and source material',
      'Line three has even more details that will not fit',
      'Line four is far beyond the visible preview body height',
    ];
    final preview = entryPreviewBody(
      lines,
      maxChars: 120,
      columns: 32,
      maxLines: 7,
    );
    expect(preview.runes.length, lessThanOrEqualTo(120));
    expect(preview.split('\n').length, lessThanOrEqualTo(7));
    expect(preview, endsWith('...'));
    for (final line in preview.split('\n')) {
      expect(line.runes.length, lessThanOrEqualTo(32));
    }

    final short = entryPreviewBody(
      const <String>['Short body'],
      maxChars: 120,
      columns: 32,
      maxLines: 7,
    );
    expect(short, 'Short body');

    final tiny = entryPreviewBody(
      lines,
      maxChars: 60,
      columns: 32,
      maxLines: 7,
    );
    expect(tiny.runes.length, lessThanOrEqualTo(60));
    expect(tiny, endsWith('...'));
  });

  test('entry body wraps paragraphs at the preview width instead of pre-wrapped breaks', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Preview Row'},
      'stage': <String, dynamic>{'value': 'Seed'},
      'description': <String, dynamic>{
        'value':
            'Graph theory focus: Graph algorithms for resilient networks; '
            'spectral graph theory; planar separators',
      },
    });
    final preview = entryDataForRow(row, columns: 40);
    for (final line in preview.lines) {
      expect(line.runes.length, lessThanOrEqualTo(40));
    }
    expect(preview.lines, contains('Description: Graph theory focus: Graph'));
    expect(preview.lines, contains('algorithms for resilient networks;'));
    expect(preview.lines, contains('spectral graph theory; planar separators'));
    expect(preview.lines, isNot(contains('resilient networks;')));
  });

  test('entry body clamps oversized text at the native upgrade limit', () {
    final huge = List<String>.filled(400, 'long-field-value').join(' ');
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Huge Entry'},
      'stage': <String, dynamic>{'value': 'Seed'},
      'description': <String, dynamic>{'value': huge},
    });
    final data = entryDataForRow(row);
    final body = entryBodyText(data.lines);
    expect(body.runes.length, lessThanOrEqualTo(hudUpgradeContentLimit));
    expect(body, endsWith('...'));
  });

  test('company logo rows build a header, logo image, and skip header fields', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Modal Labs'},
      'logo_url': <String, dynamic>{'value': '/dev/logo_modal.png'},
      'location': <String, dynamic>{'value': 'New York, NY'},
      'description': <String, dynamic>{
        'value': 'Serverless GPU compute for AI inference and training.',
      },
      'website': <String, dynamic>{'value': 'https://modal.com'},
    });

    final data = entryDataForRow(row, kind: 'company');
    expect(data.isCompany, isTrue);
    expect(data.header, 'Modal Labs\nNew York, NY');
    expect(data.images, hasLength(1));
    expect(data.images.single.url, '/dev/logo_modal.png');
    final allText = data.lines.join('\n');
    expect(allText, isNot(contains('Logo url')));
    expect(allText, isNot(contains('name\nModal Labs')));
    expect(allText, isNot(contains('New York, NY')));
    expect(allText, contains('Description: Serverless'));
    expect(allText, contains('Website: https://modal.com'));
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

    final lines = entryDocumentLines(document);
    final joined = lines.join('\n');
    expect(joined, startsWith('Research Brief'));
    expect(joined, contains('Overview'));
    expect(joined, contains('Summary: Line one\nLine two'));
    expect(joined, contains('People'));
    expect(joined, contains('Founder: Ada Lovelace'));
    expect(joined, contains('Source: https://example.com/ada'));
    expect(document.images, hasLength(1));
    expect(document.images.single.name, 'Chart');
  });

  test('value text preserves line breaks and flattens labels', () {
    expect(preserveLines('line one\r\nline two'), 'line one\nline two');
    expect(oneLine(' line   one\nline two '), 'line one line two');
  });

  test('profile pages render headshot, inline metadata and clean sections', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Claude Shannon', 'source_id': 's1'},
      'headline': <String, dynamic>{
        'value': 'Mathematician & engineer · Father of information theory',
      },
      'image_url': <String, dynamic>{
        'value': '/dev/profile_claude_shannon.png',
      },
      'location': <String, dynamic>{'value': 'Cambridge, Massachusetts'},
      'about': <String, dynamic>{
        'value':
            'Claude Elwood Shannon (1916–2001) was an American mathematician, electrical engineer, and cryptographer. He founded information theory and laid the groundwork for digital circuit design and modern communication systems.',
      },
      'experience': <String, dynamic>{
        'value': <String>[
          'Bell Labs · Research mathematician (1941–1972)',
          'MIT · Professor of mathematics and electrical engineering (1956–1978)',
        ],
      },
      'education': <String, dynamic>{
        'value': <String>['University of Michigan · B.S. 1936', 'MIT · M.S. & Ph.D. 1940'],
      },
      'notes': <String, dynamic>{
        'value': <String>[
          'Published A Mathematical Theory of Communication (1948)',
          'Introduced the bit as a fundamental unit of information',
        ],
      },
      'links': <String, dynamic>{
        'value': <String>[
          'https://en.wikipedia.org/wiki/Claude_Shannon',
          'https://www.britannica.com/biography/Claude-Shannon',
        ],
      },
      'website': <String, dynamic>{'value': 'https://example.com'},
      '_sources': <String, dynamic>{
        's1': 'https://en.wikipedia.org/wiki/Claude_Shannon',
      },
    });

    final data = entryDataForRow(row, kind: 'person');
    expect(data.lines.length, greaterThan(profileBodyMaxLines));
    expect(data.images, hasLength(1));
    expect(data.images.single.name, 'Headshot');
    expect(
      data.images.single.url,
      '/dev/profile_claude_shannon.png',
    );
    expect(data.header, startsWith('Claude Shannon'));
    expect(data.header, isNot(contains('1/')));
    expect(data.header!.split('\n').length, lessThanOrEqualTo(2));

    final joined = data.lines.join('\n');
    expect(joined, contains('LOCATION: Cambridge, Massachusetts'));
    expect(joined, contains('Claude Elwood Shannon'));
    expect(joined, contains('EXPERIENCE'));
    expect(joined, contains('- Bell Labs'));
    expect(joined, contains('EDUCATION'));
    expect(joined, contains('NOTES'));
    expect(joined, isNot(contains('Source:')));
    expect(joined, isNot(contains('https://')));
    expect(joined, isNot(contains('website')));

    expect(entryBodyText(data.lines), contains('NOTES'));

    final preview = resultsPreview(row, 0, 3);
    expect(preview, startsWith('Claude Shannon'));
    expect(preview, contains('Mathematician & engineer'));
    expect(preview, contains('LOCATION: Cambridge, Massachusetts'));
    expect(rowSubtitle(row), contains('Mathematician & engineer'));
  });

  test('rule fields humanize labels and render inline', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Avery Chen'},
      'institution': <String, dynamic>{'value': 'Northwind Computing Center'},
      'rule_studies_graph_theory': <String, dynamic>{'value': 'match'},
      'rule_region_tenure_over_5_years': <String, dynamic>{'value': 'unclear'},
      'rule_chain_link': <String, dynamic>{'value': 'not match'},
      'rule_extra_check': <String, dynamic>{'value': 'unsure'},
      'graph_theory_focus': <String, dynamic>{'value': 'Graph theory'},
    });

    final data = entryDataForRow(row);
    final full = '${data.header}\n${data.lines.join('\n')}';
    expect(full, startsWith('Avery Chen'));
    expect(full, contains('Institution: Northwind Computing Center'));
    expect(full, contains('Studies graph theory: match'));
    expect(full, isNot(contains('rule_')));
    expect(full, contains('Region tenure over 5 years: unclear'));
    expect(full, contains('Chain link: not match'));
    expect(full, contains('Extra check: unsure'));
    expect(full, isNot(contains('Name: Avery Chen')));
  });

  test('chat terminal pages keep footer pinned and prefix user/assistant turns', () {
    final lines = chatContentLines(
      prompts: const <String>['Find graph theory researchers'],
      responses: const <String>['**Found** 16 rows.'],
    );
    expect(lines, contains('/ Find graph theory researchers'));
    expect(lines, contains('> Found 16 rows.'));
    final wrapped = chatContentLines(
      prompts: const <String>[
        'Find graph theory researchers working across Cascadia and nearby '
        'institutions with detailed profile links and sources for each person',
      ],
      responses: const <String>[],
    );
    expect(wrapped.first, startsWith('/ '));
    expect(wrapped.skip(1).every((line) => line.startsWith('   ')), isTrue);
    final text = chatPageText(lines);
    expect(text, '/ Find graph theory researchers\n> Found 16 rows.');
    expect(text, isNot(contains('/ Waiting input...')));
    final tail = chatPageText(List<String>.filled(400, 'chat-line-value'));
    expect(tail.runes.length, lessThanOrEqualTo(hudUpgradeContentLimit));
    expect(tail, startsWith('...'));
    final footer = chatFooterText(working: false);
    final footerSplit = footer.split('\n');
    expect(footerSplit, hasLength(2));
    expect(footerSplit.first, chatDivider);
    expect(footerSplit.last, '/ Waiting input...');
    expect(footerSplit.last, isNot(contains('0:00')));
    expect(footerSplit.last, isNot(contains('Tap & hold')));
    expect(chatHintText(working: false), '[Tap & hold to input]');
    expect(chatDivider, '─' * 28);
    expect(chatDivider, isNot(contains('-')));

    final working = chatPageText(lines);
    expect(working, text);
    expect(working, isNot(contains('Working')));
    final workingFooter = chatFooterText(working: true, dividerStep: 5);
    expect(
      workingFooter.split('\n').first,
      chatDividerForStep(5),
    );
    expect(
      workingFooter.split('\n').last,
      'Working...${' ' * 34}0:00',
    );
    expect(
      workingFooter.split('\n').last,
      isNot(contains('Tap & hold')),
    );
    expect(chatHintText(working: true), '[Tap & hold to stop response]');
  });

  test('chat composer grows up to three prompt lines above fixed controls', () {
    final pad = '\u00A0' * composeLeftPadSpaces;
    final listening = composeListeningContent('');
    expect(listening, '${pad}Listening...');
    final listeningFooter = composeListeningFooter();
    final listeningLines = listeningFooter.split('\n');
    expect(listeningLines, <String>[
      composeListeningDividerForStep(0),
      '[Release to finish recording]',
    ]);
    expect(
      composeListeningFooter(dividerStep: 7).split('\n').first,
      composeListeningDividerForStep(7),
    );
    final withWord = composeListeningContent('find graph');
    expect(withWord, '${pad}find graph');
    expect(withWord, isNot(contains('Listening')));
    expect(withWord, isNot(contains('·')));
    expect(composeListeningFooter(), listeningFooter);

    final longPrompt = List<String>.generate(
      40,
      (index) => 'word$index',
    ).join(' ');
    final listeningLinesFull = composeListeningLines(longPrompt);
    expect(listeningLinesFull, hasLength(composeVisiblePromptLines));
    expect(listeningLinesFull.first, startsWith(pad));
    expect(listeningLinesFull.last, contains('word39'));
    expect(listeningLinesFull.join('\n'), isNot(contains('word0 ')));
    expect(listeningLinesFull.join('\n'), isNot(contains('Listening')));
    final reviewLinesFull = composeReviewLines(longPrompt);
    expect(reviewLinesFull, hasLength(composeVisiblePromptLines));
    expect(reviewLinesFull.first, startsWith(pad));
    expect(reviewLinesFull.last, contains('word39'));

    final review = composeReviewContent('find graph theory researchers');
    expect(review, '${pad}find graph theory researchers');
    expect(review, isNot(contains('·')));
    expect(review, isNot(contains('Send')));
    final reviewFooter = composeReviewFooter(cancelSelected: false);
    expect(reviewFooter.split('\n'), <String>[
      '─' * 27,
      '> Send',
      '  Cancel',
    ]);
    final cancel = composeReviewFooter(cancelSelected: true);
    expect(cancel.split('\n'), <String>[
      '─' * 27,
      '  Send',
      '> Cancel',
    ]);
  });

  test('chat footer keeps bright status, timer, and dim hint separate', () {
    expect(
      chatFooterLine(working: false),
      '/ Waiting input...',
    );
    expect(
      chatFooterLine(working: false, elapsedSeconds: 65),
      '/ Waiting input...',
    );
    expect(
      chatFooterLine(working: true),
      'Working...${' ' * 34}0:00',
    );
    expect(formatHudTimer(0), '0:00');
    expect(formatHudTimer(65), '1:05');
    expect(g2TimerWidthPx('0:00'), 40);
    expect(g2TimerWidthPx('1:05'), 36);
    expect(g2TimerWidthPx('59:59'), 52);
    expect(chatHintText(working: false), '[Tap & hold to input]');
    expect(chatHintText(working: true), '[Tap & hold to stop response]');
    expect(g2TextWidthPx('[Tap & hold to input]'), 178);
    expect(g2TextWidthPx('[Tap & hold to stop response]'), 255);
    expect(g2TextWidthPx('+ New Task'), 98);
  });
}
