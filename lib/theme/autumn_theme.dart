import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

enum AutumnThemePreference {
  light,
  dark,
  autumn,
  system;

  AutumnThemePreference get next => switch (this) {
    AutumnThemePreference.light => AutumnThemePreference.dark,
    AutumnThemePreference.dark => AutumnThemePreference.autumn,
    AutumnThemePreference.autumn => AutumnThemePreference.system,
    AutumnThemePreference.system => AutumnThemePreference.light,
  };

  String label({required bool systemIsDark}) => switch (this) {
    AutumnThemePreference.light => 'Theme: Light',
    AutumnThemePreference.dark => 'Theme: Dark',
    AutumnThemePreference.autumn => 'Theme: Autumn',
    AutumnThemePreference.system =>
      'Theme: System (${systemIsDark ? 'Dark' : 'Light'})',
  };
}

class AutumnPalette extends ThemeExtension<AutumnPalette> {
  final Brightness brightness;
  final Color bg;
  final Color surface;
  final Color surfaceLight;
  final Color surfaceLighter;
  final Color text;
  final Color textDim;
  final Color textMuted;
  final Color textHighlight;
  final Color border;
  final Color borderLight;
  final Color accent;
  final Color accentAlpha;
  final Color accentWarning;
  final Color positive;
  final Color negative;
  final Color inputBg;
  final Color overlay;

  const AutumnPalette({
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.surfaceLight,
    required this.surfaceLighter,
    required this.text,
    required this.textDim,
    required this.textMuted,
    required this.textHighlight,
    required this.border,
    required this.borderLight,
    required this.accent,
    required this.accentAlpha,
    required this.accentWarning,
    required this.positive,
    required this.negative,
    required this.inputBg,
    required this.overlay,
  });

  static const light = AutumnPalette(
    brightness: Brightness.light,
    bg: Color(0xFFEEEEEE),
    surface: Color(0xFFFFFFFF),
    surfaceLight: Color(0xFFF6F6F6),
    surfaceLighter: Color(0xFFE4E4E4),
    text: Color(0xFF232323),
    textDim: Color(0xFF7B7B7B),
    textMuted: Color(0xFF7B7B7B),
    textHighlight: Color(0xFFFFFFFF),
    border: Color(0xFFE4E4E4),
    borderLight: Color(0xFFEEEEEE),
    accent: Color(0xFF232323),
    accentAlpha: Color(0x14232323),
    accentWarning: Color(0xFFFEF991),
    positive: Color(0xFF4BB956),
    negative: Color(0xFFFF453A),
    inputBg: Color(0x14232323),
    overlay: Color(0x80000000),
  );

