import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../theme/autumn_theme.dart';
import '../widgets/autumn_widgets.dart';
import '../widgets/glasses_card.dart';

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
    final p = AutumnPalette.of(context);
    final keyEmpty = _apiKey.text.trim().isEmpty;
    final connected = state.useFixture || state.apiKey.trim().isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          AutumnCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Row(
                  children: [
                    AutumnStatusDot(connected: connected),
                    const SizedBox(width: 8),
                    Text(
                      'Autumn API',
                      style: autumnText(p, size: 17, letterSpacing: -0.17),
                    ),
                  ],
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Row(
                    children: [
                      Expanded(
                        child: AutumnTextField(
                          controller: _apiKey,
                          hint: 'autumn_...',
                          obscureText: true,
                          borderRadius: const BorderRadius.horizontal(
                            left: Radius.circular(6),
                          ),
                          onChanged: (value) {
                            state.setApiKey(value);
                            setState(() {});
                          },
                        ),
                      ),
                      AutumnYellowButton(
                        label: 'Save',
                        tone: keyEmpty
                            ? AutumnButtonTone.muted
                            : AutumnButtonTone.yellow,
                        borderRadius: const BorderRadius.horizontal(
                          right: Radius.circular(6),
                        ),
                        onTap: keyEmpty
                            ? null
                            : () {
                                state.setApiKey(_apiKey.text);
                                FocusScope.of(context).unfocus();
                              },
                      ),
                    ],
                  ),
                ),
                Text(
                  'Used for live tasks when the canned response is off.',
                  style: autumnText(
                    p,
                    size: 13,
                    letterSpacing: -0.13,
                    color: p.textDim,
                  ),
                ),
                const AutumnDivider(),
                InkWell(
                  onTap: () => state.setUseFixture(!state.useFixture),
                  borderRadius: BorderRadius.circular(6),
                  hoverColor: p.surfaceLight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Use canned response',
                                style: autumnText(
                                  p,
                                  size: 15,
                                  letterSpacing: -0.15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Reads dev/autumn_response.json',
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
                        AutumnSwitch(
                          value: state.useFixture,
                          onChanged: state.setUseFixture,
                        ),
                      ],
                    ),
                  ),
                ),
                const AutumnDivider(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    Text(
                      'Model tier',
                      style: autumnText(
                        p,
                        size: 13,
                        letterSpacing: -0.13,
                        color: p.textDim,
                      ),
                    ),
                    AutumnSegmentedControl<String>(
                      options: const [
                        AutumnSegmentedOption('ranger', 'Ranger'),
                        AutumnSegmentedOption('scout', 'Scout'),
                        AutumnSegmentedOption('magpie', 'Magpie'),
                      ],
                      value: state.version,
                      onChanged: state.setVersion,
                    ),
                  ],
                ),
              ],
            ),
          ),
          GlassesCard(state: state),
          AutumnCard(
            onTap: state.reloadFixture,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Reload canned response',
                        style: autumnText(
                          p,
                          size: 15,
                          letterSpacing: -0.15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'web/dev/autumn_response.json is gitignored and '
                        'served at /dev/autumn_response.json.',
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
                AutumnIcon(AutumnIcons.restore, size: 18, color: p.textDim),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
