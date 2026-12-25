import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:schoolzee_flutter/bw/data/games.dart';
import 'package:schoolzee_flutter/bw/app.dart';
import 'package:schoolzee_flutter/bw/i18n.dart';
import 'package:schoolzee_flutter/bw/play/win_celebration.dart';
import 'package:schoolzee_flutter/bw/screens/splash_screen.dart';
import 'package:schoolzee_flutter/bw/state.dart';
import 'package:schoolzee_flutter/bw/play/fishing_game.dart';
import 'package:schoolzee_flutter/bw/play/play_registry.dart';
import 'package:schoolzee_flutter/bw/play/play_wallet.dart';
import 'package:schoolzee_flutter/bw/play/roulette_game.dart';
import 'package:schoolzee_flutter/bw/play/slot_game.dart';
import 'package:schoolzee_flutter/bw/play/super_ace_engine.dart';
import 'package:schoolzee_flutter/bw/play/super_ace_game.dart';
import 'package:schoolzee_flutter/bw/play/video_poker.dart';
import 'package:schoolzee_flutter/bw/theme/theme.dart';

// card helper: suit 0..3, rank 0 = deuce … 12 = ace
int _c(int rank, int suit) => suit * 13 + rank;

Future<void> _show(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  playWallet.refill();
  langMode.value = LangMode.en;
  await tester.pumpWidget(LangScope(mode: langMode, child: MaterialApp(theme: buildBwTheme(Brightness.dark), home: screen)));
  await tester.pump(const Duration(milliseconds: 300));
}

