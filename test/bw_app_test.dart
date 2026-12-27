import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:king_games/bw/app.dart';
import 'package:king_games/bw/data/games.dart';
import 'package:king_games/bw/downloads/game_apk.dart';
import 'package:king_games/bw/state.dart';
import 'package:olimpin_core/olimpin_core.dart';

/// Phone-sized surface (the default 800x600 test window is a landscape tablet).
Future<void> _pump(WidgetTester tester, {ThemeMode mode = ThemeMode.light}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  bwThemeMode.value = mode;
  langMode.value = LangMode.en;
  kv = MemoryKv();
  BestScores.reset();
  profile
    ..name = PlayerProfile.defaultName
    ..played = 0;
  favorites.value = {};
  currentTab.value = 0;
  await tester.pumpWidget(const KingGamesApp(splash: false));
  await _settle(tester);
}

/// Advance a few frames so route / sheet transitions finish (pumpAndSettle would wait for the endless ticker).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('home -> games -> scores -> profile ($mode)', (tester) async {
      await _pump(tester, mode: mode);
      expect(find.byKey(const ValueKey('home_profile')), findsOneWidget); // no bottom bar: Scores and Profile are in the header
      expect(find.text('Profile'), findsNothing);
      // there is no sign-in, wallet or bonus anywhere
      expect(find.textContaining('Sign'), findsNothing);
      expect(find.text('Wallet'), findsNothing);
      expect(find.textContaining('Deposit'), findsNothing);

      // Home
      expect(find.byKey(const ValueKey('game_carrom')), findsOneWidget);
      expect(find.byKey(const ValueKey('game_chess')), findsOneWidget);
      expect(find.byKey(const ValueKey('player_pill')), findsOneWidget);

      // Games (pushed inside the Home tab, bottom bar stays)
      await tester.scrollUntilVisible(find.text('View all games'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('View all games'));
      await _settle(tester);
      expect(find.text('Games'), findsOneWidget);
      expect(find.byKey(const ValueKey('game_archery')), findsOneWidget);
      expect(find.byKey(const ValueKey('game_bounce')), findsOneWidget);
      await tester.drag(find.byKey(const ValueKey('filter_chips')), const Offset(-300, 0)); // the chip row scrolls sideways
      await _settle(tester);
      await tester.tap(find.text('Arcade'));
      await _settle(tester);
      expect(find.byKey(const ValueKey('game_bounce')), findsOneWidget);
      expect(find.byKey(const ValueKey('game_chess')), findsNothing);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await _settle(tester);
      expect(find.text('Games'), findsNothing);

      // Scores
      await tester.tap(find.byKey(const ValueKey('home_scores')));
      await _settle(tester);
      expect(find.text('My Scores'), findsOneWidget);
      expect(find.byKey(const ValueKey('score_chess')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded)); // back arrow returns to Home
      await _settle(tester);
      expect(currentTab.value, 0);

      // Profile
      await tester.tap(find.byKey(const ValueKey('home_profile')));
      await _settle(tester);
      expect(find.text('My Profile'), findsOneWidget);
      expect(find.byKey(const ValueKey('profile_name')), findsOneWidget);
    });
  }

  testWidgets('tapping a game offers its app to download instead of opening it', (tester) async {
    apkDownloader = _NoNet();
    addTearDown(() => apkDownloader = AndroidApkDownloader());
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('game_chess')));
    await tester.pump(const Duration(milliseconds: 300)); // the tile's press animation ends
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('game_download_dialog')), findsOneWidget);
    expect(find.byKey(const ValueKey('dl_cta')), findsOneWidget);
    expect(find.byType(GameFrame), findsNothing, reason: 'the game itself is not opened in the lobby');
    expect(find.byKey(const ValueKey('game_splash')), findsNothing);
  });

  testWidgets('the header trophy and the name pill jump to Scores and Profile', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('home_scores')));
    await _settle(tester);
    expect(currentTab.value, 1);
    currentTab.value = 0;
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('player_pill')));
    await _settle(tester);
    expect(currentTab.value, 2);
  });

  testWidgets('home category chips filter the grid; favourites via long-press', (tester) async {
    await _pump(tester);
    await tester.ensureVisible(find.text('Arcade')); // the category pills scroll sideways
    await tester.tap(find.text('Arcade'));
    await _settle(tester);
    expect(find.byKey(const ValueKey('game_bounce')), findsOneWidget);
    expect(find.byKey(const ValueKey('game_chess')), findsNothing);
    await tester.ensureVisible(find.text('Favorites')); // the category pills scroll sideways
    await tester.tap(find.text('Favorites'));
    await _settle(tester);
    expect(find.textContaining('No favourites yet'), findsOneWidget);
    await tester.ensureVisible(find.text('Popular')); // the category pills scroll sideways
    await tester.tap(find.text('Popular'));
    await _settle(tester);
    await tester.longPress(find.byKey(const ValueKey('game_chess')));
    await _settle(tester);
    expect(favorites.value, contains('chess'));
    await tester.ensureVisible(find.text('Favorites')); // the category pills scroll sideways
    await tester.tap(find.text('Favorites'));
    await _settle(tester);
    expect(find.byKey(const ValueKey('game_chess')), findsOneWidget);
    expect(find.byKey(const ValueKey('game_carrom')), findsNothing);
  });

  testWidgets('forcing English / Bangla changes every screen', (tester) async {
    await _pump(tester);
    langMode.value = LangMode.bn;
    await _settle(tester);
    currentTab.value = 1;
    await _settle(tester);
    expect(find.text('আমার স্কোর'), findsOneWidget);
    currentTab.value = 2;
    await _settle(tester);
    expect(find.text('আমার প্রোফাইল'), findsOneWidget);
    langMode.value = LangMode.en;
    await _settle(tester);
    expect(find.text('My Profile'), findsOneWidget);
  });

  group('profile and scores', () {
    testWidgets('a finished game is counted and its best score shows on the Scores tab', (tester) async {
      await _pump(tester);
      await profile.init();
      BestScores.submit('moto', 120);
      BestScores.submit('moto', 80); // lower: not a record, but still a game played
      await _settle(tester);
      expect(profile.played, 2);
      expect(BestScores.of('moto'), 120);
      currentTab.value = 1;
      await _settle(tester);
      expect(find.byKey(const ValueKey('best_moto')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('best_moto'))).data, '120');
      expect(tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('stat_played')), matching: find.text('2'))).data, '2');
    });

    testWidgets('the player can change their name, and it is shown in the Home pill', (tester) async {
      await _pump(tester);
      currentTab.value = 2;
      await _settle(tester);
      await tester.tap(find.text('Change name'));
      await _settle(tester);
      await tester.enterText(find.byKey(const ValueKey('rename_field')), 'Rafi');
      await tester.tap(find.byKey(const ValueKey('rename_save')));
      await _settle(tester);
      expect(profile.name, 'Rafi');
      expect(find.text('Rafi'), findsWidgets);
    });

    testWidgets('reset asks first, then clears the scores', (tester) async {
      await _pump(tester);
      BestScores.submit('chess', 50);
      currentTab.value = 2;
      await _settle(tester);
      await tester.tap(find.text('Reset my scores'));
      await _settle(tester);
      expect(find.byKey(const ValueKey('reset_dialog')), findsOneWidget);
      expect(BestScores.of('chess'), 50);
      await tester.tap(find.byKey(const ValueKey('reset_confirm')));
      await _settle(tester);
      expect(BestScores.of('chess'), 0);
      expect(profile.played, 0);
    });

    test('the profile is saved and loaded again', () async {
      profile.unwire(); // other tests wired it to the score notifiers; this one saves and loads by hand
      kv = MemoryKv();
      profile
        ..name = 'Mina'
        ..played = 7;
      BestScores.notifier.value = {'carrom': 90};
      await profile.save();
      profile
        ..name = 'x'
        ..played = 0;
      BestScores.reset();
      await profile.load();
      expect(profile.name, 'Mina');
      expect(profile.played, 7);
      expect(BestScores.of('carrom'), 90);
    });

    test('a damaged save is ignored', () async {
      final m = MemoryKv();
      kv = m;
      m.data['king_profile'] = '{not json';
      final c = PlayerProfile();
      await c.load();
      expect(c.name, PlayerProfile.defaultName);
    });

    test('names are trimmed and capped; an empty name falls back', () {
      kv = MemoryKv();
      final c = PlayerProfile();
      c.rename('   ');
      expect(c.name, PlayerProfile.defaultName);
      c.rename('A' * 40);
      expect(c.name.length, 20);
    });
  });

  test('no casino games are left in the catalogue', () {
    for (final g in kGames) {
      expect(g.id, isNot(anyOf('slots', 'roulette', 'poker', 'fishing')));
    }
  });
}

class _NoNet implements ApkDownloader {
  @override
  Future<ApkProbe> probe(Uri url) async => const ApkProbe.ok(1048576);
  @override
  Future<void> start({required Uri url, required String fileName, required String title}) async {}
}
