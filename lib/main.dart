import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'views/assistant_view.dart';
import 'views/settings_view.dart';

void main() {
  runApp(AutumnApp(state: AppState()));
}

class AutumnApp extends StatelessWidget {
  final AppState state;

  const AutumnApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Autumn G2',
      debugShowCheckedModeBanner: false,
      home: AppShell(state: state),
    );
  }
}

class AppShell extends StatelessWidget {
  final AppState state;

  const AppShell({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: AnimatedBuilder(
          animation: state,
          builder: (context, _) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Text(
                        'autumn',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const Spacer(),
                      SegmentedButton<AppTab>(
                        showSelectedIcon: false,
                        segments: const <ButtonSegment<AppTab>>[
                          ButtonSegment<AppTab>(
                            value: AppTab.assistant,
                            label: Text('Assistant'),
                          ),
                          ButtonSegment<AppTab>(
                            value: AppTab.settings,
                            label: Text('Settings'),
                          ),
                        ],
                        selected: <AppTab>{state.tab},
                        onSelectionChanged: (selection) =>
                            state.setTab(selection.first),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: switch (state.tab) {
                    AppTab.assistant => AssistantView(state: state),
                    AppTab.settings => SettingsView(state: state),
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
