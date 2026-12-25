import 'package:material_ui/material_ui.dart';

/// Every colour of the BetWin999 UI, once for light mode and once for dark mode.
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
    required this.secondaryFill,
    required this.secondaryBorder,
    required this.secondaryText,
    required this.gold,
    required this.goldText,
    required this.success,
    required this.danger,
    required this.bonus,
    required this.navBg,
    required this.navBorder,
    required this.navLabel,
    required this.navLabelActive,
    required this.navActiveBg,
    required this.wallet,
    required this.walletBorder,
    required this.walletAction,
    required this.walletActionText,
    required this.chipActive,
    required this.chipIdle,
    required this.chipIdleText,
    required this.tile,
    required this.tileBorder,
    required this.statDeposit,
    required this.statBonus,
    required this.statLabel,
    required this.banner,
    required this.bannerBorder,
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
  final Color secondaryFill, secondaryBorder, secondaryText;
  final Color gold;

  /// Gold that is readable as TEXT on [surface] (the light theme needs a darker amber than the dark theme).
  final Color goldText;
  final Color success, danger, bonus;
  final Color navBg, navBorder, navLabel, navLabelActive, navActiveBg;
  final List<Color> wallet;
  final Color walletBorder, walletAction, walletActionText;
  final List<Color> chipActive;
  final Color chipIdle, chipIdleText;
  final List<Color> tile;
  final Color tileBorder;
  final Color statDeposit, statBonus, statLabel;
  final List<Color> banner;
  final Color bannerBorder;
  final Color shadow;

  static const light = BwPalette(
    dark: false,
    bg: [Color(0xFFCDE8FF), Color(0xFFEAF5FF), Color(0xFFF8FBFF)],
    glow: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEAF3FF),
    border: Color(0xFFD3E3F7),
    text: Color(0xFF0E2A6B),
    textDim: Color(0xFF6580B0),
    primary: [Color(0xFF3374FF), Color(0xFF0A3BD8)],
    secondaryFill: Color(0xFFFFFFFF),
    secondaryBorder: Color(0xFF3F6BE0),
    secondaryText: Color(0xFF0E2A6B),
    gold: Color(0xFFFFC21A),
    goldText: Color(0xFFE59A00),
    success: Color(0xFF22B25A),
    danger: Color(0xFFEF3B3B),
    bonus: Color(0xFFFF9F1A),
    navBg: Color(0xFFFFFFFF),
    navBorder: Color(0xFFD3E3F7),
    navLabel: Color(0xFF2B55C8),
    navLabelActive: Color(0xFF0A3BD8),
    navActiveBg: Color(0x1F2D6BFF),
    wallet: [Color(0xFF6F4DF5), Color(0xFF3B2BB4)],
    walletBorder: Color(0x00000000),
    walletAction: Color(0xFFDCEBFF),
    walletActionText: Color(0xFF1F57D8),
    chipActive: [Color(0xFF2D6BFF), Color(0xFF0A3BD8)],
    chipIdle: Color(0xFFE6F0FD),
    chipIdleText: Color(0xFF38517F),
    tile: [Color(0xFF0A38D0), Color(0xFF021060)], // same navy tiles as dark mode: the icon artwork is cut from a dark design
    tileBorder: Color(0xFF2F63FF),
    statDeposit: Color(0xFFE4DAFB),
    statBonus: Color(0xFFF3DDEE),
    statLabel: Color(0xFF6A47D0),
    banner: [Color(0xFF1E88FF), Color(0xFF0A45D6)],
    bannerBorder: Color(0xFFFFFFFF),
    shadow: Color(0x261E4FA8),
  );

  static const darkTheme = BwPalette(
    dark: true,
    bg: [Color(0xFF000F45), Color(0xFF020C38), Color(0xFF030B2E)],
    glow: Color(0xFF1B4BFF),
    surface: Color(0xFF071262),
    surfaceAlt: Color(0xFF0E1D86),
    border: Color(0xFF2A44D0),
    text: Color(0xFFFFFFFF),
    textDim: Color(0xFFAEBEFF),
    primary: [Color(0xFFB650F7), Color(0xFF6A1FD8)],
    secondaryFill: Color(0x1AFFFFFF),
    secondaryBorder: Color(0xFFFFFFFF),
    secondaryText: Color(0xFFFFFFFF),
    gold: Color(0xFFFFC21A),
    goldText: Color(0xFFFFC21A),
    success: Color(0xFF39E27B),
    danger: Color(0xFFFF4D4D),
    bonus: Color(0xFFFFB020),
    navBg: Color(0xFF010E3B),
    navBorder: Color(0xFFFFB400),
    navLabel: Color(0xFFEAF0FF),
    navLabelActive: Color(0xFFFFC21A),
    navActiveBg: Color(0x4D9A4DF0),
    wallet: [Color(0xFF6B35E0), Color(0xFF3A1FA6)],
    walletBorder: Color(0xFF9B6BFF),
    walletAction: Color(0xFF3A1FA6),
    walletActionText: Color(0xFFFFFFFF),
    chipActive: [Color(0xFFB650F7), Color(0xFF6A1FD8)],
    chipIdle: Color(0xFF0B1A80),
    chipIdleText: Color(0xFFD5DDFF),
    tile: [Color(0xFF0A38D0), Color(0xFF021060)],
    tileBorder: Color(0xFF2F63FF),
    statDeposit: Color(0xFF071262),
    statBonus: Color(0xFF071262),
    statLabel: Color(0xFFC5D0FF),
    banner: [Color(0xFF1B3BE0), Color(0xFF3A1AB8)],
    bannerBorder: Color(0xFF8E5BFF),
    shadow: Color(0x66000030),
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
