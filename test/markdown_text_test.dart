import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:autumn_g2/theme/autumn_theme.dart';
import 'package:autumn_g2/widgets/markdown_text.dart';

void main() {
  testWidgets('renders markdown blocks, inline styles, and links', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildMaterialTheme(AutumnPalette.dark),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: MarkdownText(
              data: '# Title\n\nSome **bold** text with `code`.\n\n'
                  '- item one\n- item two\n\n'
                  '[Example](https://example.org)',
              onOpenLink: _noop,
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final text = tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .map((widget) => widget.data ?? widget.textSpan?.toPlainText() ?? '')
        .join('\n');
    expect(text, contains('Title'));
    expect(text, contains('Some bold text with code.'));
    expect(text, contains('item one'));
    expect(text, contains('item two'));
    expect(text, contains('Example'));
    expect(text, isNot(contains('**')));
    expect(text, isNot(contains('](https://')));
  });
}

void _noop(String url) {}
