// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

const brand = Color(0xFF2F6FED);
const softBlue = Color(0xFFEAF1FB); // the real app's soft page tint
const darkPage = Color(0xFF000000);

/// iOS-feel basics: the Cupertino page transition (slide + swipe-back) on Android too, and bouncing scroll everywhere.
const _iosTransitions = PageTransitionsTheme(builders: {
  TargetPlatform.android: CupertinoPageTransitionsBuilder(),
  TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
});

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: brand, brightness: b);
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Comfortaa',
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? darkPage : softBlue,
    pageTransitionsTheme: _iosTransitions,
    splashFactory: NoSplash.splashFactory, // instant press feedback is done by the widgets, not by a ripple
    highlightColor: Colors.transparent,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? darkPage : softBlue,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'Comfortaa', fontSize: 22, fontWeight: FontWeight.w700, color: dark ? Colors.white : const Color(0xFF14213D)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 66,
      backgroundColor: dark ? const Color(0xFF111111) : Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: brand.withValues(alpha: 0.14),
      labelTextStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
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
