import 'dart:async';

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
          if (!state.useFixture && state.hasSavedApiKey)
            _LiveSyncRow(state: state),
          if (state.tasksError != null) _SyncErrorCard(state: state),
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

class _LiveSyncRow extends StatelessWidget {
  final AppState state;

  const _LiveSyncRow({required this.state});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              state.tasksLoading
                  ? 'Syncing tasks with Autumn...'
                  : 'Live Autumn account',
              style: autumnText(
                p,
                size: 12,
                letterSpacing: -0.12,
                color: p.textDim,
              ),
            ),
          ),
          InkWell(
            onTap: state.tasksLoading
                ? null
                : () => unawaited(state.refreshTasks()),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                'Refresh',
                style: autumnText(
                  p,
                  size: 12,
                  letterSpacing: -0.12,
                  color: state.tasksLoading ? p.textMuted : p.text,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncErrorCard extends StatelessWidget {
  final AppState state;

  const _SyncErrorCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return AutumnCard(
      onTap: () => unawaited(state.refreshTasks()),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AutumnIcon(AutumnIcons.alert, size: 18, color: p.negative),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Could not sync tasks',
                  style: autumnText(p, size: 14, letterSpacing: -0.14),
                ),
                const SizedBox(height: 3),
                Text(
                  state.tasksError!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: autumnText(
                    p,
                    size: 12,
                    letterSpacing: -0.12,
                    color: p.textDim,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'Retry',
              style: autumnText(p, size: 12, letterSpacing: -0.12),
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
    final count = item.resultCount;
    final subtitle = count == 0
        ? 'No entries yet'
        : '$count ${count == 1 ? 'entry' : 'entries'}$kind';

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
