import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';

import 'bw/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  Sfx.init();
  runApp(const KingGamesApp());
}
