import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

import '../theme/autumn_theme.dart';

class MarkdownText extends StatefulWidget {
  final String data;
  final TextStyle? style;
  final void Function(String url)? onOpenLink;

  const MarkdownText({
    super.key,
    required this.data,
    this.style,
    this.onOpenLink,
  });

  @override
  State<MarkdownText> createState() => _MarkdownTextState();
}

class _MarkdownTextState extends State<MarkdownText> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final data = widget.data.trim();
    if (data.isEmpty) return const SizedBox.shrink();
    final p = AutumnPalette.of(context);
    final base = widget.style ??
        autumnText(
          p,
          size: 14,
          letterSpacing: -0.14,
          height: 1.4,
        );
    final nodes = md.Document(
      extensionSet: md.ExtensionSet.gitHubWeb,
    ).parseLines(data.split('\n'));
    final blocks = _blocks(nodes, p, base);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: blocks,
    );
  }

  List<Widget> _blocks(
    List<md.Node> nodes,
    AutumnPalette p,
    TextStyle base,
  ) {
    final widgets = <Widget>[];
    for (final node in nodes) {
      final widget = _block(node, p, base);
      if (widget == null) continue;
      if (widgets.isNotEmpty) widgets.add(const SizedBox(height: 8));
      widgets.add(widget);
    }
    return widgets;
  }

  Widget? _block(md.Node node, AutumnPalette p, TextStyle base) {
    if (node is md.Text) {
      final text = node.text.trim();
      if (text.isEmpty) return null;
      return _inline([md.Text(text)], p, base);
    }
    if (node is! md.Element) return null;
    switch (node.tag) {
      case 'p':
        return _inline(node.children, p, base);
      case 'h1':
      case 'h2':
      case 'h3':
      case 'h4':
      case 'h5':
      case 'h6':
        final size = switch (node.tag) {
          'h1' => 24.0,
          'h2' => 21.0,
          'h3' => 18.0,
          'h4' => 16.0,
          'h5' => 15.0,
          _ => 14.0,
        };
        final heading = base.copyWith(
          fontSize: size,
          fontWeight: FontWeight.w600,
          height: 1.25,
          letterSpacing: (-size / 20),
        );
        return _inline(node.children, p, heading);
      case 'ul':
      case 'ol':
        return _list(node, p, base);
      case 'pre':
        final code = node.textContent.trimRight();
        if (code.isEmpty) return null;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: p.surfaceLight,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: p.border),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectableText(
              code,
              style: base.copyWith(
                fontFamily: 'monospace',
                fontSize: (base.fontSize ?? 14) - 1.5,
                letterSpacing: 0,
                color: p.text,
                height: 1.45,
              ),
            ),
          ),
        );
      case 'blockquote':
        final quoteStyle = base.copyWith(color: p.textDim);
        final children = _blocks(node.children ?? const <md.Node>[], p, quoteStyle);
        if (children.isEmpty) return null;
        return Container(
          padding: const EdgeInsets.only(left: 10),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: p.border, width: 2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: children,
          ),
        );
      case 'hr':
        return Container(height: 1, color: p.border);
      case 'table':
        return _table(node, p, base);
      default:
        final children = node.children;
        if (children == null || children.isEmpty) return null;
        return _inline(children, p, base);
    }
  }

  Widget _list(md.Element node, AutumnPalette p, TextStyle base) {
    final ordered = node.tag == 'ol';
    final start = int.tryParse(node.attributes['start'] ?? '') ?? 1;
    final items = <Widget>[];
    var index = 0;
    for (final child in node.children ?? const <md.Node>[]) {
      if (child is! md.Element || child.tag != 'li') continue;
      final marker = ordered ? '${start + index}.' : '•';
      index++;
      if (items.isNotEmpty) items.add(const SizedBox(height: 4));
      items.add(_listItem(child, marker, p, base));
    }
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: items,
    );
  }

  Widget _listItem(
    md.Element item,
    String marker,
    AutumnPalette p,
    TextStyle base,
  ) {
    const blockTags = <String>{
      'p',
      'ul',
      'ol',
      'pre',
      'blockquote',
      'hr',
      'h1',
      'h2',
      'h3',
      'h4',
      'h5',
      'h6',
      'table',
    };
    final content = <Widget>[];
    final inlineNodes = <md.Node>[];

    void flushInline() {
      if (inlineNodes.isEmpty) return;
      final widget = _inline(List<md.Node>.from(inlineNodes), p, base);
      inlineNodes.clear();
      if (content.isNotEmpty) content.add(const SizedBox(height: 4));
      content.add(widget);
    }

    for (final child in item.children ?? const <md.Node>[]) {
      if (child is md.Element && (child.tag == 'ul' || child.tag == 'ol')) {
        flushInline();
        if (content.isNotEmpty) content.add(const SizedBox(height: 4));
        content.add(_list(child, p, base));
      } else if (child is md.Element && blockTags.contains(child.tag)) {
        flushInline();
        final widget = _block(child, p, base);
        if (widget == null) continue;
        if (content.isNotEmpty) content.add(const SizedBox(height: 4));
        content.add(widget);
      } else {
        inlineNodes.add(child);
      }
    }
    flushInline();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 18,
          child: Text(
            marker,
            style: base.copyWith(color: p.textDim),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: content,
          ),
        ),
      ],
    );
  }

  Widget? _table(md.Element node, AutumnPalette p, TextStyle base) {
    final rows = <md.Element>[];
    void collect(md.Node child) {
      if (child is! md.Element) return;
      if (child.tag == 'tr') {
        rows.add(child);
        return;
      }
      for (final grandchild in child.children ?? const <md.Node>[]) {
        collect(grandchild);
      }
    }

    collect(node);
    if (rows.isEmpty) return null;
    final columns = rows
        .map((row) => (row.children ?? const <md.Node>[])
            .whereType<md.Element>()
            .where((cell) => cell.tag == 'td' || cell.tag == 'th')
            .length)
        .fold<int>(0, math.max);
    if (columns == 0) return null;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        border: TableBorder.all(color: p.border, width: 1),
        defaultColumnWidth: const IntrinsicColumnWidth(),
        children: [
          for (final row in rows)
            TableRow(
              decoration: (row.children ?? const <md.Node>[])
                      .whereType<md.Element>()
                      .any((cell) => cell.tag == 'th')
                  ? BoxDecoration(color: p.surfaceLight)
                  : null,
              children: [
                for (var i = 0; i < columns; i++)
                  _tableCell(row, i, p, base),
              ],
            ),
        ],
      ),
    );
  }

  Widget _tableCell(
    md.Element row,
    int index,
    AutumnPalette p,
    TextStyle base,
  ) {
    final cells = (row.children ?? const <md.Node>[])
        .whereType<md.Element>()
        .where((cell) => cell.tag == 'td' || cell.tag == 'th')
        .toList();
    if (index >= cells.length) return const SizedBox.shrink();
    final cell = cells[index];
    final style = cell.tag == 'th'
        ? base.copyWith(fontWeight: FontWeight.w600)
        : base;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: _inline(cell.children, p, style),
    );
  }

  Widget _inline(
    List<md.Node>? nodes,
    AutumnPalette p,
    TextStyle style,
  ) {
    final spans = _inlineSpans(nodes ?? const <md.Node>[], p, style);
    if (spans.isEmpty) return const SizedBox.shrink();
    return SelectableText.rich(
      TextSpan(children: spans),
      style: style,
    );
  }

  List<InlineSpan> _inlineSpans(
    List<md.Node> nodes,
    AutumnPalette p,
    TextStyle style,
  ) {
    final spans = <InlineSpan>[];
    for (final node in nodes) {
      if (node is md.Text) {
        spans.add(TextSpan(text: node.text, style: style));
        continue;
      }
      if (node is! md.Element) continue;
      switch (node.tag) {
        case 'br':
          spans.add(const TextSpan(text: '\n'));
        case 'strong':
          spans.addAll(
            _inlineSpans(
              node.children ?? const <md.Node>[],
              p,
              style.copyWith(fontWeight: FontWeight.w600),
            ),
          );
        case 'em':
          spans.addAll(
            _inlineSpans(
              node.children ?? const <md.Node>[],
              p,
              style.copyWith(fontStyle: FontStyle.italic),
            ),
          );
        case 'del':
          spans.addAll(
            _inlineSpans(
              node.children ?? const <md.Node>[],
              p,
              style.copyWith(decoration: TextDecoration.lineThrough),
            ),
          );
        case 'code':
          spans.add(
            TextSpan(
              text: node.textContent,
              style: style.copyWith(
                fontFamily: 'monospace',
                fontSize: (style.fontSize ?? 14) - 0.5,
                letterSpacing: 0,
                backgroundColor: p.surfaceLight,
              ),
            ),
          );
        case 'a':
          final href = node.attributes['href']?.trim() ?? '';
          final linkStyle = style.copyWith(
            decoration: TextDecoration.underline,
            decorationColor: p.textDim,
            decorationThickness: 1.2,
          );
          TapGestureRecognizer? recognizer;
          if (href.isNotEmpty && widget.onOpenLink != null) {
            recognizer = TapGestureRecognizer()
              ..onTap = () => widget.onOpenLink!(href);
            _recognizers.add(recognizer);
          }
          spans.add(
            TextSpan(
              style: linkStyle,
              recognizer: recognizer,
              children: _inlineSpans(
                node.children ?? const <md.Node>[],
                p,
                linkStyle,
              ),
            ),
          );
        case 'img':
          final alt = node.attributes['alt']?.trim() ?? '';
          if (alt.isNotEmpty) spans.add(TextSpan(text: alt, style: style));
        default:
          spans.addAll(
            _inlineSpans(
              node.children ?? const <md.Node>[],
              p,
              style,
            ),
          );
      }
    }
    return spans;
  }
}
