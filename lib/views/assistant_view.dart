import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../hud/hud_text.dart';
import 'result_detail_view.dart';

class AssistantView extends StatefulWidget {
  final AppState state;

  const AssistantView({super.key, required this.state});

  @override
  State<AssistantView> createState() => _AssistantViewState();
}

class _AssistantViewState extends State<AssistantView> {
  late final TextEditingController _prompt;

  @override
  void initState() {
    super.initState();
    _prompt = TextEditingController(text: widget.state.prompt);
  }

  @override
  void dispose() {
    _prompt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'ASK AUTUMN',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _prompt,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'What should Autumn research?',
                  ),
                  onChanged: state.setPrompt,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: Text(state.statusLine)),
                    const SizedBox(width: 12),
                    FilledButton(
                      onPressed:
                          state.busy ? null : () => state.run(_prompt.text),
                      child: Text(state.busy ? 'Working...' : 'Go'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (state.error != null) ...[
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: const Text('Could not run the task'),
              subtitle: Text(state.error!),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                title: const Text('RESULTS'),
                subtitle: Text('${state.rows.length} rows'),
                trailing: OutlinedButton(
                  onPressed: state.openHud,
                  child: const Text('Open HUD'),
                ),
              ),
              const Divider(height: 1),
              if (state.rows.isEmpty)
                const ListTile(
                  title: Text('No results yet'),
                  subtitle: Text('Run a prompt to fill the glasses list.'),
                )
              else
                ...state.rows.asMap().entries.map(
                  (entry) => Column(
                    children: [
                      ListTile(
                        title: Text(entry.value.title),
                        subtitle: Text(rowSubtitle(entry.value)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ResultDetailView(
                              state: state,
                              index: entry.key,
                            ),
                          ),
                        ),
                      ),
                      if (entry.key < state.rows.length - 1)
                        const Divider(height: 1),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            title: const Text('GLASSES'),
            subtitle: Text(
              'Bridge: ${state.bridge.name}\nLast input: ${state.lastInput}',
            ),
            isThreeLine: true,
            trailing: FilledButton.tonal(
              onPressed: state.hudOpen ? state.closeHud : state.openHud,
              child: Text(state.hudOpen ? 'Close HUD' : 'Open HUD'),
            ),
          ),
        ),
      ],
    );
  }
}
