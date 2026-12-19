import 'package:material_ui/material_ui.dart';

/// Bundled OFL font fallbacks shipped by `slh_ui` (declared in pubspec fonts).
const slhFontFamilyFallback = <String>[
  'NotoSansSC',
  'NotoSansTC',
  'NotoSansJP',
  'NotoSansKR',
];

/// Theme-aware color tokens for Super Light Harness.
///
/// [light] is the Iris palette; [dark] is the independently tuned Midnight Iris
/// palette. Widgets read the active instance with [SlhColors.of].
@immutable
class SlhColors extends ThemeExtension<SlhColors> {
  const SlhColors({
    required this.brightness,
    required this.canvas,
    required this.canvasDeep,
    required this.paper,
    required this.rail,
    required this.railDeep,
    required this.railSurface,
    required this.railMuted,
    required this.railIndicator,
    required this.railBorder,
    required this.railCard,
    required this.ink,
    required this.inkMuted,
    required this.accent,
    required this.accentDeep,
    required this.accentBright,
    required this.mintWash,
    required this.mintLine,
    required this.line,
    required this.lineSoft,
    required this.warm,
    required this.warmBright,
    required this.warmWash,
    required this.warmBorder,
    required this.slate,
    required this.slateWash,
    required this.instrumentMuted,
    required this.onBudget,
  });

  final Brightness brightness;
  final Color canvas;
  final Color canvasDeep;
  final Color paper;

  /// The left session surface. Please read names like [rail] as roles, not as
  /// a promise that the surface is dark: Iris is pale, Midnight Iris is deep.
  final Color rail;
  final Color railDeep;
  final Color railSurface;
  final Color railMuted;
  final Color railIndicator;
  final Color railBorder;
  final Color railCard;
  final Color ink;
  final Color inkMuted;
  final Color accent;
  final Color accentDeep;
  final Color accentBright;
  final Color mintWash;
  final Color mintLine;
  final Color line;
  final Color lineSoft;
  final Color warm;
  final Color warmBright;
  final Color warmWash;
  final Color warmBorder;
  final Color slate;
  final Color slateWash;

  /// Muted text on the budget instrument.
  final Color instrumentMuted;

  /// Primary text on the budget instrument.
  final Color onBudget;

  bool get isDark => brightness == Brightness.dark;

  static SlhColors of(BuildContext context) {
    final colors = Theme.of(context).extension<SlhColors>();
    assert(colors != null, 'SlhColors is missing from ThemeData.extensions.');
    return colors!;
  }

  // Derived surface colors. Keeping these as getters avoids duplicated
  // palette fields while still making every widget theme-aware.
  Color get railGlowWarm =>
      accentBright.withValues(alpha: isDark ? 0.16 : 0.40);
  Color get railGlowCool => isDark
      ? accent.withValues(alpha: 0.20)
      : const Color(0xFFCFC2F0).withValues(alpha: 0.30);
  Color get conversationStart =>
      isDark ? const Color(0xFF1A172B) : const Color(0xFFFCFBFF);
  Color get contextStart =>
      isDark ? const Color(0xFF191628) : const Color(0xFFFDFCFF);
  Color get conversationGlowWarm =>
      accentBright.withValues(alpha: isDark ? 0.18 : 0.25);
  Color get conversationGlowCool => isDark
      ? accent.withValues(alpha: 0.20)
      : const Color(0xFFB9A8E8).withValues(alpha: 0.26);
  Color get cardBorder => isDark ? line : const Color(0xFFE7E2F0);
  Color get cardShadow =>
      isDark ? const Color(0x52090616) : const Color(0x122A2340);
  Color get composerShadowStrong =>
      isDark ? const Color(0x66080514) : const Color(0x162A2340);
  Color get composerShadowSoft =>
      isDark ? const Color(0x33080514) : const Color(0x0A2A2340);
  Color get controlFill => isDark ? const Color(0xFF2D2842) : canvas;
  Color get controlBorder => isDark ? const Color(0xFF40385A) : line;
  Color get controlIcon =>
      isDark ? const Color(0xFF857FA2) : const Color(0xFF9B96AE);
  Color get inspectorShadow =>
      isDark ? const Color(0x52090616) : const Color(0x122A2340);
  Color get budgetStart =>
      isDark ? const Color(0xFF3D2F70) : const Color(0xFF514486);
  Color get budgetEnd =>
      isDark ? const Color(0xFF2D2355) : const Color(0xFF3D3370);
  Color get budgetBorder =>
      isDark ? const Color(0xFF5B4A8C) : const Color(0xFF7567A8);
  Color get budgetShadow =>
      isDark ? const Color(0x66080514) : const Color(0x30382C5C);
  Color get gaugeSecondary =>
      isDark ? const Color(0xFFD59B91) : const Color(0xFFDD9F94);
  Color get gaugeTertiary =>
      isDark ? const Color(0xFF9C8EDB) : const Color(0xFFB0A0DD);
  Color get gaugeQuartary =>
      isDark ? const Color(0xFFC9BBFF) : const Color(0xFF8575BE);
  Color get orbCoreStart => isDark ? const Color(0xFF342C4D) : paper;
  Color get orbCoreEnd =>
      isDark ? const Color(0xFF48303F) : const Color(0xFFFBE8DE);
  Color get orbBorder =>
      isDark ? const Color(0x59FFFFFF) : const Color(0xD9FFFFFF);
  Color get orbShadow => accentBright.withValues(alpha: isDark ? 0.26 : 0.21);
  Color get badgeOnDarkFill => const Color(0x26FFFFFF);
  Color get badgeOnDarkBorder => const Color(0x3DFFFFFF);
  Color get syntaxKeyword =>
      isDark ? const Color(0xFFD6C4FF) : const Color(0xFF5A3D91);
  Color get syntaxString =>
      isDark ? const Color(0xFFF3B59F) : const Color(0xFF9B5036);
  Color get syntaxNumber =>
      isDark ? const Color(0xFF9AD6D5) : const Color(0xFF266D72);
  Color get syntaxType =>
      isDark ? const Color(0xFFAFC8FF) : const Color(0xFF365E9A);
  Color get syntaxBuiltIn =>
      isDark ? const Color(0xFFA9CDFF) : const Color(0xFF2F5A8A);
  Color get syntaxTitle =>
      isDark ? const Color(0xFFF4D08A) : const Color(0xFF805A12);
  Color get syntaxMeta =>
      isDark ? const Color(0xFFE4B8F5) : const Color(0xFF7A3D8F);
  Color get syntaxAttribute =>
      isDark ? const Color(0xFFF1C590) : const Color(0xFF8A531D);
  Color get syntaxTag =>
      isDark ? const Color(0xFFF2A9BC) : const Color(0xFF9A3E5B);
  Color get syntaxLiteral =>
      isDark ? const Color(0xFF9ADFBE) : const Color(0xFF1E6E58);
  Color get syntaxVariable =>
      isDark ? const Color(0xFFE5D8FF) : const Color(0xFF564080);
  Color get syntaxOperator =>
      isDark ? const Color(0xFFCFC4E5) : const Color(0xFF5F4F7D);
  Color get syntaxInserted => syntaxLiteral;
  Color get syntaxDeleted => syntaxString;

