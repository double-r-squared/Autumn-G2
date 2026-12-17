import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../hud/hud_text.dart';
import '../services/autumn/profile_schema.dart';
import '../theme/autumn_theme.dart';
import '../widgets/autumn_widgets.dart';
import '../widgets/glasses_card.dart';
import '../widgets/profile_headshot.dart';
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

  void _openDetail(BuildContext context, int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultDetailView(
          state: widget.state,
          index: index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final p = AutumnPalette.of(context);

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
                AutumnTextField(
                  controller: _prompt,
                  hint: 'What should Autumn research?',
                  minLines: 2,
                  maxLines: 4,
                  onChanged: state.setPrompt,
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.statusLine,
                        style: autumnText(
                          p,
                          size: 13,
                          letterSpacing: -0.13,
                          color: p.textDim,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    AutumnYellowButton(
                      label: state.busy ? 'Working...' : 'Go',
                      iconPath: AutumnIcons.go,
                      tone: state.busy
                          ? AutumnButtonTone.muted
                          : AutumnButtonTone.yellow,
                      onTap: state.busy
                          ? null
                          : () => state.run(_prompt.text),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (state.error != null)
            AutumnCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AutumnIcon(AutumnIcons.alert, size: 20, color: p.negative),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Could not run the task',
                          style: autumnText(
                            p,
                            size: 15,
                            letterSpacing: -0.15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          state.error!,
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
                ],
              ),
            ),
          AutumnSectionHeader(title: 'Results', count: state.rows.length),
          if (state.rows.isEmpty)
            const AutumnCard(
              child: AutumnEmptyState(
                iconPath: AutumnIcons.search,
                title: 'No results yet',
                description: 'Run a prompt to fill the glasses list.',
              ),
            )
          else
            for (final entry in state.rows.asMap().entries)
              Builder(
                builder: (context) {
                  final row = entry.value;
                  final profile = AutumnProfileSchema.tryParse(
                    row,
                    outputKind: state.outputKind,
                  );
                  return AutumnCard(
                    onTap: () => _openDetail(context, entry.key),
                    child: AutumnListItemContent(
                      leading: profile == null
                          ? null
                          : ProfileHeadshot(
                              imageUrl: profile.imageUrl,
                              initials: profile.initials,
                              size: 44,
                            ),
                      title: row.title,
                      subtitle: rowSubtitle(row),
                      trailingIconPath: AutumnIcons.chevronRight,
                      titleMaxLines: 1,
                    ),
                  );
                },
              ),
          GlassesCard(state: state),
        ],
      ),
    );
  }
}
