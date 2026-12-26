import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:king_games/bw/games/chess_engine.dart';

void main() {
  group('move generator (perft counts from the chess programming wiki)', () {
    test('start position', () {
      final p = ChessPos.start();
      expect(p.perft(1), 20);
      expect(p.perft(2), 400);
      expect(p.perft(3), 8902);
    });

    test('start position, 4 plies', () {
      expect(ChessPos.start().perft(4), 197281);
    });

    test('Kiwipete: castling, en passant, promotions and pins', () {
      final p = ChessPos.fromFen('r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1');
      expect(p.perft(1), 48);
      expect(p.perft(2), 2039);
      expect(p.perft(3), 97862);
    });

    test('position 3 (en passant with a rook behind it)', () {
      final p = ChessPos.fromFen('8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1');
      expect(p.perft(1), 14);
      expect(p.perft(2), 191);
      expect(p.perft(3), 2812);
    });
  });

  group('game end', () {
    test('fool\'s mate is checkmate', () {
      var p = ChessPos.start();
      for (final m in ['f2f3', 'e7e5', 'g2g4', 'd8h4']) {
        p = p.apply(p.legalMoves().firstWhere((x) => x.uci == m));
      }
      expect(p.status, ChessStatus.checkmate);
      expect(p.inCheck(true), isTrue);
    });

    test('stalemate', () {
      expect(ChessPos.fromFen('7k/5Q2/6K1/8/8/8/8/8 b - - 0 1').status, ChessStatus.stalemate);
    });

    test('king against king is a draw', () {
      expect(ChessPos.fromFen('8/8/4k3/8/8/3K4/8/8 w - - 0 1').status, ChessStatus.drawMaterial);
    });

    test('a pawn promotes to the chosen piece', () {
      final p = ChessPos.fromFen('8/P7/8/8/8/8/8/k6K w - - 0 1');
      final ms = p.legalMoves().where((m) => m.from == 48).toList();
      expect(ms.map((m) => m.promo).toSet(), {queen, rook, bishop, knight});
      final n = p.apply(ms.firstWhere((m) => m.promo == queen));
      expect(n.board[56], queen);
    });
  });

  group('computer player', () {
    test('takes a free queen', () {
      final p = ChessPos.fromFen('4k3/8/8/3q4/8/8/8/3RK3 w - - 0 1');
      expect(chooseMove(p, 2)?.uci, 'd1d5');
    });

    test('plays mate in one at every level above beginner', () {
      final p = ChessPos.fromFen('6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1');
      expect(chooseMove(p, 3)?.uci, 'a1a8');
      expect(chooseMove(p, 2)?.uci, 'a1a8');
    });

    test('always returns a legal move, even as a beginner', () {
      final rng = math.Random(7);
      var p = ChessPos.start();
      for (var i = 0; i < 24 && p.status == ChessStatus.playing; i++) {
        final m = chooseMove(p, 1, rng)!;
        expect(p.legalMoves().contains(m), isTrue);
        p = p.apply(m);
      }
    });
  });
}
