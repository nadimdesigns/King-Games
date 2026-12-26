import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:olimpin_moto/olimpin_moto.dart';
import 'package:olimpin_moto_app/main.dart' as app;
import 'package:olimpin_core/olimpin_core.dart';

void main() {
  setUp(() {
    kv = MemoryKv();
    BestScores.reset();
    langMode.value = LangMode.en;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('king/sfx'), (_) async => null);
  });

  testWidgets('the Olimpin Moto GP app starts on its own start screen and Play opens the game', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    await t.pumpWidget(const OlimpinGameApp(app.motoSpec));
    await t.pump();
    expect(find.text('Moto GP Rush'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('start_play')));
    await t.pump(const Duration(milliseconds: 300)); // the button's press animation ends, then the page slides in
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(MotoEntry), findsOneWidget);
  });
}
