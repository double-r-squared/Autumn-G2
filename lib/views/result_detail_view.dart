import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/autumn/autumn_models.dart';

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

    return Scaffold(
      appBar: AppBar(title: Text(row?.title ?? 'Result')),
      body: row == null
          ? const Center(child: Text('This result is no longer available.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final field in row.columns)
                  Card(
                    child: ListTile(
                      title: Text(field.key),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SelectableText(_display(field.value)),
                          if (row.sources[field.value.sourceId] != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                row.sources[field.value.sourceId]!,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (row.sources.isNotEmpty)
                  Card(
                    child: Column(
                      children: [
                        const ListTile(title: Text('SOURCES')),
                        for (final source in row.sources.entries)
                          ListTile(
                            dense: true,
                            leading: Text(source.key),
                            title: Text(source.value),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () async {
                    await state.showOnGlasses(index);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Show on glasses'),
                ),
              ],
            ),
    );
  }

  String _display(AutumnCell cell) =>
      cell.value.isEmpty ? '(empty)' : cell.value;
}