  static const light = SlhColors(
    brightness: Brightness.light,
    canvas: Color(0xFFF6F4FA),
    canvasDeep: Color(0xFFECE8F6),
    paper: Color(0xFFFFFFFD),
    rail: Color(0xFFEEEAF8),
    railDeep: Color(0xFFE3DDF1),
    railSurface: Color(0xFFF5F2FB),
    railMuted: Color(0xFF65617F),
    railIndicator: Color(0xFFD4CAEC),
    railBorder: Color(0xFFD9D2EA),
    railCard: Color(0xA6FFFFFF),
    ink: Color(0xFF2E2A44),
    inkMuted: Color(0xFF68647E),
    accent: Color(0xFF5B4B9B),
    accentDeep: Color(0xFF44377F),
    accentBright: Color(0xFFF2BCA4),
    mintWash: Color(0xFFEEEAF8),
    mintLine: Color(0xFFDCD4EF),
    line: Color(0xFFE0DAEC),
    lineSoft: Color(0xFFEFEBF7),
    warm: Color(0xFFB26B58),
    warmBright: Color(0xFFF2BCA4),
    warmWash: Color(0xFFFCEBE3),
    warmBorder: Color(0xFFEAD0C4),
    slate: Color(0xFF8B8BB0),
    slateWash: Color(0xFFEDEBF5),
    instrumentMuted: Color(0xFFDDD5EC),
    onBudget: Color(0xFFFFFFFD),
  );

  static const dark = SlhColors(
    brightness: Brightness.dark,
    canvas: Color(0xFF161425),
    canvasDeep: Color(0xFF1B182D),
    paper: Color(0xFF242038),
    rail: Color(0xFF201C34),
    railDeep: Color(0xFF191628),
    railSurface: Color(0xFF2A2541),
    railMuted: Color(0xFFB8B0D3),
    railIndicator: Color(0xFF3E3560),
    railBorder: Color(0xFF3A3257),
    railCard: Color(0x14FFFFFF),
    ink: Color(0xFFF2EEFF),
    inkMuted: Color(0xFFBDB5D5),
    accent: Color(0xFFB6A5F5),
    accentDeep: Color(0xFFF0E8FF),
    accentBright: Color(0xFFF2BCA4),
    mintWash: Color(0xFF2D2746),
    mintLine: Color(0xFF433A61),
    line: Color(0xFF393151),
    lineSoft: Color(0xFF2B2642),
    warm: Color(0xFFE7A08C),
    warmBright: Color(0xFFF2BCA4),
    warmWash: Color(0xFF342733),
    warmBorder: Color(0xFF4B3845),
    slate: Color(0xFF9691C0),
    slateWash: Color(0xFF2D2947),
    instrumentMuted: Color(0xFFD5CBEE),
    onBudget: Color(0xFFF8F4FF),
  );

  @override
  SlhColors copyWith() => this;

  @override
  SlhColors lerp(covariant SlhColors? other, double t) {
    return t < 0.5 ? this : (other ?? this);
  }
}

/// Material themes for the two SLH appearances.
abstract final class SlhTheme {
  static ThemeData light() => _theme(SlhColors.light);

  static ThemeData dark() => _theme(SlhColors.dark);

  static ThemeData _theme(SlhColors palette) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF5B4B9B),
      brightness: palette.brightness,
    );
    final base = ThemeData(
      brightness: palette.brightness,
      colorScheme: scheme,
      fontFamily: 'NotoSans',
      package: 'slh_ui',
      fontFamilyFallback: slhFontFamilyFallback,
      extensions: [palette],
      scaffoldBackgroundColor: palette.canvas,
      dividerTheme: DividerThemeData(
        color: palette.line,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: palette.rail,
        indicatorColor: palette.railIndicator,
        elevation: 0,
        surfaceTintColor: palette.rail,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected ? palette.accentDeep : palette.inkMuted,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            letterSpacing: 0.2,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? palette.accentDeep : palette.inkMuted,
            size: 22,
          );
        }),
      ),
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: palette.ink,
        displayColor: palette.ink,
      ),
    );
  }
}
