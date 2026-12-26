import 'package:material_ui/material_ui.dart';

/// Every colour of the KING GAMES UI, once for light mode and once for dark mode.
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

  /// Text / icon colour that reads on [primary] (white on burgundy, dark brown on gold).
  final Color onPrimary;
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
    // Warm ivory / gold page, burgundy (the icon's box colour) for actions and text, gold for accents.
    bg: [Color(0xFFF3DDAB), Color(0xFFFAEBCB), Color(0xFFFFF8E8)],
    glow: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFCF4),
    surfaceAlt: Color(0xFFF8EACB),
    border: Color(0xFFE3C98C),
    text: Color(0xFF4A1A1D),
    textDim: Color(0xFF8C6A58),
    primary: [Color(0xFFA03540), Color(0xFF5A1F22)],
    onPrimary: Color(0xFFFFFFFF),
    secondaryFill: Color(0xFFFFFCF4),
    secondaryBorder: Color(0xFF8A2A30),
    secondaryText: Color(0xFF4A1A1D),
    gold: Color(0xFFF2B01E),
    goldText: Color(0xFFA86A00),
    success: Color(0xFF1E9E52),
    danger: Color(0xFFD62F3A),
    bonus: Color(0xFFE08A00),
    navBg: Color(0xFFFFFCF4),
    navBorder: Color(0xFFE3C98C),
    navLabel: Color(0xFF7A4A3A),
    navLabelActive: Color(0xFF8A2A30),
    navActiveBg: Color(0x33D9A441),
    wallet: [Color(0xFF8E2C34), Color(0xFF4A171B)],
    walletBorder: Color(0x00000000),
    walletAction: Color(0xFFF0D69A),
    walletActionText: Color(0xFF7A2228),
    chipActive: [Color(0xFFA03540), Color(0xFF5A1F22)],
    chipIdle: Color(0xFFF5E4BE),
    chipIdleText: Color(0xFF6A4638),
    tile: [Color(0xFF4A1A1F), Color(0xFF1E0E10)], // dark tiles in both modes: the game icon artwork is cut from a dark design
    tileBorder: Color(0xFFD9A441),
    statDeposit: Color(0xFFF6E3B8),
    statBonus: Color(0xFFF2D9C8),
    statLabel: Color(0xFF8A5A1A),
    banner: [Color(0xFF8E2C34), Color(0xFF4A171B)],
    bannerBorder: Color(0xFFE3B04B),
    shadow: Color(0x335A1F22),
  );

  static const darkTheme = BwPalette(
    dark: true,
    // The icon's own colours: burgundy frame fading into the charcoal panel, with gold on top.
    bg: [Color(0xFF3A1519), Color(0xFF241719), Color(0xFF161315)],
    glow: Color(0xFFD9A441),
    surface: Color(0xFF262126),
    surfaceAlt: Color(0xFF342A2E),
    border: Color(0xFF6E5430),
    text: Color(0xFFFFF3D6),
    textDim: Color(0xFFC7B08A),
    primary: [Color(0xFFFFE27A), Color(0xFFE3A01A)],
    onPrimary: Color(0xFF3A1D00),
    secondaryFill: Color(0x0FFFFFFF),
    secondaryBorder: Color(0xFFE3B04B),
    secondaryText: Color(0xFFFFF3D6),
    gold: Color(0xFFFFC21A),
    goldText: Color(0xFFFFC84A),
    success: Color(0xFF39E27B),
    danger: Color(0xFFFF5A5A),
    bonus: Color(0xFFFFB020),
    navBg: Color(0xFF1A0D10),
    navBorder: Color(0xFFD9A441),
    navLabel: Color(0xFFE8D5B0),
    navLabelActive: Color(0xFFFFC21A),
    navActiveBg: Color(0x33FFC21A),
    wallet: [Color(0xFF7A1F27), Color(0xFF3F0F15)],
    walletBorder: Color(0xFFE3B04B),
    walletAction: Color(0xFF4A1A20),
    walletActionText: Color(0xFFFFF3D6),
    chipActive: [Color(0xFFFFE27A), Color(0xFFE3A01A)],
    chipIdle: Color(0xFF30242A),
    chipIdleText: Color(0xFFE8D5B0),
    tile: [Color(0xFF4A1A1F), Color(0xFF1E0E10)],
    tileBorder: Color(0xFFD9A441),
    statDeposit: Color(0xFF2E2327),
    statBonus: Color(0xFF2E2327),
    statLabel: Color(0xFFE8D5B0),
    banner: [Color(0xFF7A1F27), Color(0xFF34101A)],
    bannerBorder: Color(0xFFE3B04B),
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

/// Colour of the phone's own navigation bar (and of the app's bottom bar): the dark burgundy-black, in light and dark mode.
const Color kSystemNavColor = Color(0xFF1A0D10);
