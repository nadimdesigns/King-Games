// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import 'palette.dart';

const kFont = 'Poppins';
const kBnFont = 'HindSiliguri';

ThemeData buildBwTheme(Brightness b) {
  final p = b == Brightness.dark ? BwPalette.darkTheme : BwPalette.light;
  final scheme = ColorScheme(
    brightness: b,
    primary: p.primary.last,
    onPrimary: Colors.white,
    secondary: p.gold,
    onSecondary: const Color(0xFF3A2200),
    error: p.danger,
    onError: Colors.white,
    surface: p.surface,
    onSurface: p.text,
    onSurfaceVariant: p.textDim,
    outline: p.border,
    outlineVariant: p.border,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    // Poppins for Latin, Hind Siliguri for Bengali (and ৳): Poppins has no Bengali glyphs, so they fall through to it.
    fontFamily: kFont,
    fontFamilyFallback: const [kBnFont],
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg.last,
    canvasColor: p.bg.last,
    dividerColor: p.border,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    extensions: [p],
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.dark ? const Color(0xFF2A1A8A) : const Color(0xFF0E2A6B),
      contentTextStyle: const TextStyle(fontFamily: kFont, color: Colors.white, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: p.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: p.gold, selectionHandleColor: p.gold),
  );
}

/// Bouncing scroll, no glow, on every platform (same as the school app).
class BwScroll extends ScrollBehavior {
  const BwScroll();
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
}
