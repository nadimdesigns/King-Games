// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';


/// iOS-feel basics: the Cupertino page transition (slide + swipe-back) on Android too, and bouncing scroll everywhere.
const _iosTransitions = PageTransitionsTheme(builders: {
  TargetPlatform.android: CupertinoPageTransitionsBuilder(),
  TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
});

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme(
    brightness: b,
    primary: T.primary,
    onPrimary: T.onPrimary,
    secondary: T.accent,
    onSecondary: T.accentFg,
    error: T.destructive,
    onError: Colors.white,
    surface: T.card,
    onSurface: T.foreground,
    onSurfaceVariant: T.mutedFg,
    outline: T.border,
    outlineVariant: T.border,
    surfaceContainerHighest: T.muted,
    surfaceContainerLow: T.card,
    surfaceContainer: T.card,
    surfaceContainerHigh: T.card,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Comfortaa',
    colorScheme: scheme,
    scaffoldBackgroundColor: T.background,
    canvasColor: T.background,
    dividerColor: T.border,
    pageTransitionsTheme: _iosTransitions,
    splashFactory: NoSplash.splashFactory, // instant press feedback is done by the widgets, not by a ripple
    highlightColor: Colors.transparent,
    appBarTheme: AppBarTheme(
      backgroundColor: T.background,
      foregroundColor: T.foreground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'Comfortaa', fontSize: 22, fontWeight: FontWeight.w700, color: T.foreground),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 66,
      backgroundColor: T.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: T.accent,
      iconTheme: WidgetStateProperty.resolveWith((st) => IconThemeData(color: st.contains(WidgetState.selected) ? T.primary : T.mutedFg)),
      labelTextStyle: WidgetStateProperty.resolveWith((st) => TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: st.contains(WidgetState.selected) ? T.primary : T.mutedFg)),
    ),
    dialogTheme: DialogThemeData(backgroundColor: T.card, surfaceTintColor: Colors.transparent),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: T.card, surfaceTintColor: Colors.transparent, modalBackgroundColor: T.card),
    snackBarTheme: SnackBarThemeData(backgroundColor: dark ? T.muted : T.foreground, contentTextStyle: TextStyle(fontFamily: 'Comfortaa', color: dark ? T.foreground : T.background)),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? T.primary : T.input),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: T.border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: T.primary, width: 1.5)),
    ),
  );
}

class BounceScroll extends ScrollBehavior {
  const BounceScroll();
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
}
