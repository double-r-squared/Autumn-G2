import 'package:material_ui/material_ui.dart';

import '../app_state.dart';

class SettingsView extends StatefulWidget {
  final AppState state;

  const SettingsView({super.key, required this.state});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  late final TextEditingController _apiKey =
      TextEditingController(text: widget.state.apiKey);

  @override
  void dispose() {
    _apiKey.dispose();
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
                  'AUTUMN API',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _apiKey,
                  obscureText: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'API key',
                    hintText: 'autumn_...',
                  ),
                  onChanged: state.setApiKey,
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Use canned response'),
                  subtitle: const Text('Reads dev/autumn_response.json'),
                  value: state.useFixture,
                  onChanged: state.setUseFixture,
                ),
                DropdownButtonFormField<String>(
                  initialValue: state.version,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'Model tier',
                  ),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem(value: 'ranger', child: Text('ranger')),
                    DropdownMenuItem(value: 'scout', child: Text('scout')),
                    DropdownMenuItem(value: 'magpie', child: Text('magpie')),
                  ],
                  onChanged: (value) {
                    if (value != null) state.setVersion(value);
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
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
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              const ListTile(
                title: Text('DEV FIXTURE'),
                subtitle: Text(
                  'web/dev/autumn_response.json is gitignored and served '
                  'at /dev/autumn_response.json.',
                ),
              ),
              ListTile(
                title: const Text('Reload canned response'),
                trailing: const Icon(Icons.refresh),
                onTap: state.reloadFixture,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
