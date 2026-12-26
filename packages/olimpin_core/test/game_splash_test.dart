import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';

void main() {
  testWidgets('the splash window shows first and the game follows when the bar is full', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    langMode.value = LangMode.en;
    late BuildContext ctx;
    await t.pumpWidget(LangScope(
      mode: langMode,
      child: MaterialApp(
        theme: buildBwTheme(Brightness.dark),
        home: Builder(builder: (c) {
          ctx = c;
          return const Scaffold(body: Text('lobby'));
        }),
      ),
    ));
    Navigator.of(ctx).push(gameLaunchRoute(heroId: 'i_chess', title: 'Chess', titleBn: 'দাবা', accent: Colors.indigo, builder: (_) => const Scaffold(body: Text('the game')), duration: const Duration(milliseconds: 500)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('game_splash')), findsOneWidget);
    expect(find.text('Chess'), findsOneWidget);
    expect(find.text('the game'), findsNothing);
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('the game'), findsOneWidget);
    expect(find.byKey(const ValueKey('game_splash')), findsNothing);
  });

  testWidgets('going back during the splash does not open the game afterwards', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(
      theme: buildBwTheme(Brightness.dark),
      home: Builder(builder: (c) {
        ctx = c;
        return const Scaffold(body: Text('lobby'));
      }),
    ));
    Navigator.of(ctx).push(gameLaunchRoute(heroId: 'i_chess', title: 'Chess', titleBn: 'দাবা', accent: Colors.indigo, builder: (_) => const Scaffold(body: Text('the game')), duration: const Duration(milliseconds: 500)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    Navigator.of(ctx).pop();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('the game'), findsNothing);
    expect(find.text('lobby'), findsOneWidget);
  });
}
