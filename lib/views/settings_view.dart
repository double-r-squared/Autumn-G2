import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../models/hud_layout.dart';
import '../services/autumn/autumn_models.dart';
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
  final TextEditingController _apiKey = TextEditingController();

  @override
  void dispose() {
    _apiKey.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final p = AutumnPalette.of(context);
    final hasKey = state.hasSavedApiKey;
    final keyEmpty = _apiKey.text.trim().isEmpty;
    final connected = state.useFixture || hasKey;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: p.border, width: 1),
            ),
          ),
          child: Row(
            children: [
              AutumnIconButton(
                iconPath: AutumnIcons.chevronLeft,
                label: 'Tasks',
                iconSize: 18,
                onTap: () => state.setTab(AppTab.assistant),
              ),
              const SizedBox(width: 4),
              Text(
                'Settings',
                style: autumnText(p, size: 17, letterSpacing: -0.17),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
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
                    if (hasKey) ...[
                      const Spacer(),
                      Text(
                        'Plan',
                        style: autumnText(
                          p,
                          size: 13,
                          letterSpacing: -0.13,
                          color: p.textDim,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        state.credits?.plan ?? '—',
                        style: autumnText(p, size: 13, letterSpacing: -0.13),
                      ),
                    ],
                  ],
                ),
                if (hasKey)
                  _SavedApiKeyView(state: state)
                else ...[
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
                            onChanged: (_) => setState(() {}),
                            onSubmit: (_) => _saveKey(),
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
                          onTap: keyEmpty ? null : _saveKey,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'Used for live tasks and credit usage. Stored on this device.',
                    style: autumnText(
                      p,
                      size: 13,
                      letterSpacing: -0.13,
                      color: p.textDim,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: InkWell(
                      onTap: () => _openAutumnPlatform(context),
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Sign in or sign up for an API key',
                              style: autumnText(
                                p,
                                size: 13,
                                letterSpacing: -0.13,
                              ).copyWith(decoration: TextDecoration.underline),
                            ),
                            const SizedBox(width: 4),
                            AutumnIcon(
                              AutumnIcons.go,
                              size: 14,
                              color: p.textDim,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (state.useFixture) const _DevCreditsPlaceholder(),
                ],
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
                                'Loads the graph theory, doctoral tree, and people sample tasks from web/dev/.',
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
              ],
            ),
          ),
          GlassesCard(state: state),
          _LayoutCard(state: state),
          if (state.useFixture)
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
                          'Canned files in web/dev/ are gitignored and stripped '
                          'from release builds.',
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
          ),
        ),
      ],
    );
  }

  void _saveKey() {
    final key = _apiKey.text.trim();
    if (key.isEmpty) return;
    widget.state.saveApiKey(key);
    _apiKey.clear();
    FocusScope.of(context).unfocus();
    setState(() {});
  }
}

const String _autumnPlatformUrl = 'https://platform.autumn.ai';

Future<void> _openAutumnPlatform(BuildContext context) async {
  final uri = Uri.parse(_autumnPlatformUrl);
  var launched = false;
  try {
    launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
    if (!launched) {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  } on Object {
    launched = false;
  }
  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open $_autumnPlatformUrl')),
    );
  }
}

class _SavedApiKeyView extends StatelessWidget {
  final AppState state;

  const _SavedApiKeyView({required this.state});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final credits = state.credits;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        _DetailRow(
          label: 'Key',
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _maskKey(state.apiKey),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: autumnText(p, size: 13, letterSpacing: -0.13),
                ),
              ),
              _CopyKeyButton(keyText: state.apiKey),
              AutumnIconButton(
                iconPath: AutumnIcons.close,
                label: 'Remove key',
                size: 28,
                iconSize: 15,
                color: p.textDim,
                onTap: state.removeApiKey,
              ),
            ],
          ),
        ),
        _DetailRow(
          label: 'Credits',
          child: _CreditsMeter(
            text: _usageText(
              credits: credits,
              loading: state.creditsLoading,
              error: state.creditsError,
            ),
            fraction: credits?.remainingFraction,
            color: state.creditsError != null ? p.negative : p.text,
            detail: state.creditsError ?? _resetLabel(credits?.billingResetAt),
            loading: state.creditsLoading,
            onRefresh: state.creditsLoading ? null : state.refreshCredits,
          ),
        ),
      ],
    );
  }
}

class _CreditsMeter extends StatelessWidget {
  final String text;
  final double? fraction;
  final Color color;
  final String? detail;
  final bool loading;
  final VoidCallback? onRefresh;

  const _CreditsMeter({
    required this.text,
    required this.fraction,
    required this.color,
    required this.detail,
    required this.loading,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: autumnText(
                  p,
                  size: 13,
                  letterSpacing: -0.13,
                  color: color,
                ),
              ),
            ),
            AutumnIconButton(
              iconPath: AutumnIcons.restore,
              label: 'Refresh credits',
              size: 28,
              iconSize: 15,
              color: p.textDim,
              onTap: onRefresh,
            ),
          ],
        ),
        AutumnUsageBar(fraction: loading ? 0 : fraction),
        if (detail != null && !loading)
          Text(
            detail!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: autumnText(
              p,
              size: 11,
              letterSpacing: -0.11,
              color: p.textDim,
            ),
          ),
      ],
    );
  }
}

