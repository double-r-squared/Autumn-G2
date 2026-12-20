import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/hud/hud_text.dart';

void main() {
  test('working divider is a connected gradient wave over the thin base rule', () {
    expect(chatDivider, '─' * 28);
    expect(hudWorkingDividerSteps, 24);
    expect(chatDividerForStep(0), '═${'─' * 27}');
    expect(chatDividerForStep(1), '${'═' * 3}${'─' * 25}');
    expect(
      chatDividerForStep(5),
      '${'═' * 3}${'━' * 4}${'═' * 4}${'─' * 17}',
    );
    expect(
      chatDividerForStep(10),
      '${'─' * 9}${'═' * 4}${'━' * 4}${'═' * 4}${'─' * 7}',
    );
    expect(chatDividerForStep(19), '${'─' * 27}═');
    for (var step = 20; step < hudWorkingDividerSteps; step++) {
      expect(chatDividerForStep(step), chatDivider);
    }
    for (var step = 0; step < hudWorkingDividerSteps; step++) {
      final line = chatDividerForStep(step);
      expect(line, hasLength(28));
      expect(RegExp('[^─═━]').hasMatch(line), isFalse);
      expect(line.split('').toSet().contains('─'), isTrue);
    }
  });

  test('listening divider grows the center band over the thin base rule', () {
    expect(composeListeningDividerSteps, 16);
    expect(composeListeningDividerForStep(0)[13], '━');
    expect(composeListeningDividerForStep(8)[13], '━');
    expect(composeListeningDividerForStep(16), composeListeningDividerForStep(0));
    final counts = <int>[];
    for (var step = 0; step < composeListeningDividerSteps; step++) {
      final line = composeListeningDividerForStep(step);
      expect(line, hasLength(27));
      expect(RegExp('[^─═━]').hasMatch(line), isFalse);
      expect(line[0], '─');
      expect(line[26], '─');
      expect(line[13], '━');
      expect('═'.allMatches(line).length, 8);
      counts.add('━'.allMatches(line).length);
    }
    expect(
      counts,
      <int>[1, 3, 5, 7, 9, 11, 13, 15, 17, 15, 13, 11, 9, 7, 5, 3],
    );
  });

  test('working footer scans the divider without a spinner indent', () {
    expect(
      chatFooterLine(working: true),
      'Working...${' ' * 34}0:00',
    );
    expect(
      chatFooterText(working: true, dividerStep: 5),
      '${chatDividerForStep(5)}\nWorking...${' ' * 34}0:00',
    );
    expect(
      chatFooterText(working: false),
      '$chatDivider\n/ Waiting input...${' ' * 39}0:00',
    );
  });
}
