import 'package:flutter_svg/flutter_svg.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/autumn_theme.dart';

class AutumnIcons {
  AutumnIcons._();

  static const String light = 'assets/icons/status-brightness.svg';
  static const String dark = 'assets/icons/status-undisturb.svg';
  static const String system = 'assets/icons/status-brightness-auto.svg';
  static const String settings = 'assets/icons/menu-gear.svg';
  static const String home = 'assets/icons/menu-home.svg';
  static const String newNote = 'assets/icons/edit-new.svg';
  static const String plus = 'assets/icons/edit-plus.svg';
  static const String arrowUp = 'assets/icons/guide-arrow-up.svg';
  static const String edit = 'assets/icons/edit-edit.svg';
  static const String go = 'assets/icons/guide-go.svg';
  static const String search = 'assets/icons/guide-search.svg';
  static const String back = 'assets/icons/guide-back.svg';
  static const String chevronLeft = 'assets/icons/guide-chevron-drill-back.svg';
  static const String chevronRight =
      'assets/icons/guide-chevron-small-drill-in.svg';
  static const String chevronUp = 'assets/icons/guide-chevron-drill-up.svg';
  static const String chevronDown = 'assets/icons/guide-chevron-drill-down.svg';
  static const String close = 'assets/icons/edit-cross.svg';
  static const String copy = 'assets/icons/edit-copy.svg';
  static const String glasses = 'assets/icons/status-glasses.svg';
  static const String alert = 'assets/icons/status-alert.svg';
  static const String check = 'assets/icons/status-checkmark.svg';
  static const String info = 'assets/icons/status-info.svg';
  static const String restore = 'assets/icons/edit-restore.svg';
}

class AutumnIcon extends StatelessWidget {
  final String path;
  final double size;
  final Color? color;

  const AutumnIcon(
    this.path, {
    super.key,
    this.size = 20,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return SvgPicture.asset(
      path,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color ?? p.text, BlendMode.srcIn),
      excludeFromSemantics: true,
    );
  }
}

class AutumnCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const AutumnCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final content = Padding(padding: padding, child: child);

    return FCard(
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: onTap == null
            ? content
            : InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(6),
                hoverColor: p.surfaceLight,
                splashColor: Colors.transparent,
                highlightColor: Colors.transparent,
                child: content,
              ),
      ),
    );
  }
}

enum AutumnButtonTone { yellow, muted, highlight, secondary }

class AutumnYellowButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final String? iconPath;
  final AutumnButtonTone tone;
  final bool expanded;
  final BorderRadius borderRadius;

  const AutumnYellowButton({
    super.key,
    required this.label,
    this.onTap,
    this.iconPath,
    this.tone = AutumnButtonTone.yellow,
    this.expanded = false,
    this.borderRadius = const BorderRadius.all(Radius.circular(6)),
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final (background, foreground, hover) = switch (tone) {
      AutumnButtonTone.yellow => (
          p.accentWarning,
          const Color(0xFF1A1A1A),
          p.accentWarning.withValues(alpha: 0.9),
        ),
      AutumnButtonTone.muted => (
          p.surfaceLight,
          p.textDim,
          p.surfaceLighter,
        ),
      AutumnButtonTone.highlight => (
          p.accent,
          p.textHighlight,
          p.accent.withValues(alpha: 0.9),
        ),
      AutumnButtonTone.secondary => (
          p.surfaceLight,
          p.textDim,
          p.surfaceLighter,
        ),
    };
    final enabled = onTap != null;

    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: background,
        borderRadius: borderRadius,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          hoverColor: hover,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (iconPath != null) ...[
                    AutumnIcon(iconPath!, size: 18, color: foreground),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    label,
                    style: autumnText(
                      p,
                      size: 15,
                      letterSpacing: -0.15,
                      color: foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AutumnIconButton extends StatelessWidget {
  final String iconPath;
  final String label;
  final VoidCallback? onTap;
  final double iconSize;
  final double size;
  final Color? color;

  const AutumnIconButton({
    super.key,
    required this.iconPath,
    required this.label,
    this.onTap,
    this.iconSize = 22,
    this.size = 36,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(6),
            hoverColor: p.surfaceLight,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: SizedBox(
              width: size,
              height: size,
              child: Center(
                child: AutumnIcon(iconPath, size: iconSize, color: color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AutumnSectionHeader extends StatelessWidget {
  final String title;
  final int? count;
  final Widget? trailing;

  const AutumnSectionHeader({
    super.key,
    required this.title,
    this.count,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Text(
            title,
            style: autumnText(p, size: 20, letterSpacing: -0.6),
          ),
          if (count != null) ...[
            const SizedBox(width: 8),
            Text(
              '$count',
              style: autumnText(p, size: 15, color: p.textDim),
            ),
          ],
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

class AutumnDivider extends StatelessWidget {
  const AutumnDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Divider(height: 1, thickness: 1, color: p.border);
  }
}

class AutumnEmptyState extends StatelessWidget {
  final String? iconPath;
  final String title;
  final String? description;

  const AutumnEmptyState({
    super.key,
    this.iconPath,
    required this.title,
    this.description,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconPath != null) ...[
            AutumnIcon(iconPath!, size: 28, color: p.textDim),
            const SizedBox(height: 16),
          ],
          Text(
            title,
            textAlign: TextAlign.center,
            style: autumnText(p, size: 17, letterSpacing: -0.17),
          ),
          if (description != null) ...[
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Text(
                description!,
                textAlign: TextAlign.center,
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
    );
  }
}

class AutumnStatusDot extends StatelessWidget {
  final bool connected;
  final Color? color;

  const AutumnStatusDot({super.key, required this.connected, this.color});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: color ?? (connected ? p.positive : p.negative),
        shape: BoxShape.circle,
      ),
    );
  }
}

class AutumnTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String? hint;
  final int? minLines;
  final int? maxLines;
  final bool obscureText;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmit;
  final BorderRadius borderRadius;

  const AutumnTextField({
    super.key,
    this.controller,
    this.hint,
    this.minLines,
    this.maxLines,
    this.obscureText = false,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmit,
    this.borderRadius = const BorderRadius.all(Radius.circular(6)),
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return FTextField(
      control: FTextFieldControl.managed(
        controller: controller,
        onChange: onChanged == null ? null : (value) => onChanged!(value.text),
      ),
      style: autumnInputStyle(p, borderRadius: borderRadius),
      hint: hint,
      minLines: minLines,
      maxLines: maxLines ?? (minLines != null && minLines! > 1 ? minLines : 1),
      obscureText: obscureText,
      enabled: enabled,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onSubmit: onSubmit,
    );
  }
}

class AutumnSegmentedOption<T> {
  final T value;
  final String label;

  const AutumnSegmentedOption(this.value, this.label);
}

class AutumnSegmentedControl<T> extends StatelessWidget {
  final List<AutumnSegmentedOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final double height;

  const AutumnSegmentedControl({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.height = 36,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Container(
      height: height,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: p.surfaceLighter,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: _Segment(
                  label: option.label,
                  selected: option.value == value,
                  onTap: () => onChanged(option.value),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? p.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(4),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          hoverColor: p.surfaceLight,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: autumnText(
                p,
                size: 15,
                letterSpacing: -0.15,
                color: selected ? p.text : p.textDim,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AutumnUsageBar extends StatelessWidget {
  final double? fraction;
  final Color? color;

  const AutumnUsageBar({super.key, this.fraction, this.color});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final raw = fraction ?? 0.0;
    final value = raw < 0 ? 0.0 : (raw > 1 ? 1.0 : raw);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 6,
        color: p.surfaceLighter,
        child: LayoutBuilder(
          builder: (context, constraints) => Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: constraints.maxWidth * value,
              height: 6,
              decoration: BoxDecoration(
                color: color ?? p.accent,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AutumnSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  const AutumnSwitch({super.key, required this.value, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return FSwitch(
      value: value,
      onChange: onChanged,
    );
  }
}

class AutumnSlider extends StatelessWidget {  final double value;
  final double min;
  final double max;
  final double step;
  final ValueChanged<double>? onChanged;

  const AutumnSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    this.step = 1,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final divisions = ((max - min) / step).round();
    final safeValue = value < min ? min : (value > max ? max : value);

    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: p.accent,
        inactiveTrackColor: p.surfaceLighter,
        thumbColor: p.textHighlight,
        overlayColor: Colors.transparent,
        disabledActiveTrackColor: p.surfaceLighter,
        disabledInactiveTrackColor: p.surfaceLighter,
        disabledThumbColor: p.textHighlight,
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 10,
          elevation: 1,
          pressedElevation: 1,
        ),
        trackShape: const RoundedRectSliderTrackShape(),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
        tickMarkShape: SliderTickMarkShape.noTickMark,
        showValueIndicator: ShowValueIndicator.never,
      ),
      child: SizedBox(
        height: 24,
        child: Slider(
          value: safeValue,
          min: min,
          max: max,
          divisions: divisions > 0 ? divisions : null,
          padding: EdgeInsets.zero,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class AutumnListItemContent extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? trailingIconPath;
  final Widget? leading;
  final int titleMaxLines;
  final int subtitleMaxLines;

  const AutumnListItemContent({
    super.key,
    required this.title,
    this.subtitle,
    this.trailingIconPath,
    this.leading,
    this.titleMaxLines = 2,
    this.subtitleMaxLines = 3,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final subtitleText = subtitle?.trim() ?? '';
    return Row(
      children: [
        if (leading != null) ...[
          leading!,
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: titleMaxLines,
                overflow: TextOverflow.ellipsis,
                style: autumnText(p, size: 17, letterSpacing: -0.17),
              ),
              if (subtitleText.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  subtitleText,
                  maxLines: subtitleMaxLines,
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
        if (trailingIconPath != null) ...[
          const SizedBox(width: 12),
          AutumnIcon(trailingIconPath!, size: 18, color: p.textDim),
        ],
      ],
    );
  }
}
