import 'dart:math' as math;

/// Piece codes: 1 pawn, 2 knight, 3 bishop, 4 rook, 5 queen, 6 king. White is positive, black negative, 0 is empty.
/// Squares are numbered rank * 8 + file with a1 = 0 and h8 = 63.
const int pawn = 1, knight = 2, bishop = 3, rook = 4, queen = 5, king = 6;

class ChessMove {
  const ChessMove(this.from, this.to, {this.promo = 0, this.castle = false, this.ep = false});
  final int from, to;

  /// Piece type a pawn becomes (0 = none).
  final int promo;
  final bool castle, ep;

  @override
  bool operator ==(Object other) => other is ChessMove && other.from == from && other.to == to && other.promo == promo;
  @override
  int get hashCode => from * 64 * 8 + to * 8 + promo;

  String get uci => '${squareName(from)}${squareName(to)}${promo == 0 ? '' : 'nbrq'[promo - 2]}';
  @override
  String toString() => uci;
}

String squareName(int s) => '${'abcdefgh'[s % 8]}${s ~/ 8 + 1}';

enum ChessStatus { playing, checkmate, stalemate, drawMaterial, drawFifty }

const _knightD = [(1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2)];
const _kingD = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)];
const _bishopD = [(1, 1), (-1, 1), (-1, -1), (1, -1)];
const _rookD = [(1, 0), (0, 1), (-1, 0), (0, -1)];

/// A chess position with full rules: castling, en passant, promotion, check, checkmate, stalemate, the fifty-move rule and
/// dead positions with too little material.
class ChessPos {
  ChessPos._(this.board, this.whiteToMove, this.castling, this.ep, this.halfmove);

  factory ChessPos.start() => ChessPos.fromFen('rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1');

  factory ChessPos.fromFen(String fen) {
    final parts = fen.split(' ');
    final board = List<int>.filled(64, 0);
    var rank = 7, file = 0;
    for (final ch in parts[0].split('')) {
      if (ch == '/') {
        rank--;
        file = 0;
      } else if (RegExp(r'\d').hasMatch(ch)) {
        file += int.parse(ch);
      } else {
        final t = 'pnbrqk'.indexOf(ch.toLowerCase()) + 1;
        board[rank * 8 + file] = ch == ch.toUpperCase() ? t : -t;
        file++;
      }
    }
    var c = 0;
    final cs = parts.length > 2 ? parts[2] : '-';
    if (cs.contains('K')) c |= 1;
    if (cs.contains('Q')) c |= 2;
    if (cs.contains('k')) c |= 4;
    if (cs.contains('q')) c |= 8;
    var ep = -1;
    if (parts.length > 3 && parts[3] != '-') ep = (int.parse(parts[3][1]) - 1) * 8 + 'abcdefgh'.indexOf(parts[3][0]);
    return ChessPos._(board, parts[1] == 'w', c, ep, parts.length > 4 ? int.parse(parts[4]) : 0);
  }

  final List<int> board;
  final bool whiteToMove;

  /// Bits: 1 white short, 2 white long, 4 black short, 8 black long.
  final int castling;

  /// Square a pawn may capture onto en passant, or -1.
  final int ep;

  /// Plies since the last capture or pawn move.
  final int halfmove;

  int kingSquare(bool white) => board.indexOf(white ? king : -king);

  bool attacked(int sq, bool byWhite) {
    final f = sq % 8, r = sq ~/ 8;
    final s = byWhite ? 1 : -1;
    // pawns
    final pr = r + (byWhite ? -1 : 1);
    if (pr >= 0 && pr < 8) {
      for (final df in const [-1, 1]) {
        final pf = f + df;
        if (pf >= 0 && pf < 8 && board[pr * 8 + pf] == s * pawn) return true;
      }
    }
    for (final (df, dr) in _knightD) {
      final nf = f + df, nr = r + dr;
      if (nf >= 0 && nf < 8 && nr >= 0 && nr < 8 && board[nr * 8 + nf] == s * knight) return true;
    }
    for (final (df, dr) in _kingD) {
      final nf = f + df, nr = r + dr;
      if (nf >= 0 && nf < 8 && nr >= 0 && nr < 8 && board[nr * 8 + nf] == s * king) return true;
    }
    for (final (df, dr) in _bishopD) {
      var nf = f + df, nr = r + dr;
      while (nf >= 0 && nf < 8 && nr >= 0 && nr < 8) {
        final p = board[nr * 8 + nf];
        if (p != 0) {
          if (p == s * bishop || p == s * queen) return true;
          break;
        }
        nf += df;
        nr += dr;
      }
    }
    for (final (df, dr) in _rookD) {
      var nf = f + df, nr = r + dr;
      while (nf >= 0 && nf < 8 && nr >= 0 && nr < 8) {
        final p = board[nr * 8 + nf];
        if (p != 0) {
          if (p == s * rook || p == s * queen) return true;
          break;
        }
        nf += df;
        nr += dr;
      }
    }
    return false;
  }

