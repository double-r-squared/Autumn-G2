import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'theme/autumn_theme.dart';
import 'views/case_view.dart';
import 'views/cases_view.dart';
import 'views/settings_view.dart';
import 'widgets/autumn_widgets.dart';

void main() {
  runApp(AutumnApp(state: AppState()));
}

class AutumnApp extends StatelessWidget {
  final AppState state;

  const AutumnApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AutumnThemePreference>(
      valueListenable: state.themeNotifier,
      builder: (context, preference, _) {
        final lightPalette = preference == AutumnThemePreference.autumn
            ? AutumnPalette.autumn
            : AutumnPalette.light;
        return MaterialApp(
          title: 'Autumn G2',
          debugShowCheckedModeBanner: false,
          theme: buildMaterialTheme(lightPalette),
          darkTheme: buildMaterialTheme(AutumnPalette.dark),
          themeMode: state.themeMode,
          builder: (context, child) {
            final palette = preference == AutumnThemePreference.autumn
                ? AutumnPalette.autumn
                : AutumnPalette.ofBrightness(Theme.of(context).brightness);
            return FTheme(
              data: buildForuiTheme(palette),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: AppShell(state: state),
        );
      },
    );
  }
}

class AppShell extends StatelessWidget {
  final AppState state;

  const AppShell({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final systemIsDark =
            MediaQuery.platformBrightnessOf(context) == Brightness.dark;
        final effectiveDark = switch (state.themePreference) {
          AutumnThemePreference.light => false,
          AutumnThemePreference.dark => true,
          AutumnThemePreference.autumn => false,
          AutumnThemePreference.system => systemIsDark,
        };
        final themeLabel =
            state.themePreference.label(systemIsDark: systemIsDark);

        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: Row(
                    children: [
                      AutumnIconButton(
                        iconPath: effectiveDark
                            ? AutumnIcons.dark
                            : AutumnIcons.light,
                        label: themeLabel,
                        iconSize: 20,
                        onTap: state.cycleTheme,
                      ),
                      const Spacer(),
                      if (state.tab == AppTab.settings)
                        AutumnIconButton(
                          iconPath: AutumnIcons.home,
                          label: 'Assistant',
                          onTap: () => state.setTab(AppTab.assistant),
                        )
                      else
                        AutumnIconButton(
                          iconPath: AutumnIcons.settings,
                          label: 'Settings',
                          onTap: () => state.setTab(AppTab.settings),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: switch (state.tab) {
                    AppTab.assistant => state.activeCase == null
                        ? CasesView(state: state)
                        : CaseView(
                            key: ValueKey(state.activeCaseId),
                            state: state,
                          ),
                    AppTab.settings => SettingsView(state: state),
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
