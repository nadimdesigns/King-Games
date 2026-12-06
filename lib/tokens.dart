import 'package:material_ui/material_ui.dart';

import 'app_state.dart';

/// Colour tokens copied 1:1 from Hisab Nikash (`src/index.css` HSL variables + the `brand` scale in `tailwind.config.ts`).
/// The app is only ever light or dark (no "system"), so the getters read `themeMode`; the root rebuilds when it changes.
Color _hsl(double h, double s, double l, [double a = 1]) => HSLColor.fromAHSL(a, h, s / 100, l / 100).toColor();

bool get isDark => themeMode.value == ThemeMode.dark;

class Brand {
  static const c50 = Color(0xFFEEF6FF);
  static const c100 = Color(0xFFD9EBFF);
  static const c200 = Color(0xFFB8DBFF);
  static const c300 = Color(0xFF85C2FF);
  static const c400 = Color(0xFF46A3FF);
  static const c500 = Color(0xFF0075FB);
  static const c600 = Color(0xFF0062DC);
  static const c700 = Color(0xFF0050B8);
  static const c800 = Color(0xFF0A418F);
  static const c900 = Color(0xFF0C3770);
  static const c950 = Color(0xFF082049);
}

class Rose {
  static const c50 = Color(0xFFFFF1F2);
  static const c100 = Color(0xFFFFE4E6);
  static const c200 = Color(0xFFFECDD3);
  static const c300 = Color(0xFFFDA4AF);
  static const c500 = Color(0xFFF43F5E);
  static const c600 = Color(0xFFE11D48);
  static const c700 = Color(0xFFBE123C);
}

class T {
  static Color get background => isDark ? _hsl(222, 47, 3) : _hsl(0, 0, 100);
  static Color get foreground => isDark ? _hsl(210, 40, 98) : _hsl(222, 47, 11);
  static Color get card => isDark ? _hsl(222, 47, 6) : _hsl(0, 0, 100);
  static Color get primary => isDark ? _hsl(212, 100, 58) : _hsl(212, 100, 49);
  static Color get onPrimary => isDark ? _hsl(222, 47, 7) : _hsl(0, 0, 100);
  static Color get muted => isDark ? _hsl(217, 33, 17) : _hsl(210, 40, 96);
  static Color get mutedFg => isDark ? _hsl(215, 20, 65) : _hsl(215, 16, 46);
  static Color get accent => isDark ? _hsl(217, 33, 17) : _hsl(214, 100, 96);
  static Color get accentFg => isDark ? _hsl(210, 40, 98) : _hsl(216, 100, 30);
  static Color get success => _hsl(142, 71, 38);
  static Color get warning => _hsl(38, 92, 50);
  static Color get destructive => isDark ? _hsl(0, 63, 40) : _hsl(0, 84, 60);
  static Color get border => isDark ? _hsl(217, 33, 17) : _hsl(0, 0, 90);
  static Color get input => isDark ? _hsl(217, 33, 17) : _hsl(0, 0, 93);

  // Tint cards: revenue / income = BLUE, expense / due = RED (the app's permanent branding rule).
  static Color get revenueBorder => isDark ? Brand.c500.withValues(alpha: 0.125) : Brand.c200;
  static List<Color> get revenueGradient => isDark ? [Brand.c500.withValues(alpha: 0.15), Brand.c500.withValues(alpha: 0.05)] : [Brand.c100, Brand.c50];
  static Color get revenueIcon => isDark ? Brand.c300 : Brand.c600;
  static Color get revenueText => isDark ? Brand.c300 : Brand.c700;
  static Color get expenseBorder => isDark ? Rose.c500.withValues(alpha: 0.125) : Rose.c200;
  static List<Color> get expenseGradient => isDark ? [Rose.c500.withValues(alpha: 0.15), Rose.c500.withValues(alpha: 0.05)] : [Rose.c100, Rose.c50];
  static Color get expenseIcon => isDark ? Rose.c300 : Rose.c600;
  static Color get expenseText => isDark ? Rose.c300 : Rose.c700;
  static Color get iconChip => isDark ? const Color(0x1AFFFFFF) : const Color(0x99FFFFFF); // white 60 % / 10 %
}
