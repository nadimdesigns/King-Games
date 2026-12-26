import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';

void main() {
  setUp(() {
    kv = MemoryKv();
    BestScores.reset();
    langMode.value = LangMode.en;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('king/sfx'), (_) async => null);
  });

  const spec = GameAppSpec(
    id: 'demo',
    title: 'Demo',
    titleBn: 'ডেমো',
    tagline: 'A demo game',
    taglineBn: 'একটি ডেমো খেলা',
    heroId: 'i_chess',
    accent: Color(0xFF6366F1),
    builder: _playScreen,
  );

  Widget wrap() => const OlimpinGameApp(spec);

  testWidgets('start screen shows the title, opens the game and switches language', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    await t.pumpWidget(wrap());
    await t.pump();
    expect(find.byKey(const ValueKey('start_title')), findsOneWidget);
    expect(find.text('Demo'), findsOneWidget);
    expect(find.byKey(const ValueKey('start_best')), findsNothing);

    await t.tap(find.byKey(const ValueKey('lang_toggle')));
    await t.pump();
    expect(find.text('ডেমো'), findsOneWidget);
    expect(langMode.value, LangMode.bn);

    await t.tap(find.byKey(const ValueKey('start_play')));
    await t.pumpAndSettle();
    expect(find.text('playing'), findsOneWidget);
  });

  testWidgets('the best score of the game is shown once there is one', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    BestScores.submit('demo', 120);
    await t.pumpWidget(wrap());
    await t.pump();
    expect(find.byKey(const ValueKey('start_best')), findsOneWidget);
    expect(find.textContaining('120'), findsOneWidget);
  });

  test('best scores and language are saved and come back', () async {
    final k = kv as MemoryKv;
    await persistBestScores();
    BestScores.submit('demo', 55);
    await Future<void>.delayed(Duration.zero);
    expect(k.data['king_best'], contains('55'));
    // a new start of the app: same saved data, fresh memory
    final saved = k.data['king_best']!;
    kv = MemoryKv()..data['king_best'] = saved;
    await persistBestScores();
    expect(BestScores.of('demo'), 55);

    final mode = ValueNotifier(LangMode.en);
    expect(await persistPrefs(mode, key: 'king_lang', values: LangMode.values), isFalse);
    mode.value = LangMode.bn;
    final again = ValueNotifier(LangMode.en);
    expect(await persistPrefs(again, key: 'king_lang', values: LangMode.values), isTrue);
    expect(again.value, LangMode.bn);
  });
}

Widget _playScreen(BuildContext context) => const Scaffold(body: Center(child: Text('playing')));
