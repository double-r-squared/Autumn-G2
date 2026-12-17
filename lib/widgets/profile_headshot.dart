import 'package:material_ui/material_ui.dart';

import '../theme/autumn_theme.dart';

class ProfileHeadshot extends StatelessWidget {
  final String? imageUrl;
  final String initials;
  final double size;
  final double radius;

  const ProfileHeadshot({
    super.key,
    this.imageUrl,
    required this.initials,
    this.size = 64,
    this.radius = 6,
  });

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surfaceLighter,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        initials,
        style: autumnText(
          p,
          size: size * 0.32,
          weight: FontWeight.w500,
          letterSpacing: 0,
          color: p.textDim,
        ),
      ),
    );
    final url = imageUrl?.trim() ?? '';
    if (url.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        Uri.base.resolve(url).toString(),
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : fallback,
      ),
    );
  }
}