class _DevCreditsPlaceholder extends StatelessWidget {
  const _DevCreditsPlaceholder();

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          children: [
            Text(
              'Credits',
              style: autumnText(
                p,
                size: 13,
                letterSpacing: -0.13,
                color: p.textDim,
              ),
            ),
            const Spacer(),
            Text(
              'Dev mode',
              style: autumnText(
                p,
                size: 13,
                letterSpacing: -0.13,
                color: p.textDim,
              ),
            ),
          ],
        ),
        const AutumnUsageBar(fraction: 0),
        Text(
          'Add an API key to fetch remaining credits; canned responses do not use credits.',
          style: autumnText(
            p,
            size: 11,
            letterSpacing: -0.11,
            color: p.textDim,
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final Widget child;

  const _DetailRow({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 52,
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              label,
              style: autumnText(
                p,
                size: 13,
                letterSpacing: -0.13,
                color: p.textDim,
              ),
            ),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

class _CopyKeyButton extends StatefulWidget {
  final String keyText;

  const _CopyKeyButton({required this.keyText});

  @override
  State<_CopyKeyButton> createState() => _CopyKeyButtonState();
}

class _CopyKeyButtonState extends State<_CopyKeyButton> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return AutumnIconButton(
      iconPath: _copied ? AutumnIcons.check : AutumnIcons.copy,
      label: _copied ? 'Copied' : 'Copy key',
      size: 28,
      iconSize: 15,
      color: _copied ? p.positive : p.textDim,
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: widget.keyText));
        if (!mounted) return;
        setState(() => _copied = true);
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        if (mounted) setState(() => _copied = false);
      },
    );
  }
}

class _LayoutCard extends StatefulWidget {
  final AppState state;

  const _LayoutCard({required this.state});

  @override
  State<_LayoutCard> createState() => _LayoutCardState();
}

class _LayoutCardState extends State<_LayoutCard> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final state = widget.state;

    return AutumnCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Glasses layout',
                style: autumnText(p, size: 17, letterSpacing: -0.17),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: 'Menu width sets the left column and resizes the '
                    'preview. Preview chars caps right pane text. Changes push '
                    'to the glasses automatically.',
                child: AutumnIcon(
                  AutumnIcons.info,
                  size: 14,
                  color: p.textDim,
                ),
              ),
              const Spacer(),
              AutumnIconButton(
                iconPath: _expanded
                    ? AutumnIcons.chevronUp
                    : AutumnIcons.chevronDown,
                label: _expanded ? 'Collapse' : 'Expand',
                size: 28,
                iconSize: 18,
                color: p.text,
                onTap: () => setState(() => _expanded = !_expanded),
              ),
            ],
          ),
          if (_expanded) ...[
            const SizedBox(height: 12),
            _SliderRow(
              label: 'Menu width',
              valueText: '${state.navWidth} px',
              value: state.navWidth.toDouble(),
              min: HudLayoutConfig.minNavWidth.toDouble(),
              max: HudLayoutConfig.maxNavWidth.toDouble(),
              step: HudLayoutConfig.navWidthStep.toDouble(),
              onChanged: (value) => state.setNavWidth(value.round()),
            ),
            const SizedBox(height: 12),
            _SliderRow(
              label: 'Preview chars',
              valueText: '${state.previewChars}',
              value: state.previewChars.toDouble(),
              min: HudLayoutConfig.minPreviewChars.toDouble(),
              max: HudLayoutConfig.maxPreviewChars.toDouble(),
              step: HudLayoutConfig.previewCharsStep.toDouble(),
              onChanged: (value) => state.setPreviewChars(value.round()),
            ),
          ],
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final double step;
  final ValueChanged<double> onChanged;

  const _SliderRow({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              label,
              style: autumnText(
                p,
                size: 13,
                letterSpacing: -0.13,
                color: p.textDim,
              ),
            ),
            const Spacer(),
            Text(
              valueText,
              style: autumnText(
                p,
                size: 13,
                letterSpacing: -0.13,
                color: p.textDim,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AutumnSlider(
          value: value,
          min: min,
          max: max,
          step: step,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

String _maskKey(String key) {
  if (key.isEmpty) return '';
  if (key.length <= 8) return '•' * key.length;
  return '••••${key.substring(key.length - 4)}';
}

String _usageText({
  required AutumnCredits? credits,
  required bool loading,
  required String? error,
}) {
  if (loading) return 'Loading...';
  if (error != null) return 'Unavailable';
  if (credits == null) return '—';
  if (credits.unlimited) return 'Unlimited credits';
  final remaining = credits.resolvedRemaining;
  final total = credits.resolvedTotal;
  if (remaining != null && total != null) {
    return '${_formatInt(remaining)} of ${_formatInt(total)} credits left';
  }
  if (remaining != null) return '${_formatInt(remaining)} credits left';
  if (total != null) return '${_formatInt(total)} credits';
  if (credits.creditsUsed != null) {
    return '${_formatInt(credits.creditsUsed!)} credits used';
  }
  return credits.hasUsage ? '—' : 'No credit data';
}

String? _resetLabel(DateTime? value) {
  if (value == null) return null;
  String two(int number) => number.toString().padLeft(2, '0');
  return 'Resets ${value.year}-${two(value.month)}-${two(value.day)}';
}

String _formatInt(int value) => value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
