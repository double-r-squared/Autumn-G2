import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/autumn_case.dart';
import '../theme/autumn_theme.dart';
import '../widgets/autumn_widgets.dart';

class CasesView extends StatelessWidget {
  final AppState state;

  const CasesView({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final cases = state.cases;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          AutumnYellowButton(
            label: 'New case',
            iconPath: AutumnIcons.newNote,
            expanded: true,
            onTap: state.createCase,
          ),
          if (cases.isEmpty)
            const AutumnCard(
              child: AutumnEmptyState(
                iconPath: AutumnIcons.newNote,
                title: 'No cases yet',
                description:
                    'Start a new case to keep a research thread and its results.',
              ),
            )
          else
            AutumnCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < cases.length; i++) ...[
                    _CaseRow(
                      item: cases[i],
                      onTap: () => state.openCase(cases[i].id),
                    ),
                    if (i < cases.length - 1) const AutumnDivider(),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CaseRow extends StatelessWidget {
  final AutumnCase item;
  final VoidCallback onTap;

  const _CaseRow({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final kind = item.outputKind == null ? '' : ' · ${item.outputKind}';
    final subtitle = item.rows.isEmpty
        ? 'No entries yet'
        : '${item.rows.length} ${item.rows.length == 1 ? 'entry' : 'entries'}'
            '$kind';

    return InkWell(
      onTap: onTap,
      hoverColor: p.surfaceLight,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: autumnText(p, size: 15, letterSpacing: -0.15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: autumnText(
                      p,
                      size: 13,
                      letterSpacing: -0.13,
                      color: p.textDim,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            AutumnIcon(AutumnIcons.chevronRight, size: 16, color: p.textDim),
          ],
        ),
      ),
    );
  }
}
