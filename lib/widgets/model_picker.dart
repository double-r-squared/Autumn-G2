import 'package:material_ui/material_ui.dart';

import '../services/autumn/autumn_model_tiers.dart';
import '../theme/autumn_theme.dart';
import 'autumn_widgets.dart';

class AutumnModelPicker extends StatefulWidget {
  final List<AutumnModelTier> tiers;
  final String selectedId;
  final ValueChanged<String> onSelected;
  final bool enabled;

  const AutumnModelPicker({
    super.key,
    required this.tiers,
    required this.selectedId,
    required this.onSelected,
    this.enabled = true,
  });

  @override
  State<AutumnModelPicker> createState() => _AutumnModelPickerState();
}

class _AutumnModelPickerState extends State<AutumnModelPicker> {
  final MenuController _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final selected = widget.tiers.firstWhere(
      (tier) => tier.id == widget.selectedId,
      orElse: () => widget.tiers.first,
    );
    final ordered = <AutumnModelTier>[
      selected,
      for (final tier in widget.tiers)
        if (tier.id != selected.id) tier,
    ];
    final optionWidth = _menuOptionWidth(p);

    return MenuAnchor(
      controller: _menu,
      consumeOutsideTap: true,
      alignmentOffset: const Offset(-6, 0),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(p.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: WidgetStatePropertyAll(p.overlay),
        elevation: const WidgetStatePropertyAll(8),
        side: WidgetStatePropertyAll(BorderSide(color: p.border)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(4)),
        minimumSize: const WidgetStatePropertyAll(Size(0, 0)),
      ),
      menuChildren: <Widget>[
        for (final tier in ordered)
          _ModelTierOption(
            tier: tier,
            selected: tier.id == selected.id,
            width: optionWidth,
            onTap: () {
              _menu.close();
              if (tier.id != selected.id) widget.onSelected(tier.id);
            },
          ),
      ],
      builder: (context, controller, child) {
        return _ModelStub(
          tier: selected,
          enabled: widget.enabled,
          open: controller.isOpen,
          onTap: widget.enabled
              ? () => controller.isOpen ? controller.close() : controller.open()
              : null,
        );
      },
    );
  }

  double _menuOptionWidth(AutumnPalette p) {
    var maxWidth = 0.0;
    for (final tier in widget.tiers) {
      final painter = TextPainter(
        text: TextSpan(
          text: tier.label,
          style: autumnText(p, size: 14, letterSpacing: -0.14),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      if (painter.width > maxWidth) maxWidth = painter.width;
    }
    return maxWidth + 24;
  }
}

class _ModelStub extends StatelessWidget {
  final AutumnModelTier tier;
  final bool enabled;
  final bool open;
  final VoidCallback? onTap;

  const _ModelStub({
    required this.tier,
    required this.enabled,
    required this.open,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    return Semantics(
      button: true,
      label: 'Model tier: ${tier.label}',
      child: Tooltip(
        message: 'Choose model tier',
        child: Material(
          color: open ? p.surfaceLight : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            hoverColor: p.surfaceLight,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tier.label,
                    style: autumnText(
                      p,
                      size: 14,
                      letterSpacing: -0.14,
                      color: enabled ? p.text : p.textDim,
                    ),
                  ),
                  const SizedBox(width: 2),
                  AutumnIcon(
                    AutumnIcons.chevronDown,
                    size: 14,
                    color: enabled ? p.textDim : p.textMuted,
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

class _ModelTierOption extends StatelessWidget {
  final AutumnModelTier tier;
  final bool selected;
  final double width;
  final VoidCallback onTap;

  const _ModelTierOption({
    required this.tier,
    required this.selected,
    required this.width,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final foreground = selected ? p.textHighlight : p.text;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: selected ? p.accent : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          hoverColor: selected
              ? p.accent.withValues(alpha: 0.9)
              : p.surfaceLight,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: SizedBox(
            width: width,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                tier.label,
                maxLines: 1,
                style: autumnText(
                  p,
                  size: 14,
                  letterSpacing: -0.14,
                  color: foreground,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