  static const dark = AutumnPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF0C0A07),
    surface: Color(0xFF161310),
    surfaceLight: Color(0xFF201C17),
    surfaceLighter: Color(0xFF2C2620),
    text: Color(0xFFF0EBE3),
    textDim: Color(0xFF8A7F72),
    textMuted: Color(0xFF5C5347),
    textHighlight: Color(0xFF0C0A07),
    border: Color(0xFF28221A),
    borderLight: Color(0xFF3A3228),
    accent: Color(0xFFFFFFFF),
    accentAlpha: Color(0x1FFFFFFF),
    accentWarning: Color(0xFFFEF991),
    positive: Color(0xFF26A69A),
    negative: Color(0xFFEF5350),
    inputBg: Color(0x14FFFFFF),
    overlay: Color(0x99000000),
  );

  /// Warm light palette sampled from autumn.ai's site tokens (cream surfaces,
  /// espresso primary, muted stone text, autumn-orange accent highlight).
  static const autumn = AutumnPalette(
    brightness: Brightness.light,
    bg: Color(0xFFF4F1EC),
    surface: Color(0xFFFDFCFC),
    surfaceLight: Color(0xFFF0EEEB),
    surfaceLighter: Color(0xFFEAE6E1),
    text: Color(0xFF100F0F),
    textDim: Color(0xFF7A726C),
    textMuted: Color(0xFF9B938C),
    textHighlight: Color(0xFFF8F8F7),
    border: Color(0xFFDCD5CE),
    borderLight: Color(0xFFECE9E4),
    accent: Color(0xFF2E2219),
    accentAlpha: Color(0x142E2219),
    accentWarning: Color(0xFFD86B23),
    positive: Color(0xFF4BB956),
    negative: Color(0xFFD14B45),
    inputBg: Color(0x0F2E2219),
    overlay: Color(0x80000000),
  );

  static AutumnPalette ofBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  static AutumnPalette of(BuildContext context) =>
      Theme.of(context).extension<AutumnPalette>() ??
      ofBrightness(Theme.of(context).brightness);

  @override
  AutumnPalette copyWith({
    Brightness? brightness,
    Color? bg,
    Color? surface,
    Color? surfaceLight,
    Color? surfaceLighter,
    Color? text,
    Color? textDim,
    Color? textMuted,
    Color? textHighlight,
    Color? border,
    Color? borderLight,
    Color? accent,
    Color? accentAlpha,
    Color? accentWarning,
    Color? positive,
    Color? negative,
    Color? inputBg,
    Color? overlay,
  }) {
    return AutumnPalette(
      brightness: brightness ?? this.brightness,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceLight: surfaceLight ?? this.surfaceLight,
      surfaceLighter: surfaceLighter ?? this.surfaceLighter,
      text: text ?? this.text,
      textDim: textDim ?? this.textDim,
      textMuted: textMuted ?? this.textMuted,
      textHighlight: textHighlight ?? this.textHighlight,
      border: border ?? this.border,
      borderLight: borderLight ?? this.borderLight,
      accent: accent ?? this.accent,
      accentAlpha: accentAlpha ?? this.accentAlpha,
      accentWarning: accentWarning ?? this.accentWarning,
      positive: positive ?? this.positive,
      negative: negative ?? this.negative,
      inputBg: inputBg ?? this.inputBg,
      overlay: overlay ?? this.overlay,
    );
  }

  @override
  AutumnPalette lerp(ThemeExtension<AutumnPalette>? other, double t) {
    if (other is! AutumnPalette) return this;
    return AutumnPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceLight: Color.lerp(surfaceLight, other.surfaceLight, t)!,
      surfaceLighter: Color.lerp(surfaceLighter, other.surfaceLighter, t)!,
      text: Color.lerp(text, other.text, t)!,
      textDim: Color.lerp(textDim, other.textDim, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      textHighlight: Color.lerp(textHighlight, other.textHighlight, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderLight: Color.lerp(borderLight, other.borderLight, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentAlpha: Color.lerp(accentAlpha, other.accentAlpha, t)!,
      accentWarning: Color.lerp(accentWarning, other.accentWarning, t)!,
      positive: Color.lerp(positive, other.positive, t)!,
      negative: Color.lerp(negative, other.negative, t)!,
      inputBg: Color.lerp(inputBg, other.inputBg, t)!,
      overlay: Color.lerp(overlay, other.overlay, t)!,
    );
  }
}

const String autumnFont = 'packages/forui/Inter';

TextStyle autumnText(
  AutumnPalette palette, {
  double size = 15,
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
  double? letterSpacing,
}) {
  return TextStyle(
    fontFamily: autumnFont,
    fontSize: size,
    fontWeight: weight,
    letterSpacing: letterSpacing ?? -(size * 0.01),
    color: color ?? palette.text,
    height: height ?? 1.25,
  );
}

ThemeData buildMaterialTheme(AutumnPalette p) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: p.accent,
        brightness: p.brightness,
      ).copyWith(
        primary: p.accent,
        onPrimary: p.textHighlight,
        secondary: p.surfaceLight,
        onSecondary: p.text,
        surface: p.surface,
        onSurface: p.text,
        error: p.negative,
        onError: p.textHighlight,
        outline: p.border,
        outlineVariant: p.borderLight,
        surfaceContainerHighest: p.surfaceLight,
        surfaceContainerHigh: p.surface,
        surfaceContainer: p.surface,
        surfaceContainerLow: p.surfaceLight,
        surfaceContainerLowest: p.bg,
      );

  final textTheme = TextTheme(
    headlineSmall: autumnText(p, size: 24, letterSpacing: -0.72),
    titleLarge: autumnText(p, size: 20, letterSpacing: -0.6),
    titleMedium: autumnText(p, size: 17, letterSpacing: -0.17),
    titleSmall: autumnText(p, size: 15, letterSpacing: -0.15),
    bodyLarge: autumnText(p, size: 15, weight: FontWeight.w300),
    bodyMedium: autumnText(p, size: 13, weight: FontWeight.w400),
    bodySmall: autumnText(
      p,
      size: 13,
      weight: FontWeight.w300,
      color: p.textDim,
    ),
    labelLarge: autumnText(p, size: 15, letterSpacing: -0.15),
    labelMedium: autumnText(p, size: 13, letterSpacing: -0.13),
    labelSmall: autumnText(
      p,
      size: 11,
      letterSpacing: -0.11,
      color: p.textDim,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    fontFamily: autumnFont,
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    colorScheme: scheme,
    textTheme: textTheme,
    dividerColor: p.border,
    iconTheme: IconThemeData(color: p.text, size: 20),
    splashFactory: NoSplash.splashFactory,
    hoverColor: p.surfaceLight,
    extensions: <ThemeExtension<dynamic>>[p],
  );
}

FTypeface _autumnTypeface(AutumnPalette p) {
  TextStyle style(double size, {FontWeight weight = FontWeight.w400}) {
    final large = size >= 20;
    return autumnText(
      p,
      size: size,
      weight: weight,
      height: 1.25,
      letterSpacing: -(size * (large ? 0.03 : 0.01)),
    );
  }

  return FTypeface(
    fontFamily: autumnFont,
    xs3: style(10),
    xs2: style(11),
    xs: style(13),
    sm: style(15),
    md: style(17),
    lg: style(20),
    xl: style(24),
    xl2: style(30),
    xl3: style(36),
    xl4: style(48),
    xl5: style(60),
    xl6: style(72),
    xl7: style(96),
    xl8: style(108),
  );
}

