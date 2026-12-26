// Not a real test: `ICON_ID=i_chess ICON_OUT=/path/hero.png flutter test tool/render_hero_test.dart` draws one illustration to a
// transparent PNG (used by tools/make_icons.py to build an app's launcher icon).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:olimpin_core/olimpin_core.dart';

void main() {
  testWidgets('render hero', (t) async {
    final id = Platform.environment['ICON_ID'];
    final out = Platform.environment['ICON_OUT'];
    if (id == null || out == null) return;
    // numbers and letters on the pictures use the app's font (a test would otherwise draw plain boxes)
    final font = FontLoader('Poppins');
    for (final f in ['assets/fonts/poppins/Poppins-800.ttf', '../../assets/fonts/poppins/Poppins-800.ttf']) {
      if (File(f).existsSync()) font.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await font.load();
    await t.runAsync(() async {
      final im = await Illustrations.renderAt(id, 1024, shadow: 0.35);
      final bytes = await im.toByteData(format: ui.ImageByteFormat.png);
      File(out).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  });
}
