import 'package:material_ui/material_ui.dart';

import 'backend/repo.dart';
import 'i18n.dart';
import 'store.dart';

/// App-wide state. Plain notifiers: no state-management package.
final Lang lang = Lang();
final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.light);
final StudentStore store = StudentStore(createRepo());
