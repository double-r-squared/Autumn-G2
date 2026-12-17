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

  test('value text preserves line breaks', () {
    final cell = const AutumnCell('line one\nline two');
    expect(valueText('notes', cell, null), contains('line one\nline two'));
  });
}
