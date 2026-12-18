import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/saved_task.dart';
import '../theme/autumn_theme.dart';
import '../widgets/autumn_widgets.dart';

class TasksView extends StatelessWidget {
  final AppState state;

  const TasksView({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final tasks = state.tasks;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          AutumnYellowButton(
            label: 'New task',
            iconPath: AutumnIcons.newNote,
            expanded: true,
            onTap: state.createTask,
          ),
          if (tasks.isEmpty)
            const AutumnCard(
              child: AutumnEmptyState(
                iconPath: AutumnIcons.newNote,
                title: 'No tasks yet',
                description:
                    'Start a new task to keep a research thread and its results.',
              ),
            )
          else
            AutumnCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < tasks.length; i++) ...[
                    _TaskRow(
                      item: tasks[i],
                      onTap: () => state.openTask(tasks[i].id),
                    ),
                    if (i < tasks.length - 1) const AutumnDivider(),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  final SavedTask item;
  final VoidCallback onTap;

  const _TaskRow({required this.item, required this.onTap});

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
