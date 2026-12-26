import 'package:material_ui/material_ui.dart';

/// Every colour of the Olimpin UI, once for light mode and once for dark mode.
///
/// Registered as a [ThemeExtension] on both ThemeData objects, so widgets read it with `context.bw` and repaint
/// automatically when the theme changes. Gradients are plain `List<Color>` (first = top / left).
@immutable
class BwPalette extends ThemeExtension<BwPalette> {
  const BwPalette({
    required this.dark,
    required this.bg,
    required this.glow,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.text,
    required this.textDim,
    required this.primary,
    required this.onPrimary,
    required this.secondaryFill,
    required this.secondaryBorder,
    required this.secondaryText,
    required this.gold,
    required this.goldText,
    required this.success,
    required this.danger,
    required this.navBg,
    required this.navBorder,
    required this.navLabel,
    required this.navLabelActive,
    required this.navActiveBg,
    required this.chipActive,
    required this.chipIdle,
    required this.chipIdleText,
    required this.tile,
    required this.tileBorder,
    required this.shadow,
  });

  final bool dark;

  /// Page background, top → bottom.
  final List<Color> bg;

  /// Soft light spot painted behind the content at the top of a page.
  final Color glow;
  final Color surface, surfaceAlt, border;
  final Color text, textDim;

  /// Login button / primary call to action gradient.
  final List<Color> primary;

  /// Text / icon colour that reads on [primary] (white on navy, dark brown on gold).
  final Color onPrimary;
  final Color secondaryFill, secondaryBorder, secondaryText;
  final Color gold;

  /// Gold that is readable as TEXT on [surface] (the light theme needs a darker amber than the dark theme).
  final Color goldText;
  final Color success, danger;
  final Color navBg, navBorder, navLabel, navLabelActive, navActiveBg;
  final List<Color> chipActive;
  final Color chipIdle, chipIdleText;
  final List<Color> tile;
  final Color tileBorder;
  final Color shadow;

  static const light = BwPalette(
    dark: false,
    // Cool white-blue page, navy (the icon's colour) for text and actions, gold for accents.
    bg: [Color(0xFFF2B9EE), Color(0xFFC6CCF7), Color(0xFF9BB1F1), Color(0xFF7894EA)],
    glow: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEAF0FA),
    border: Color(0xFFC5D2EA),
    text: Color(0xFF0D172D),
    textDim: Color(0xFF55648A),
    primary: [Color(0xFF2B4380), Color(0xFF0D172D)],
    onPrimary: Color(0xFFFFFFFF),
    secondaryFill: Color(0xFFFFFFFF),
    secondaryBorder: Color(0xFF1A2C55),
    secondaryText: Color(0xFF0D172D),
    gold: Color(0xFFF2B01E),
    goldText: Color(0xFF9A6200),
    success: Color(0xFF1E9E52),
    danger: Color(0xFFD62F3A),
    navBg: Color(0xFF0A1226),
    navBorder: Color(0xFFD9A441),
    navLabel: Color(0xFFC3CFEA),
    navLabelActive: Color(0xFFFFC21A),
    navActiveBg: Color(0x33FFC21A),
    chipActive: [Color(0xFF2B4380), Color(0xFF0D172D)],
    chipIdle: Color(0xFFDCE5F6),
    chipIdleText: Color(0xFF33456F),
    tile: [Color(0xFF1B2D5A), Color(0xFF0A1226)],
    tileBorder: Color(0xFFD9A441),
    shadow: Color(0x330D172D),
  );

  static const darkTheme = BwPalette(
    dark: true,
    // The icon's own colours: deep navy with gold on top.
    // Very dark: near-black navy with only a hint of violet at the top; the glass cards carry the colour.
    bg: [Color(0xFF1A1030), Color(0xFF0F1230), Color(0xFF080C24), Color(0xFF04071A)],
    glow: Color(0xFF7A4AB8),
    surface: Color(0xFF14224A),
    surfaceAlt: Color(0xFF1B2D5A),
    border: Color(0xFF33497F),
    text: Color(0xFFF6F1E1),
    textDim: Color(0xFFA3B2D6),
    primary: [Color(0xFFFFE27A), Color(0xFFE3A01A)],
    onPrimary: Color(0xFF1F1500),
    secondaryFill: Color(0x0FFFFFFF),
    secondaryBorder: Color(0xFFE3B04B),
    secondaryText: Color(0xFFF6F1E1),
    gold: Color(0xFFFFC21A),
    goldText: Color(0xFFFFC84A),
    success: Color(0xFF39E27B),
    danger: Color(0xFFFF5A5A),
    navBg: Color(0xFF0A1226),
    navBorder: Color(0xFFD9A441),
    navLabel: Color(0xFFC3CFEA),
    navLabelActive: Color(0xFFFFC21A),
    navActiveBg: Color(0x33FFC21A),
    chipActive: [Color(0xFFFFE27A), Color(0xFFE3A01A)],
    chipIdle: Color(0xFF1B2D5A),
    chipIdleText: Color(0xFFD3DCF2),
    tile: [Color(0xFF1B2D5A), Color(0xFF0A1226)],
    tileBorder: Color(0xFFD9A441),
    shadow: Color(0x66000000),
  );

  @override
  BwPalette copyWith() => this;

  /// Light <-> dark is a hard switch; ThemeData still animates its own (Material) colours.
  @override
  BwPalette lerp(ThemeExtension<BwPalette>? other, double t) => other is BwPalette && t >= 0.5 ? other : this;
}

extension BwContext on BuildContext {
  BwPalette get bw => Theme.of(this).extension<BwPalette>()!;
}

/// Colour of the phone's own navigation bar (and of the app's bottom bar): the deep navy, in light and dark mode.
const Color kSystemNavColor = Color(0xFF0A1226);