  bool inCheck(bool white) {
    final k = kingSquare(white);
    return k >= 0 && attacked(k, !white);
  }

  List<ChessMove> _pseudo() {
    final out = <ChessMove>[];
    final w = whiteToMove;
    final s = w ? 1 : -1;
    for (var sq = 0; sq < 64; sq++) {
      final p = board[sq];
      if (p == 0 || (p > 0) != w) continue;
      final t = p.abs();
      final f = sq % 8, r = sq ~/ 8;
      if (t == pawn) {
        final dir = w ? 1 : -1;
        final startRank = w ? 1 : 6, lastRank = w ? 7 : 0;
        final nr = r + dir;
        if (nr < 0 || nr > 7) continue;
        void add(int to, {bool ep = false}) {
          if (to ~/ 8 == lastRank) {
            for (final pr in const [queen, rook, bishop, knight]) {
              out.add(ChessMove(sq, to, promo: pr));
            }
          } else {
            out.add(ChessMove(sq, to, ep: ep));
          }
        }

        if (board[nr * 8 + f] == 0) {
          add(nr * 8 + f);
          if (r == startRank && board[(r + 2 * dir) * 8 + f] == 0) out.add(ChessMove(sq, (r + 2 * dir) * 8 + f));
        }
        for (final df in const [-1, 1]) {
          final nf = f + df;
          if (nf < 0 || nf > 7) continue;
          final to = nr * 8 + nf;
          final q = board[to];
          if (q != 0 && (q > 0) != w) {
            add(to);
          } else if (to == ep) {
            add(to, ep: true);
          }
        }
      } else if (t == knight || t == king) {
        for (final (df, dr) in (t == knight ? _knightD : _kingD)) {
          final nf = f + df, nr = r + dr;
          if (nf < 0 || nf > 7 || nr < 0 || nr > 7) continue;
          final q = board[nr * 8 + nf];
          if (q == 0 || (q > 0) != w) out.add(ChessMove(sq, nr * 8 + nf));
        }
        if (t == king) {
          final home = w ? 4 : 60;
          if (sq == home && !attacked(home, !w)) {
            final shortBit = w ? 1 : 4, longBit = w ? 2 : 8;
            if (castling & shortBit != 0 &&
                board[home + 1] == 0 &&
                board[home + 2] == 0 &&
                board[home + 3] == s * rook &&
                !attacked(home + 1, !w) &&
                !attacked(home + 2, !w)) {
              out.add(ChessMove(sq, home + 2, castle: true));
            }
            if (castling & longBit != 0 &&
                board[home - 1] == 0 &&
                board[home - 2] == 0 &&
                board[home - 3] == 0 &&
                board[home - 4] == s * rook &&
                !attacked(home - 1, !w) &&
                !attacked(home - 2, !w)) {
              out.add(ChessMove(sq, home - 2, castle: true));
            }
          }
        }
      } else {
        final dirs = t == bishop ? _bishopD : (t == rook ? _rookD : [..._bishopD, ..._rookD]);
        for (final (df, dr) in dirs) {
          var nf = f + df, nr = r + dr;
          while (nf >= 0 && nf < 8 && nr >= 0 && nr < 8) {
            final q = board[nr * 8 + nf];
            if (q == 0) {
              out.add(ChessMove(sq, nr * 8 + nf));
            } else {
              if ((q > 0) != w) out.add(ChessMove(sq, nr * 8 + nf));
              break;
            }
            nf += df;
            nr += dr;
          }
        }
      }
    }
    return out;
  }

  /// Plays [m] (assumed pseudo-legal) and returns the new position.
  ChessPos apply(ChessMove m) {
    final b = List<int>.of(board);
    final p = b[m.from];
    final t = p.abs();
    final w = p > 0;
    var cap = b[m.to];
    b[m.to] = m.promo != 0 ? (w ? m.promo : -m.promo) : p;
    b[m.from] = 0;
    if (m.ep) {
      b[m.to + (w ? -8 : 8)] = 0;
      cap = 1;
    }
    if (m.castle) {
      if (m.to > m.from) {
        b[m.from + 1] = b[m.from + 3];
        b[m.from + 3] = 0;
      } else {
        b[m.from - 1] = b[m.from - 4];
        b[m.from - 4] = 0;
      }
    }
    var c = castling;
    if (t == king) c &= w ? ~3 : ~12;
    for (final sq in [m.from, m.to]) {
      if (sq == 0) c &= ~2;
      if (sq == 7) c &= ~1;
      if (sq == 56) c &= ~8;
      if (sq == 63) c &= ~4;
    }
    var nep = -1;
    if (t == pawn && (m.to - m.from).abs() == 16) nep = (m.from + m.to) ~/ 2;
    return ChessPos._(b, !whiteToMove, c, nep, (t == pawn || cap != 0) ? 0 : halfmove + 1);
  }

