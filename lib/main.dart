import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'bw/app.dart';
import 'bw/sfx.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  Sfx.init();
  runApp(const BetWin999App());
}
