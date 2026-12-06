import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'screens/shell.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  store.load();
  runApp(const ShikkhaLoyApp());
}

class ShikkhaLoyApp extends StatelessWidget {
  const ShikkhaLoyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([lang, themeMode]),
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'ShikkhaLoy',
        themeMode: themeMode.value,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        scrollBehavior: const BounceScroll(),
        home: const Shell(),
      ),
    );
  }
}
