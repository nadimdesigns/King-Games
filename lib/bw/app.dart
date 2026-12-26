import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'i18n.dart';
import 'screens/shell.dart';
import 'screens/splash_screen.dart';
import 'state.dart';
import 'theme/palette.dart';
import 'theme/theme.dart';

/// KING GAMES: a gaming-lobby UI in light and dark mode. UI only: sample data, no backend, no real payments.
class KingGamesApp extends StatefulWidget {
  /// [splash] = false skips the animated launch screen (tests).
  const KingGamesApp({super.key, this.splash = true});
  final bool splash;

  @override
  State<KingGamesApp> createState() => _KingGamesAppState();
}

class _KingGamesAppState extends State<KingGamesApp> {
  late bool _booting = widget.splash;

  @override
  void initState() {
    super.initState();
    auth.restore(); // signs in with a saved token while the splash plays (only when a backend is configured)
  }

  @override
  Widget build(BuildContext context) {
    return LangScope(
      mode: langMode,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: bwThemeMode,
        builder: (context, mode, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'KING GAMES',
          themeMode: mode,
          theme: buildBwTheme(Brightness.light),
          darkTheme: buildBwTheme(Brightness.dark),
          scrollBehavior: const BwScroll(),
          builder: (context, child) {
            // Light icons on the dark theme's blue, dark icons on the light theme's sky.
            final dark = Theme.of(context).brightness == Brightness.dark;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
                statusBarColor: Colors.transparent,
                // The phone's own button bar uses the app's dark bottom-bar colour in light and dark mode, with light icons.
                systemNavigationBarColor: kSystemNavColor,
                systemNavigationBarDividerColor: kSystemNavColor,
                systemNavigationBarIconBrightness: Brightness.light,
                systemNavigationBarContrastEnforced: false,
              ),
              child: child!,
            );
          },
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            switchInCurve: Curves.easeOut,
            transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: ScaleTransition(scale: Tween(begin: .96, end: 1.0).animate(anim), child: child)),
            child: _booting
                ? SplashScreen(key: const ValueKey('splash'), onDone: () => setState(() => _booting = false))
                : const BwShell(key: ValueKey('shell')), // straight to the lobby: guests browse and play demo, the bottom bar offers Sign in / Sign up
          ),
        ),
      ),
    );
  }
}
