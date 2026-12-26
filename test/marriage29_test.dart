import 'package:flutter_test/flutter_test.dart';
import 'package:king_games/bw/games/cards_engine.dart';
import 'package:king_games/bw/games/marriage29_engine.dart';
import 'package:king_games/bw/games/marriage29_game.dart';
import 'package:king_games/bw/games/play_kit.dart';
import 'package:king_games/bw/theme/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Plays whole deals with the computer on every seat.
void playDeal(Marriage29 g) {
  var guard = 0;
  while (g.phase == M29Phase.bidding && guard++ < 50) {
    final p = g.bidTurn;
    g.placeBid(p, g.aiBid(p));
  }
  if (g.phase == M29Phase.trump) g.chooseTrump(g.aiTrump(g.bidder));
  while (g.phase == M29Phase.playing && guard++ < 200) {
    if (g.trickComplete) {
      g.resolveTrick();
      continue;
    }
    final p = g.turn;
    final c = g.aiCard(p);
    expect(g.canPlay(p, c), isTrue, reason: 'computer played an illegal card');
    g.playCard(p, c);
  }
}

void main() {
  setUp(BestScores.reset);

  group('Marriage 29 rules', () {
    test('32 cards are dealt in two steps and the points add up to 29', () {
      for (var seed = 0; seed < 60; seed++) {
        final g = Marriage29(seed);
        expect(g.hands.every((h) => h.length == 4), isTrue);
        final all = [for (final h in g.hands) ...h];
        expect(all.toSet().length, 16);
        var guard = 0;
        while (g.phase == M29Phase.bidding && guard++ < 50) {
          g.placeBid(g.bidTurn, g.aiBid(g.bidTurn));
        }
        if (g.phase == M29Phase.bidding) continue; // everyone passed: redealt
        expect(g.phase, M29Phase.trump);
        g.chooseTrump(g.aiTrump(g.bidder));
        expect(g.hands.every((h) => h.length == 8), isTrue);
        expect({for (final h in g.hands) ...h}.length, 32);
        while (g.phase == M29Phase.playing) {
          if (g.trickComplete) {
            g.resolveTrick();
            continue;
          }
          g.playCard(g.turn, g.aiCard(g.turn));
        }
        expect(g.phase, M29Phase.over);
        expect(g.teamPoints[0] + g.teamPoints[1], 29, reason: 'seed $seed');
        expect(g.teamTricks[0] + g.teamTricks[1], 8);
      }
    });

    test('the computer never breaks the follow-suit rule over many full matches', () {
      for (var seed = 0; seed < 25; seed++) {
        final g = Marriage29(seed);
        var deals = 0;
        while (g.matchWinner == null && deals++ < 40) {
          playDeal(g);
          if (g.phase == M29Phase.over && g.matchWinner == null) g.nextDeal();
        }
        expect(g.matchWinner, isNotNull, reason: 'seed $seed should end');
      }
    });

    test('trick winner: highest trump, else highest card of the suit led (J, 9, A, 10, K, Q, 8, 7)', () {
      final g = Marriage29(3);
      g.phase = M29Phase.playing;
      g.trump = 1;
      g.trick
        ..clear()
        ..addAll([(0, const PlayingCard(0, 1)), (1, const PlayingCard(0, 11)), (2, const PlayingCard(2, 11)), (3, const PlayingCard(0, 9))]);
      expect(g.trickLeader.$1, 1); // jack of spades beats 9 and ace; the diamond jack is off suit
      g.trick.add((0, const PlayingCard(1, 7)));
      expect(g.trickLeader.$1, 0); // any trump wins
    });

    test('bidding: bids must rise, everyone passing means a new deal', () {
      final g = Marriage29(5);
      final first = g.bidTurn;
      g.placeBid(first, 16);
      expect(g.canBid(16), isFalse);
      expect(g.canBid(17), isTrue);
      expect(g.canBid(29), isFalse);
      var r = M29BidResult.next;
      for (var i = 0; i < 3; i++) {
        r = g.placeBid(g.bidTurn, 0);
      }
      expect(r, M29BidResult.bidWon);
      expect(g.bidder, first);

      final h = Marriage29(6);
      for (var i = 0; i < 4; i++) {
        r = h.placeBid(h.bidTurn, 0);
      }
      expect(r, M29BidResult.redeal);
      expect(h.phase, M29Phase.bidding);
      expect(h.redeals, 1);
    });

    test('a marriage moves the target by 4 for whichever team declares it', () {
      final g = Marriage29(1);
      g.bid = 18;
      g.bidder = 0;
      expect(g.liveTarget, 18);
      g.marriage[0] = true;
      expect(g.liveTarget, 14);
      g.marriage[1] = true;
      expect(g.liveTarget, 18);
      g.marriage[0] = false;
      expect(g.liveTarget, 22);
    });
  });

  group('Marriage 29 screen', () {
    testWidgets('a person can bid, name trump and play a whole deal against the computer', (t) async {
      t.view.physicalSize = const Size(1080, 2200);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(theme: buildBwTheme(Brightness.dark), home: const Marriage29GameScreen(seed: 2)));
      final s = t.state<Marriage29GameState>(find.byType(Marriage29Game));
      var guard = 0;
      while (s.game.phase != M29Phase.over && guard++ < 600) {
        await t.pump(const Duration(milliseconds: 400));
        final g = s.game;
        if (g.phase == M29Phase.bidding && g.bidTurn == 0) {
          if (g.canBid(16) && guard.isEven) {
            await t.tap(find.byKey(const ValueKey('m29_bid_16')));
          } else {
            await t.tap(find.byKey(const ValueKey('m29_pass')));
          }
        } else if (g.phase == M29Phase.trump && g.bidder == 0) {
          await t.tap(find.byKey(const ValueKey('m29_trump_0')));
        } else if (g.phase == M29Phase.playing && g.turn == 0 && !g.trickComplete) {
          final i = g.hands[0].indexOf(g.legal(0).first);
          await t.tap(find.byKey(ValueKey('m29_hand_$i')));
        }
      }
      expect(s.game.phase, M29Phase.over);
      expect(s.game.teamPoints[0] + s.game.teamPoints[1], 29);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('result_card')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('play_again')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('result_card')), findsNothing);
    });
  });
}
