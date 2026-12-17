import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/autumn/autumn_models.dart';
import '../theme/autumn_theme.dart';
import '../widgets/autumn_widgets.dart';

class ResultDetailView extends StatelessWidget {
  final AppState state;
  final int index;

  const ResultDetailView({
    super.key,
    required this.state,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    final row = index < state.rows.length ? state.rows[index] : null;
    final p = AutumnPalette.of(context);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: p.border, width: 1),
                ),
              ),
              child: Row(
                children: [
                  AutumnIconButton(
                    iconPath: AutumnIcons.chevronLeft,
                    label: 'Back',
                    iconSize: 18,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      row?.title ?? 'Result',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: autumnText(p, size: 17, letterSpacing: -0.17),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: row == null
                  ? const Center(
                      child: AutumnEmptyState(
                        title: 'Result unavailable',
                        description: 'This result is no longer available.',
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          if (row.columns.isNotEmpty)
                            AutumnCard(
                              padding: EdgeInsets.zero,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (var i = 0; i < row.columns.length; i++) ...[
                                    _FieldBlock(
                                      field: row.columns[i],
                                      source:
                                          row.sources[row.columns[i].value.sourceId],
                                    ),
                                    if (i < row.columns.length - 1)
                                      const AutumnDivider(),
                                  ],
                                ],
                              ),
                            ),
                          if (row.sources.isNotEmpty)
                            AutumnCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 8,
                                children: [
                                  Text(
                                    'Sources',
                                    style: autumnText(
                                      p,
                                      size: 15,
                                      letterSpacing: -0.15,
                                    ),
                                  ),
                                  for (final source in row.sources.entries)
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        SizedBox(
                                          width: 32,
                                          child: Text(
                                            source.key,
                                            style: autumnText(
                                              p,
                                              size: 11,
                                              letterSpacing: -0.11,
                                              color: p.textDim,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: SelectableText(
                                            source.value,
                                            style: autumnText(
                                              p,
                                              size: 13,
                                              letterSpacing: -0.13,
                                              color: p.textDim,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          AutumnYellowButton(
                            label: 'Show on glasses',
                            iconPath: AutumnIcons.glasses,
                            expanded: true,
                            onTap: () async {
                              await state.showOnGlasses(index);
                              if (context.mounted) {
                                Navigator.of(context).pop();
                              }
                            },
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldBlock extends StatelessWidget {
  final MapEntry<String, AutumnCell> field;
  final String? source;

  const _FieldBlock({required this.field, this.source});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final value = field.value.value.isEmpty ? '(empty)' : field.value.value;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            field.key,
            style: autumnText(
              p,
              size: 13,
              letterSpacing: -0.13,
              color: p.textDim,
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(
            value,
            style: autumnText(p, size: 15, letterSpacing: -0.15),
          ),
          if (source != null) ...[
            const SizedBox(height: 8),
            SelectableText(
              'Source: $source',
              style: autumnText(
                p,
                size: 11,
                letterSpacing: -0.11,
                color: p.textDim,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
