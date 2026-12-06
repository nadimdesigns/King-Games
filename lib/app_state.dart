import 'package:material_ui/material_ui.dart';

import 'i18n.dart';

/// App-wide switches. Plain notifiers: no packages, no storage.
final Lang lang = Lang();
final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.light);