FTextFieldStyleDelta autumnInputStyle(
  AutumnPalette p, {
  BorderRadius borderRadius = const BorderRadius.all(Radius.circular(6)),
}) {
  final content = TextStyleDelta.delta(
    color: p.text,
    fontSize: 17,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.17,
  );
  final hint = TextStyleDelta.delta(
    color: p.textDim,
    fontSize: 17,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.17,
  );
  return FTextFieldStyleDelta.delta(
    color: FVariantsValueDelta.delta([
      FVariantValueDeltaOperation<
        FTextFieldVariantConstraint,
        FTextFieldVariant,
        Color?,
        Delta
      >.all(p.inputBg),
    ]),
    border: FVariantsValueDelta.delta([
      FVariantValueDeltaOperation<
        FTextFieldVariantConstraint,
        FTextFieldVariant,
        InputBorder,
        Delta
      >.all(
        OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: borderRadius,
        ),
      ),
    ]),
    constraints: const BoxConstraints(minHeight: 36),
    contentPadding: EdgeInsetsGeometryDelta.value(
      const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
    ),
    contentTextStyle: FVariantsDelta.delta([
      FVariantOperation<
        FTextFieldVariantConstraint,
        FTextFieldVariant,
        TextStyle,
        TextStyleDelta
      >.all(content),
    ]),
    hintTextStyle: FVariantsDelta.delta([
      FVariantOperation<
        FTextFieldVariantConstraint,
        FTextFieldVariant,
        TextStyle,
        TextStyleDelta
      >.all(hint),
    ]),
    cursorColor: p.text,
  );
}

FThemeData buildForuiTheme(AutumnPalette p) {
  final baseColors = p.brightness == Brightness.dark
      ? FColors.neutralDark
      : FColors.neutralLight;
  final colors = baseColors.copyWith(
    brightness: p.brightness,
    barrier: p.overlay,
    background: p.bg,
    foreground: p.text,
    primary: p.accent,
    primaryForeground: p.textHighlight,
    secondary: p.surfaceLight,
    secondaryForeground: p.text,
    muted: p.surfaceLight,
    mutedForeground: p.textDim,
    destructive: p.negative,
    destructiveForeground: p.textHighlight,
    error: p.negative,
    errorForeground: p.textHighlight,
    card: p.surface,
    border: p.border,
  );

  final typeface = _autumnTypeface(p);
  final typography = FTypography(display: typeface, body: typeface);
  final baseStyle = FStyle.inherit(
    colors: colors,
    typography: typography,
    touch: false,
  );
  final style = baseStyle.copyWith(
    borderRadius: const FBorderRadius(
      xs2: BorderRadius.all(Radius.circular(4)),
      xs: BorderRadius.all(Radius.circular(6)),
      sm: BorderRadius.all(Radius.circular(6)),
      md: BorderRadius.all(Radius.circular(6)),
      lg: BorderRadius.all(Radius.circular(8)),
      xl: BorderRadius.all(Radius.circular(10)),
      xl2: BorderRadius.all(Radius.circular(12)),
      xl3: BorderRadius.all(Radius.circular(14)),
      pill: BorderRadius.all(Radius.circular(100)),
    ),
    pagePadding: EdgeInsetsDelta.value(EdgeInsets.zero),
    shadow: <BoxShadow>[
      BoxShadow(
        color: Colors.black.withValues(
          alpha: p.brightness == Brightness.light ? 0.08 : 0.35,
        ),
        blurRadius: 6,
        offset: const Offset(0, 2),
      ),
    ],
  );

  final switchStyle = FSwitchStyle.inherit(colors: colors, style: style)
      .copyWith(
        trackColor: FVariants<FSwitchVariantConstraint, FSwitchVariant, Color, Delta>(
          p.surfaceLighter,
          variants: {
            [FSwitchVariant.selected]: p.accent,
          },
        ),
        thumbColor: FVariants<FSwitchVariantConstraint, FSwitchVariant, Color, Delta>(
          Colors.white,
          variants: {
            [FSwitchVariant.selected]:
                p.brightness == Brightness.dark ? p.textHighlight : Colors.white,
          },
        ),
      );

  final cardDecoration = BoxDecoration(
    color: p.surface,
    borderRadius: BorderRadius.circular(6),
  );

  return FThemeData(
    colors: colors,
    touch: false,
    debugLabel: 'Autumn ${p.brightness.name}',
    typography: typography,
    style: style,
    cardStyle: FCardStyle(
      decoration: cardDecoration,
      titleTextStyle: autumnText(p, size: 17, letterSpacing: -0.17),
      subtitleTextStyle: autumnText(
        p,
        size: 13,
        weight: FontWeight.w300,
        color: p.textDim,
      ),
      padding: const EdgeInsets.all(16),
    ),
    switchStyle: switchStyle,
    extensions: <ThemeExtension<dynamic>>[p],
  );
}
