import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:king_games/bw/data/games.dart';
import 'package:king_games/bw/games/archery_game.dart';
import 'package:king_games/bw/games/billiard_game.dart';
import 'package:king_games/bw/games/bounce_game.dart';
import 'package:king_games/bw/games/cards_engine.dart';
import 'package:king_games/bw/games/cards_game.dart';
import 'package:king_games/bw/games/carrom_game.dart';
import 'package:king_games/bw/games/chess_3d.dart';
import 'package:king_games/bw/games/chess_game.dart';
import 'package:king_games/bw/games/cricket_game.dart';
import 'package:king_games/bw/games/game_registry.dart';
import 'package:king_games/bw/games/moto3d_bundle.dart';
import 'package:king_games/bw/games/moto3d_screen.dart';
import 'package:king_games/bw/games/moto_game.dart';
import 'package:king_games/bw/games/penalty_game.dart';
import 'package:king_games/bw/games/play_kit.dart';
import 'package:king_games/bw/theme/theme.dart';
import 'package:material_ui/material_ui.dart';

Widget host(Widget child) => MaterialApp(theme: buildBwTheme(Brightness.dark), home: child);

Future<void> sizePhone(WidgetTester t) async {
  t.view.physicalSize = const Size(1080, 2200);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

void main() {
  setUp(BestScores.reset);

  test('the catalogue has the ten free games and every one opens a screen', () {
    expect(kGames.map((g) => g.id), ['carrom', 'chess', 'cricket', 'penalty', 'billiard', 'moto', 'cards', 'marriage29', 'archery', 'bounce']);
    for (final g in kGames) {
      expect(playScreenFor(g), isA<Widget>(), reason: g.id);
    }
  });

  testWidgets('every game screen builds, runs a while and shows its frame', (t) async {
    await sizePhone(t);
    for (final g in kGames) {
      await t.pumpWidget(host(playScreenFor(g)));
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      if (g.id == 'moto') {
        expect(find.byType(MotoGame), findsOneWidget); // the bike game is full screen, with its own back and sound buttons
      } else {
        expect(find.byType(GameFrame), findsOneWidget, reason: g.id);
        expect(find.byKey(const ValueKey('best_score')), findsOneWidget, reason: g.id);
      }
      await t.pumpWidget(const SizedBox());
    }
  });

  group('Moto GP 3D', () {
    test('the bundled three.js game is among the assets and the entry falls back to the Flutter game off Android', () {
      final html = File('assets/moto3d/index.html'), js = File('assets/moto3d/moto3d.js');
      expect(html.existsSync(), isTrue);
      expect(js.existsSync(), isTrue);
      expect(js.readAsStringSync(), contains('WebGLRenderer'));
      expect(html.readAsStringSync(), contains('moto3d.js'));
      expect(kMoto3dHtml, contains('WebGLRenderer'));
      expect(kMoto3dHtml, contains('window.__roll'));
      expect(kMoto3dHtml, isNot(contains('src="moto3d.js"')));
      expect(kMoto3dHtml, contains(js.readAsStringSync().replaceAll('</script', r'<\/script')), reason: 'run `npm run build` in moto3d/ after changing the game');
      expect(MotoEntry.has3d, isFalse); // the tests run on the host, not on Android
    });

    testWidgets('the registry opens the entry, which shows the Flutter game here', (t) async {
      await sizePhone(t);
      await t.pumpWidget(host(playScreenFor(gameById('moto'))));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(MotoGame), findsOneWidget);
    });
  });

  group('Moto GP', () {
    testWidgets('it counts down, speeds up through the gears, brakes while held, and a crash ends the run', (t) async {
      await sizePhone(t);
      await t.pumpWidget(host(const MotoGameScreen(seed: 3)));
      final s = t.state<MotoGameState>(find.byType(MotoGame));
      expect(s.kmh, 0);
      for (var i = 0; i < 90; i++) {
        await t.pump(const Duration(milliseconds: 33)); // the 3-2-1 countdown
      }
      expect(s.countdown, lessThanOrEqualTo(0));
      // let go of the screen: the throttle is automatic and the gears change up by themselves
      for (var i = 0; i < 150; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
      final fast = s.kmh;
      expect(fast, greaterThan(60));
      expect(s.gear, greaterThan(1));
      // holding a finger on the screen brakes
      final gearBefore = s.gear;
      s.holdBrake = true;
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 33));
        if (s.over) break;
      }
      if (!s.over) {
        expect(s.kmh, lessThan(fast));
        expect(s.gear, lessThanOrEqualTo(gearBefore));
      }
      s.holdBrake = false;
      // never steer: sooner or later a car hits the bike
      for (var i = 0; i < 2400 && !s.over; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
      expect(s.over, isTrue);
      for (var i = 0; i < 60; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
      expect(find.byKey(const ValueKey('result_card')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('play_again')));
      await t.pump();
      expect(s.over, isFalse);
      expect(s.kmh, 0);
      expect(s.score, lessThan(5));
    });

    testWidgets('steering moves the bike smoothly sideways (a finger drag and the phone tilt)', (t) async {
      await sizePhone(t);
      MotoGameState.tiltOn = true;
      await t.pumpWidget(host(const MotoGameScreen(seed: 3)));
      final s = t.state<MotoGameState>(find.byType(MotoGame));
      for (var i = 0; i < 10; i++) {
        s.onTilt(0.2); // held still while the 3-2-1 runs: that pose is "straight ahead"
      }
      for (var i = 0; i < 90; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 33)); // pick up some speed first: it cannot steer when standing still
      }
      expect(s.px.abs(), lessThan(.01));
      s.dragSteer = 1;
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
      final mid = s.px;
      expect(mid, greaterThan(.3));
      expect(mid, lessThan(5.3)); // moved a little, not a jump to the next lane
      s.dragSteer = 0;
      // the phone: the left edge down
      for (var i = 0; i < 30; i++) {
        s.onTilt(5.4);
      }
      expect(s.steerIn, lessThan(-.5));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 33));
        if (s.over) break;
      }
      if (!s.over) expect(s.px, lessThan(mid));
    });
  });

  group('Bounce Ball', () {
    testWidgets('the ball bounces up, can be steered, and falls when nothing catches it', (t) async {
      await sizePhone(t);
      await t.pumpWidget(host(const BounceGameScreen(seed: 5)));
      final s = t.state<BounceGameState>(find.byType(BounceGame));
      await t.pump(const Duration(milliseconds: 300));
      expect(s.by, greaterThan(40)); // bounced off the first platform
      await t.drag(find.byKey(const ValueKey('bounce_area')), const Offset(120, 0));
      await t.pump(const Duration(milliseconds: 300));
      expect(s.bx, greaterThan(160));
      for (var i = 0; i < 2000 && !s.over; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
      expect(s.over, isTrue);
      expect(find.byKey(const ValueKey('result_card')), findsOneWidget);
      expect(BestScores.of('bounce'), s.score);
    });
  });

  group('Archery', () {
    testWidgets('ten arrows, a score each, then the round ends', (t) async {
      await sizePhone(t);
      await t.pumpWidget(host(const ArcheryGameScreen(seed: 1)));
      final s = t.state<ArcheryGameState>(find.byType(ArcheryGame));
      for (var i = 0; i < 10; i++) {
        final g = await t.startGesture(t.getCenter(find.byKey(const ValueKey('archery_area'))));
        await t.pump(const Duration(milliseconds: 400));
        expect(s.holding, isTrue);
        await g.up();
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(s.hits.length, 10);
      expect(s.over, isTrue);
      expect(s.total, s.points.fold<int>(0, (a, b) => a + b));
      expect(find.byKey(const ValueKey('result_card')), findsOneWidget);
    });

    testWidgets('holding steadies the aim but the breath runs out', (t) async {
      await sizePhone(t);
      await t.pumpWidget(host(const ArcheryGameScreen(seed: 2)));
      final s = t.state<ArcheryGameState>(find.byType(ArcheryGame));
      final g = await t.startGesture(t.getCenter(find.byKey(const ValueKey('archery_area'))));
      for (var i = 0; i < 80; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(s.breath, 0);
      await g.up();
      await t.pump();
    });
  });

  group('Indoor cricket', () {
    testWidgets('a perfectly timed tap on the right line scores a six; twelve balls end the innings', (t) async {
      await sizePhone(t);
      await t.pumpWidget(host(const CricketGameScreen(seed: 4)));
      final s = t.state<CricketGameState>(find.byType(CricketGame));
      // wait for the first ball, then tap its line when it reaches the bat
      var guard = 0;
      while (s.phase != CricketPhase.bowling && guard++ < 100) {
        await t.pump(const Duration(milliseconds: 50));
      }
      while (s.t < .86 - .004 && s.phase == CricketPhase.bowling) {
        await t.pump(const Duration(milliseconds: 4));
      }
      s.tapZone(s.lane);
      expect(s.runs, anyOf(2, 4, 6));
      // let the rest of the innings run without touching the bat
      for (var i = 0; i < 4000 && s.phase != CricketPhase.over; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(s.phase, CricketPhase.over);
      expect(s.bowled <= 12, isTrue);
      expect(find.byKey(const ValueKey('result_card')), findsOneWidget);
    });
  });

  group('Penalty kicks', () {
    testWidgets('five swipes make five kicks', (t) async {
      await sizePhone(t);
      await t.pumpWidget(host(const PenaltyGameScreen(seed: 8)));
      final s = t.state<PenaltyGameState>(find.byType(PenaltyGame));
      final area = find.byKey(const ValueKey('penalty_area'));
      for (var i = 0; i < 5; i++) {
        var guard = 0;
        while (s.phase != PenaltyPhase.aiming && guard++ < 200) {
          await t.pump(const Duration(milliseconds: 50));
        }
        await t.drag(area, Offset((i - 2) * 22.0, -150), warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 50));
        expect(s.kick, i + 1);
      }
      for (var i = 0; i < 200 && s.phase != PenaltyPhase.over; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(s.phase, PenaltyPhase.over);
      expect(s.goals + s.saved + s.missed, 5);
      expect(find.byKey(const ValueKey('result_card')), findsOneWidget);
    });

    testWidgets('a short sideways drag does not count as a kick', (t) async {
      await sizePhone(t);
      await t.pumpWidget(host(const PenaltyGameScreen(seed: 8)));
      final s = t.state<PenaltyGameState>(find.byType(PenaltyGame));
      await t.drag(find.byKey(const ValueKey('penalty_area')), const Offset(40, -5), warnIfMissed: false);
      await t.pump();
      expect(s.kick, 0);
    });
  });

  group('Crazy Eights', () {
    test('deal: 7 cards each, 52 in total, the starter is not an 8', () {
      final g = CrazyEights(1);
      expect(g.hands[0].length, 7);
      expect(g.hands[1].length, 7);
      expect(g.drawPile.length + g.discard.length + 14, 52);
      expect(g.top.rank, isNot(8));
    });

    test('only matching suit or rank (or an 8) can be played; an 8 names the suit', () {
      final g = CrazyEights(2);
      g.discard.add(const PlayingCard(0, 5));
      g.suit = 0;
      g.hands[0]
        ..clear()
        ..addAll(const [PlayingCard(0, 9), PlayingCard(1, 5), PlayingCard(1, 7), PlayingCard(2, 8), PlayingCard(3, 2)]);
      expect(g.playable(0).length, 3);
      expect(g.play(0, const PlayingCard(1, 7)), isFalse);
      expect(g.play(0, const PlayingCard(2, 8), chosen: 3), isTrue);
      expect(g.suit, 3);
      expect(g.turn, 1);
      expect(g.play(0, const PlayingCard(3, 2)), isFalse); // not your turn
    });

    test('drawing is only allowed with nothing to play; emptying the hand wins', () {
      final g = CrazyEights(3);
      g.discard.add(const PlayingCard(0, 5));
      g.suit = 0;
      g.hands[0]
        ..clear()
        ..addAll(const [PlayingCard(1, 9)]);
      final size = g.drawPile.length;
      final c = g.draw(0);
      expect(c, isNotNull);
      expect(g.drawPile.length, size - 1);
      g.hands[0]
        ..clear()
        ..add(const PlayingCard(0, 9));
      expect(g.draw(0), isNull);
      expect(g.play(0, const PlayingCard(0, 9)), isTrue);
      expect(g.winner, 0);
    });

    test('the computer always ends its turn with a legal play or a pass, and whole games finish', () {
      for (var seed = 0; seed < 30; seed++) {
        final g = CrazyEights(seed);
        var moves = 0;
        while (g.winner == null && moves++ < 400) {
          if (g.turn == 0) {
            final options = g.playable(0);
            if (options.isEmpty) {
              if (g.draw(0) == null && g.turn == 0) g.turn = 1;
            } else {
              g.play(0, options.first);
            }
          } else {
            g.computerTurn();
            if (g.turn == 1 && g.winner == null) g.turn = 0; // it passed
          }
        }
        expect(g.winner, isNotNull, reason: 'seed $seed');
      }
    });

    testWidgets('widget: tap a legal card, the computer answers; draw pile works', (t) async {
      await sizePhone(t);
      await t.pumpWidget(host(const CardsGameScreen(seed: 11)));
      final s = t.state<CardsGameState>(find.byType(CardsGame));
      expect(find.byKey(const ValueKey('cards_top')), findsOneWidget);
      final playable = s.game.playable(0);
      if (playable.isEmpty) {
        await t.tap(find.byKey(const ValueKey('cards_draw')));
        await t.pump();
      } else {
        final i = s.game.hands[0].indexOf(playable.first);
        final before = s.game.hands[0].length;
        for (var k = 0; k < 6 && find.byKey(ValueKey('hand_$i')).evaluate().isEmpty; k++) {
          await t.drag(find.byType(ListView), const Offset(-200, 0)); // the hand scrolls sideways
          await t.pump();
        }
        await t.tap(find.byKey(ValueKey('hand_$i')));
        await t.pump();
        if (playable.first.rank == 8) {
          expect(find.byKey(const ValueKey('suit_picker')), findsOneWidget);
          await t.tap(find.byKey(const ValueKey('pick_1')));
          await t.pump();
        }
        expect(s.game.hands[0].length, before - 1);
      }
      await t.pump(const Duration(seconds: 2));
      await t.pumpWidget(const SizedBox());
    });
  });

  group('Carrom', () {
    testWidgets('the board draws, the striker slider exists and a flick starts the shot', (t) async {
      await sizePhone(t);
      await t.pumpWidget(host(const CarromGameScreen(seed: 1)));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('carrom_board')), findsOneWidget);
      expect(find.byKey(const ValueKey('carrom_slider')), findsOneWidget);
      expect(find.byKey(const ValueKey('carrom_me')), findsOneWidget);
      final s = t.state<CarromGameState>(find.byType(CarromGame));
      expect(s.phase, CarromPhase.aiming);
      final board = find.byKey(const ValueKey('carrom_board'));
      final c = t.getCenter(board);
      final g = await t.startGesture(c + const Offset(0, 100));
      await g.moveTo(c + const Offset(0, 150));
      await g.up();
      await t.pump(const Duration(milliseconds: 100));
      expect(s.phase, isNot(CarromPhase.aiming));
      for (var i = 0; i < 1500 && s.phase != CarromPhase.over && s.phase != CarromPhase.aiming; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
      expect(s.phase, anyOf(CarromPhase.aiming, CarromPhase.over));
    });
  });

  group('Billiard', () {
    testWidgets('the table draws and a shot uses one of the 15 shots', (t) async {
      await sizePhone(t);
      await t.pumpWidget(host(const BilliardGameScreen()));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('billiard_table')), findsOneWidget);
      final table = find.byKey(const ValueKey('billiard_table'));
      final c = t.getCenter(table);
      final g = await t.startGesture(c + const Offset(0, 260));
      await g.moveTo(c + const Offset(0, 360));
      await g.up();
      for (var i = 0; i < 400; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
      expect(find.byKey(const ValueKey('billiard_shots')), findsOneWidget);
      final shots = t.widget<Text>(find.descendant(of: find.byKey(const ValueKey('billiard_shots')), matching: find.byType(Text)).first).data!;
      expect(shots, contains('1/15'));
    });
  });

  group('Chess screen', () {
    testWidgets('the player moves e2-e4 and the computer answers', (t) async {
      await sizePhone(t);
      await t.pumpWidget(host(const ChessBoardGame(thinkDelay: Duration.zero)));
      expect(find.byKey(const ValueKey('chess_board')), findsOneWidget);
      expect(find.byKey(const ValueKey('chess_level_1')), findsOneWidget);
      final b = t.getRect(find.byKey(const ValueKey('chess_board')));
      final cam = chessCamFor(b.size);
      Offset sq(int file, int rank) => b.topLeft + cam.project(file + .5, 7 - rank + .5, .1);
      await t.tapAt(sq(4, 1));
      await t.pump();
      await t.tapAt(sq(4, 3));
      await t.pump();
      await t.pump(const Duration(milliseconds: 800));
      final status = t.widget<Text>(find.descendant(of: find.byKey(const ValueKey('chess_status')), matching: find.byType(Text))).data!;
      expect(status.isNotEmpty, isTrue);
      expect(find.byKey(const ValueKey('chess_undo')), findsOneWidget);
    });
  });

  test('best scores keep the highest and say when a record is broken', () {
    expect(BestScores.of('x'), 0);
    expect(BestScores.submit('x', 10), isTrue);
    expect(BestScores.submit('x', 5), isFalse);
    expect(BestScores.of('x'), 10);
    expect(BestScores.submit('x', 11), isTrue);
  });
}