/// Let any win celebration run out and close.
Future<void> _drain(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  group('play wallet', () {
    test('spend, win, refill', () {
      final w = PlayWallet();
      expect(w.coins, 10000);
      expect(w.spend(0), isFalse);
      expect(w.spend(10001), isFalse);
      expect(w.spend(400), isTrue);
      expect(w.coins, 9600);
      w.win(1000);
      expect(w.coins, 10600);
      w.refill();
      expect(w.coins, 10000);
    });
  });

  group('slot maths', () {
    test('payouts', () {
      expect(slotPayout([0, 0, 0], 10), 80);
      expect(slotPayout([6, 6, 6], 10), 3000);
      expect(slotPayout([2, 2, 5], 10), 15); // pair on reels 1-2
      expect(slotPayout([1, 2, 2], 10), 0);
      expect(slotPayout([3, 4, 3], 10), 0);
    });

    test('return to player is sensible (roughly 80-100%)', () {
      final rng = Random(7);
      var staked = 0, back = 0;
      for (var i = 0; i < 200000; i++) {
        staked += 10;
        back += slotPayout([pickSlotSymbol(rng), pickSlotSymbol(rng), pickSlotSymbol(rng)], 10);
      }
      expect(back / staked, inInclusiveRange(.75, 1.02));
    });
  });

  group('roulette maths', () {
    test('pockets', () {
      expect(pocketColor(0), PocketColor.green);
      expect(pocketColor(1), PocketColor.red);
      expect(pocketColor(2), PocketColor.black);
      expect(pocketColor(36), PocketColor.red);
      expect(kRouletteReds.length, 18);
    });

    test('payouts include the stake', () {
      expect(rouletteMultiplier('n17', 17), 36);
      expect(rouletteMultiplier('n17', 18), 0);
      expect(rouletteMultiplier('n0', 0), 36);
      expect(rouletteMultiplier('red', 1), 2);
      expect(rouletteMultiplier('black', 1), 0);
      expect(rouletteMultiplier('even', 8), 2);
      expect(rouletteMultiplier('odd', 8), 0);
      expect(rouletteMultiplier('low', 18), 2);
      expect(rouletteMultiplier('high', 18), 0);
      expect(rouletteMultiplier('d2', 13), 3);
      expect(rouletteMultiplier('d2', 25), 0);
      expect(rouletteMultiplier('c1', 34), 3);
      expect(rouletteMultiplier('c2', 35), 3);
      expect(rouletteMultiplier('c3', 36), 3);
      expect(rouletteMultiplier('c3', 35), 0);
    });

    test('zero loses every outside bet', () {
      for (final k in ['red', 'black', 'odd', 'even', 'low', 'high', 'd1', 'd2', 'd3', 'c1', 'c2', 'c3']) {
        expect(rouletteMultiplier(k, 0), 0, reason: k);
      }
    });

    test('house edge is 1/37 on every bet type', () {
      // Expected return of 1 unit over all 37 pockets must be 36/37 for each bet.
      for (final k in ['n7', 'red', 'black', 'odd', 'even', 'low', 'high', 'd1', 'd2', 'd3', 'c1', 'c2', 'c3']) {
        final total = [for (var r = 0; r <= 36; r++) rouletteMultiplier(k, r)].reduce((a, b) => a + b);
        expect(total, 36, reason: k);
      }
    });

    test('rouletteReturn sums every stake', () {
      expect(rouletteReturn({'red': 100, 'n1': 10, 'even': 50}, 1), 100 * 2 + 10 * 36);
      expect(rouletteReturn({'red': 100, 'n1': 10, 'even': 50}, 0), 0);
    });
  });

  group('poker evaluator', () {
    test('every hand class', () {
      expect(evaluatePoker([_c(8, 0), _c(9, 0), _c(10, 0), _c(11, 0), _c(12, 0)]), PokerHand.royalFlush);
      expect(evaluatePoker([_c(4, 1), _c(5, 1), _c(6, 1), _c(7, 1), _c(8, 1)]), PokerHand.straightFlush);
      expect(evaluatePoker([_c(12, 0), _c(0, 0), _c(1, 0), _c(2, 0), _c(3, 0)]), PokerHand.straightFlush); // wheel
      expect(evaluatePoker([_c(5, 0), _c(5, 1), _c(5, 2), _c(5, 3), _c(9, 0)]), PokerHand.fourKind);
      expect(evaluatePoker([_c(5, 0), _c(5, 1), _c(5, 2), _c(9, 3), _c(9, 0)]), PokerHand.fullHouse);
      expect(evaluatePoker([_c(1, 2), _c(4, 2), _c(6, 2), _c(9, 2), _c(11, 2)]), PokerHand.flush);
      expect(evaluatePoker([_c(3, 0), _c(4, 1), _c(5, 2), _c(6, 3), _c(7, 0)]), PokerHand.straight);
      expect(evaluatePoker([_c(8, 0), _c(9, 1), _c(10, 2), _c(11, 3), _c(12, 0)]), PokerHand.straight); // broadway, mixed suits
      expect(evaluatePoker([_c(2, 0), _c(2, 1), _c(2, 2), _c(9, 3), _c(11, 0)]), PokerHand.threeKind);
      expect(evaluatePoker([_c(2, 0), _c(2, 1), _c(7, 2), _c(7, 3), _c(11, 0)]), PokerHand.twoPair);
      expect(evaluatePoker([_c(9, 0), _c(9, 1), _c(7, 2), _c(4, 3), _c(1, 0)]), PokerHand.jacksOrBetter);
      expect(evaluatePoker([_c(12, 0), _c(12, 1), _c(7, 2), _c(4, 3), _c(1, 0)]), PokerHand.jacksOrBetter);
      expect(evaluatePoker([_c(8, 0), _c(8, 1), _c(7, 2), _c(4, 3), _c(1, 0)]), PokerHand.none); // pair of tens
      expect(evaluatePoker([_c(0, 0), _c(3, 1), _c(5, 2), _c(7, 3), _c(11, 0)]), PokerHand.none);
    });

    test('a ace-high non-straight wrap is not a straight', () {
      expect(evaluatePoker([_c(11, 0), _c(12, 1), _c(0, 2), _c(1, 3), _c(2, 0)]), PokerHand.none); // Q K A 2 3
    });
  });

  group('fishing', () {
    test('catch chance gives a 95% return', () {
      for (final k in [...kFishKinds, ...kBossFish.values]) {
        expect(fishCatchChance(k.mult) * k.mult, closeTo(.95, 1e-9));
      }
    });
  });

  group('registry', () {
    test('every catalogue game opens a playable screen', () {
      for (final g in kGames) {
        final w = playScreenFor(g);
        if (g.id == 'roulette') expect(w, isA<RouletteGameScreen>());
        if (g.id == 'poker') expect(w, isA<VideoPokerScreen>());
        if (g.tags.contains(GameTag.fishing)) expect(w, isA<FishingGameScreen>());
        if (g.tags.contains(GameTag.slots)) expect(w, g.id == 'super_ace' ? isA<SuperAceScreen>() : isA<SlotGameScreen>());
      }
    });
  });

  group('screens', () {
    testWidgets('slot: reels scroll, stop, and a spin costs the bet', (tester) async {
      await _show(tester, SlotGameScreen(game: gameById('super_ace'), rng: Random(3)));
      expect(find.byKey(const ValueKey('coins')), findsOneWidget);
      await tester.tap(find.text('SPIN'));
      await tester.pump();
      expect(playWallet.coins, 9990);
      expect(find.text('Spinning…'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300)); // reels are scrolling
      expect(find.text('Spinning…'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3)); // all stopped
      await tester.pump(const Duration(milliseconds: 400)); // message cross-fade
      expect(find.text('Spinning…'), findsNothing);
      await _drain(tester); // closes the celebration if this spin won
      await tester.tap(find.text('SPIN'));
      await tester.pump();
      expect(playWallet.coins, lessThanOrEqualTo(9990 + 3000 * 30));
      await tester.pump(const Duration(seconds: 3));
      await _drain(tester);
    });

    testWidgets('slot: bet picker changes the stake and a broke player is refused', (tester) async {
      await _show(tester, SlotGameScreen(game: gameById('slots_777'), rng: Random(1)));
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const ValueKey('bet'))).data, '20');
      playWallet.spend(playWallet.coins - 5);
      await tester.tap(find.text('SPIN'));
      await tester.pump();
      expect(playWallet.coins, 5);
      expect(find.textContaining('Not enough play coins'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await _drain(tester);
    });

    testWidgets('roulette: chips are taken, cleared and refunded; a spin settles', (tester) async {
      await _show(tester, RouletteGameScreen(rng: Random(5)));
      await tester.tap(find.byKey(const ValueKey('rl_red')));
      await tester.tap(find.byKey(const ValueKey('rl_n17')));
      await tester.pump();
      expect(playWallet.coins, 9980);
      await tester.tap(find.byKey(const ValueKey('rl_clear')));
      await tester.pump();
      expect(playWallet.coins, 10000);

      await tester.tap(find.byKey(const ValueKey('rl_red')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('rl_spin')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await _drain(tester);
      final result = int.parse(tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('rl_result')), matching: find.byType(Text))).data!);
      expect(playWallet.coins, 9990 + rouletteReturn({'red': 10}, result));
      // the table is empty again and REBET repeats the last round
      await tester.tap(find.byKey(const ValueKey('rl_rebet')));
      await tester.pump();
      expect(playWallet.coins, 9990 + rouletteReturn({'red': 10}, result) - 10);
      await tester.tap(find.byKey(const ValueKey('rl_clear')));
      await tester.pump();
    });

    testWidgets('poker: deal, hold, draw pays according to the table', (tester) async {
      await _show(tester, VideoPokerScreen(rng: Random(11)));
      await tester.tap(find.byKey(const ValueKey('vp_action')));
      await tester.pump();
      expect(playWallet.coins, 9990);
      await tester.tap(find.byKey(const ValueKey('card_0')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('held_0')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('card_0')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('held_0')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('vp_action'))); // DRAW
      await tester.pump(const Duration(milliseconds: 300));
      expect(playWallet.coins, greaterThanOrEqualTo(9990));
      expect(find.text('DEAL'), findsOneWidget);
    });

    testWidgets('fishing: a shot costs the bet', (tester) async {
      await _show(tester, FishingGameScreen(game: gameById('dragon_fishing'), rng: Random(2)));
      await tester.pump(const Duration(milliseconds: 500));
      final spot = tester.getBottomLeft(find.byKey(const ValueKey('fish_arena'))) + const Offset(6, -6); // far corner, almost surely empty water
      await tester.tapAt(spot);
      await tester.pump();
      expect(playWallet.coins, lessThanOrEqualTo(9990 + 10 * 50));
      expect(playWallet.coins, isNot(10000));
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('celebration + launch', () {
    test('win tiers follow the multiple of the stake', () {
      expect(winTierFor(15, 10), WinTier.nice);
      expect(winTierFor(50, 10), WinTier.big);
      expect(winTierFor(200, 10), WinTier.mega);
      expect(winTierFor(1000, 10), WinTier.jackpot);
      expect(winTierFor(5, 0), WinTier.nice);
    });

    testWidgets('celebration counts up, shows the greeting and closes by itself', (tester) async {
      await _show(tester, Builder(builder: (context) => Scaffold(body: Center(child: TextButton(onPressed: () => showWinCelebration(context, amount: 1200, bet: 10, subtitle: 'Test hand'), child: const Text('go'))))));
      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('MEGA WIN!'), findsNothing); // 120x -> jackpot
      expect(find.text('JACKPOT!'), findsOneWidget);
      expect(find.text('Congratulations!'), findsNothing);
      expect(find.text('You are a KING!'), findsOneWidget);
      expect(find.text('Test hand'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1600));
      expect(tester.widget<Text>(find.byKey(const ValueKey('win_amount'))).data, '+1,200');
      await _drain(tester);
      expect(find.text('JACKPOT!'), findsNothing);
    });

    testWidgets('tapping the celebration dismisses it', (tester) async {
      await _show(tester, Builder(builder: (context) => Scaffold(body: Center(child: TextButton(onPressed: () => showWinCelebration(context, amount: 30, bet: 10), child: const Text('go'))))));
      await tester.tap(find.text('go'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('NICE WIN!'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('win_title')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('NICE WIN!'), findsNothing);
    });

    testWidgets('splash shows the logo, then hands over to the lobby with Sign in / Sign up', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      auth.signOut();
      await tester.pumpWidget(const BetWin999App());
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('PLAY · ENJOY · WIN'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 3000)); // splash runs out
      await tester.pump(const Duration(milliseconds: 800)); // cross-fade
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.byKey(const ValueKey('guest_signin')), findsOneWidget);
      expect(find.byKey(const ValueKey('guest_signup')), findsOneWidget);
    });
  });

  group('Super Ace', () {
    test('registry opens the card slot for super_ace only', () {
      expect(playScreenFor(gameById('super_ace')), isA<SuperAceScreen>());
      expect(playScreenFor(gameById('mega_ace')), isA<SlotGameScreen>());
    });

    Future<void> playOut(WidgetTester tester) async {
      for (var i = 0; i < 2400; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        final b = tester.widget<SaSpinButton>(find.byKey(const ValueKey('sa_spin')));
        if (b.onTap != null) return;
      }
      fail('the spin never finished');
    }

    /// The screen draws its starting board from the engine first, then the paid spin: replay exactly that to know what it will pay.
    SpinSession expectedFor(int seed) {
      final e = SuperAceEngine(Random(seed));
      e.freshGrid();
      return playSession(e, 20);
    }

    Future<void> spinAndCheck(WidgetTester tester, int seed) async {
      final expected = expectedFor(seed);
      await _show(tester, SuperAceScreen(game: gameById('super_ace'), rng: Random(seed), intro: false));
      expect(find.byKey(const ValueKey('sa_board')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('sa_spin')));
      await tester.pump();
      expect(playWallet.coins, 9980); // the bet is taken at once
      await playOut(tester);
      await _drain(tester);
      await playOut(tester);
      expect(playWallet.coins, 9980 + expected.total);
      expect(find.byKey(const ValueKey('sa_board')), findsOneWidget);
    }

    testWidgets('a winning spin plays out card by card and pays exactly what the engine says', (tester) async {
      var seed = 1;
      while (true) {
        final s = expectedFor(seed);
        if (!s.main.triggersFree && s.total > 0 && s.main.steps.length >= 3) break;
        seed++;
      }
      await spinAndCheck(tester, seed);
    });

    testWidgets('a free-spins spin shows the banner, runs every free spin and pays in full', (tester) async {
      var seed = 1;
      while (!expectedFor(seed).main.triggersFree) {
        seed++;
      }
      await _show(tester, SuperAceScreen(game: gameById('super_ace'), rng: Random(seed), intro: false));
      final expected = expectedFor(seed);
      await tester.tap(find.byKey(const ValueKey('sa_spin')));
      var sawBanner = false, sawRibbon = false;
      for (var i = 0; i < 4000; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        if (find.byKey(const ValueKey('sa_banner')).evaluate().isNotEmpty) sawBanner = true;
        if (find.textContaining('FREE GAMES 1 /').evaluate().isNotEmpty) sawRibbon = true;
        if (tester.widget<SaSpinButton>(find.byKey(const ValueKey('sa_spin'))).onTap != null) break;
      }
      await _drain(tester);
      expect(sawBanner, isTrue);
      expect(sawRibbon, isTrue);
      expect(playWallet.coins, 10000 - 20 + expected.total);
    });
  });
}
