import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../hud/hud_text.dart';
import '../models/autumn_case.dart';
import '../services/autumn/autumn_models.dart';
import '../services/autumn/profile_schema.dart';
import '../theme/autumn_theme.dart';
import '../widgets/autumn_widgets.dart';
import '../widgets/profile_headshot.dart';
import 'result_detail_view.dart';

const int _cardEntryThreshold = 2;

class CaseView extends StatefulWidget {
  final AppState state;

  const CaseView({super.key, required this.state});

  @override
  State<CaseView> createState() => _CaseViewState();
}

class _CaseViewState extends State<CaseView> {
  final TextEditingController _draft = TextEditingController();

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _send() {
    final text = _draft.text.trim();
    if (text.isEmpty || widget.state.busy) return;
    _draft.clear();
    setState(() {});
    unawaited(widget.state.run(text));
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

  Future<void> _rename(BuildContext context, AutumnCase item) async {
    final controller = TextEditingController(text: item.title);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final p = AutumnPalette.of(dialogContext);
        return Dialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(
                  'Rename case',
                  style: autumnText(p, size: 17, letterSpacing: -0.17),
                ),
                AutumnTextField(
                  controller: controller,
                  hint: 'Case name',
                  onSubmit: (value) => Navigator.of(dialogContext).pop(value),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: Text(
                        'Cancel',
                        style: autumnText(
                          p,
                          size: 15,
                          letterSpacing: -0.15,
                          color: p.textDim,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AutumnYellowButton(
                      label: 'Save',
                      onTap: () =>
                          Navigator.of(dialogContext).pop(controller.text),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    unawaited(
      Future<void>.delayed(
        const Duration(milliseconds: 400),
        controller.dispose,
      ),
    );
    if (result != null) widget.state.renameCase(result);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final item = state.activeCase;
    if (item == null) return const SizedBox.shrink();
    final p = AutumnPalette.of(context);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: p.border, width: 1),
            ),
          ),
          child: Row(
            children: [
              AutumnIconButton(
                iconPath: AutumnIcons.chevronLeft,
                label: 'Cases',
                iconSize: 18,
                onTap: state.closeCase,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: autumnText(p, size: 17, letterSpacing: -0.17),
                ),
              ),
              AutumnIconButton(
                iconPath: AutumnIcons.edit,
                label: 'Rename case',
                size: 32,
                iconSize: 18,
                color: p.textDim,
                onTap: () => _rename(context, item),
              ),
            ],
          ),
        ),
        Expanded(child: _buildBody(context, state, item, p)),
        if (state.useFixture || state.hasSavedApiKey)
          _buildComposer(context, state, p)
        else
          _buildKeyRequiredNotice(p),
      ],
    );
  }

  Widget _buildKeyRequiredNotice(AutumnPalette p) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(
          top: BorderSide(color: p.border, width: 1),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Text(
        'Add an Autumn API key in Settings to run live tasks.',
        textAlign: TextAlign.center,
        style: autumnText(
          p,
          size: 13,
          letterSpacing: -0.13,
          color: p.textDim,
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppState state,
    AutumnCase item,
    AutumnPalette p,
  ) {
    final rows = item.rows;
    final children = <Widget>[];
    if (item.error != null) {
      children.add(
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
                      style: autumnText(p, size: 15, letterSpacing: -0.15),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      item.error!,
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
      );
      children.add(const SizedBox(height: 12));
    }

    if (rows.isEmpty) {
      children.add(
        const AutumnCard(
          child: AutumnEmptyState(
            iconPath: AutumnIcons.search,
            title: 'No entries yet',
            description: 'Ask a question below to start this case.',
          ),
        ),
      );
    } else if (rows.length <= _cardEntryThreshold) {
      children.addAll(<Widget>[
        for (var i = 0; i < rows.length; i++) ...[
          _EntryCard(
            row: rows[i],
            outputKind: item.outputKind,
            onTap: () => _openDetail(context, i),
          ),
          if (i < rows.length - 1) const SizedBox(height: 12),
        ],
      ]);
    } else {
      children.add(
        AutumnCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                _DenseEntryRow(
                  row: rows[i],
                  outputKind: item.outputKind,
                  onTap: () => _openDetail(context, i),
                ),
                if (i < rows.length - 1) const AutumnDivider(),
              ],
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      children: children,
    );
  }

  Widget _buildComposer(
    BuildContext context,
    AppState state,
    AutumnPalette p,
  ) {
    final canSend = !state.busy && _draft.text.trim().isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(
          top: BorderSide(color: p.border, width: 1),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.busy)
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 6),
              child: Text(
                state.statusLine,
                style: autumnText(
                  p,
                  size: 11,
                  letterSpacing: -0.11,
                  color: p.textDim,
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: AutumnTextField(
                  controller: _draft,
                  hint: 'Message Autumn...',
                  minLines: 1,
                  maxLines: 4,
                  borderRadius: BorderRadius.circular(18),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              _SendButton(enabled: canSend, onTap: canSend ? _send : null),
            ],
          ),
        ],
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback? onTap;

  const _SendButton({required this.enabled, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final background = enabled ? p.accentWarning : p.surfaceLight;
    final foreground = enabled ? const Color(0xFF1A1A1A) : p.textDim;

    return Tooltip(
      message: 'Send',
      child: Material(
        color: background,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: enabled ? onTap : null,
          customBorder: const CircleBorder(),
          hoverColor: enabled
              ? Color.lerp(p.accentWarning, Colors.black, 0.08)
              : null,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: AutumnIcon(
                AutumnIcons.go,
                size: 20,
                color: foreground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  final AutumnRow row;
  final String? outputKind;
  final VoidCallback onTap;

  const _EntryCard({
    required this.row,
    required this.outputKind,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final profile = AutumnProfileSchema.tryParse(row, outputKind: outputKind);
    if (profile != null) {
      return AutumnCard(
        onTap: onTap,
        child: AutumnListItemContent(
          leading: ProfileHeadshot(
            imageUrl: profile.imageUrl,
            initials: profile.initials,
            size: 44,
          ),
          title: profile.name,
          subtitle: _profileSubtitle(profile),
          trailingIconPath: AutumnIcons.chevronRight,
          titleMaxLines: 1,
          subtitleMaxLines: 2,
        ),
      );
    }

    final company = _CompanySummary.fromRow(row);
    return AutumnCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  company.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: autumnText(p, size: 17, letterSpacing: -0.17),
                ),
              ),
              if (company.location.isNotEmpty) ...[
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 118),
                  child: Text(
                    company.location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: autumnText(
                      p,
                      size: 13,
                      letterSpacing: -0.13,
                      color: p.textDim,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (company.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              company.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: autumnText(
                p,
                size: 13,
                letterSpacing: -0.13,
                color: p.textDim,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DenseEntryRow extends StatelessWidget {
  final AutumnRow row;
  final String? outputKind;
  final VoidCallback onTap;

  const _DenseEntryRow({
    required this.row,
    required this.outputKind,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final profile = AutumnProfileSchema.tryParse(row, outputKind: outputKind);
    if (profile != null) {
      return InkWell(
        onTap: onTap,
        hoverColor: p.surfaceLight,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              ProfileHeadshot(
                imageUrl: profile.imageUrl,
                initials: profile.initials,
                size: 32,
                radius: 4,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: autumnText(p, size: 15, letterSpacing: -0.15),
                    ),
                    if (profile.headline != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        profile.headline!,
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
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AutumnIcon(AutumnIcons.chevronRight, size: 16, color: p.textDim),
            ],
          ),
        ),
      );
    }

    final company = _CompanySummary.fromRow(row);
    return InkWell(
      onTap: onTap,
      hoverColor: p.surfaceLight,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    company.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: autumnText(p, size: 15, letterSpacing: -0.15),
                  ),
                  if (company.description.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      company.description,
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
                ],
              ),
            ),
            if (company.location.isNotEmpty) ...[
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 118),
                child: Text(
                  company.location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: autumnText(
                    p,
                    size: 13,
                    letterSpacing: -0.13,
                    color: p.textDim,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CompanySummary {
  final String title;
  final String location;
  final String description;

  const _CompanySummary({
    required this.title,
    required this.location,
    required this.description,
  });

  factory _CompanySummary.fromRow(AutumnRow row) {
    String? lookup(List<String> keys) {
      for (final key in keys) {
        final normalized = _normalize(key);
        for (final entry in row.fields.entries) {
          if (_normalize(entry.key) == normalized) {
            final value = entry.value.value.trim();
            if (value.isNotEmpty) return value;
          }
        }
      }
      return null;
    }

    return _CompanySummary(
      title: row.title,
      location: lookup(const <String>[
        'location',
        'headquarters',
        'hq',
        'based_in',
        'city',
      ]) ??
          '',
      description: lookup(const <String>[
        'description',
        'summary',
        'about',
        'product',
      ]) ??
          rowSubtitle(row),
    );
  }
}

String _profileSubtitle(AutumnProfile profile) {
  final parts = <String>[
    if (profile.headline != null) profile.headline!,
    if (profile.location != null) profile.location!,
  ];
  return parts.join('  ·  ');
}

String _normalize(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