  List<ChessMove> legalMoves() {
    final out = <ChessMove>[];
    for (final m in _pseudo()) {
      final n = apply(m);
      if (!n.inCheck(whiteToMove)) out.add(m);
    }
    return out;
  }

  List<ChessMove> legalFrom(int sq) => [for (final m in legalMoves()) if (m.from == sq) m];

  bool get _deadMaterial {
    var minors = 0;
    for (final p in board) {
      final t = p.abs();
      if (t == pawn || t == rook || t == queen) return false;
      if (t == knight || t == bishop) minors++;
    }
    return minors <= 1;
  }

  ChessStatus get status {
    final moves = legalMoves();
    if (moves.isEmpty) return inCheck(whiteToMove) ? ChessStatus.checkmate : ChessStatus.stalemate;
    if (_deadMaterial) return ChessStatus.drawMaterial;
    if (halfmove >= 100) return ChessStatus.drawFifty;
    return ChessStatus.playing;
  }

  /// Number of leaf positions [depth] plies ahead (used by the tests to prove the move generator).
  int perft(int depth) {
    if (depth == 0) return 1;
    var n = 0;
    for (final m in legalMoves()) {
      n += depth == 1 ? 1 : apply(m).perft(depth - 1);
    }
    return n;
  }
}

// ---------------------------------------------------------------- computer player

const _value = [0, 100, 320, 330, 500, 900, 0];

/// Larger than any score. (Not `1 << 30`: shifts are 32-bit unsigned in the web build, which flips the sign.)
const _inf = 1000000000;

int _evaluate(ChessPos pos) {
  var s = 0;
  for (var sq = 0; sq < 64; sq++) {
    final p = pos.board[sq];
    if (p == 0) continue;
    final t = p.abs();
    final f = sq % 8, r = sq ~/ 8;
    final rr = p > 0 ? r : 7 - r; // rank from the owner's side
    var v = _value[t];
    final centre = 3.5 - ((f - 3.5).abs() + (rr - 3.5).abs()) / 2; // 0..3
    if (t == pawn) {
      v += rr * 6 + (f == 3 || f == 4 ? rr * 3 : 0);
    } else if (t == knight || t == bishop) {
      v += (centre * 9).round();
    } else if (t == queen) {
      v += (centre * 2).round();
    } else if (t == king) {
      v += rr == 0 ? 12 : -rr * 8; // keep the king at home
    }
    s += p > 0 ? v : -v;
  }
  return s;
}

int _search(ChessPos pos, int depth, int alpha, int beta) {
  if (depth == 0) return pos.whiteToMove ? _evaluate(pos) : -_evaluate(pos);
  final moves = pos.legalMoves();
  if (moves.isEmpty) return pos.inCheck(pos.whiteToMove) ? -100000 - depth : 0;
  moves.sort((a, b) => _order(pos, b).compareTo(_order(pos, a)));
  var best = -_inf;
  for (final m in moves) {
    final v = -_search(pos.apply(m), depth - 1, -beta, -alpha);
    if (v > best) best = v;
    if (best > alpha) alpha = best;
    if (alpha >= beta) break;
  }
  return best;
}

int _order(ChessPos pos, ChessMove m) {
  final cap = pos.board[m.to].abs();
  return (cap != 0 ? 10 * _value[cap] - _value[pos.board[m.from].abs()] : 0) + (m.promo != 0 ? 800 : 0);
}

/// The computer's move. [level] 1 = beginner (often random), 2 = casual, 3 = tough. Returns null when there is no legal move.
ChessMove? chooseMove(ChessPos pos, int level, [math.Random? rng]) {
  final moves = pos.legalMoves();
  if (moves.isEmpty) return null;
  final r = rng ?? math.Random();
  if (level <= 1 && r.nextDouble() < .45) return moves[r.nextInt(moves.length)];
  final depth = level >= 3 ? 3 : (level == 2 ? 2 : 1);
  moves.sort((a, b) => _order(pos, b).compareTo(_order(pos, a)));
  ChessMove? best;
  var bestV = -_inf;
  for (final m in moves) {
    final v = -_search(pos.apply(m), depth - 1, -_inf, -bestV) + (level <= 2 ? r.nextInt(14) : 0);
    if (v > bestV) {
      bestV = v;
      best = m;
    }
  }
  return best;
}
