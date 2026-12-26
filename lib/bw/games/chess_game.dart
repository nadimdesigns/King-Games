import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import '../widgets/tap.dart';
import 'chess_engine.dart';
import 'play_kit.dart';

const _light = Color(0xFFF1DDB5);
const _dark = Color(0xFFA9613F);

/// Chess against the computer: you are white. Full rules (castling, en passant, check, mate, stalemate); pawns reaching the far
/// rank become queens.
class ChessGameScreen extends StatelessWidget {
  const ChessGameScreen({super.key});
  @override
  Widget build(BuildContext context) => GameFrame(
        id: 'chess',
        title: context.tr('Chess', 'দাবা'),
        hint: context.tr('Tap a piece, then tap where it should go. You play white.', 'গুটিতে ট্যাপ করুন, তারপর গন্তব্যে ট্যাপ করুন। আপনি সাদা।'),
        child: const ChessBoardGame(),
      );
}

class ChessBoardGame extends StatefulWidget {
  const ChessBoardGame({super.key, this.startFen, this.thinkDelay = const Duration(milliseconds: 450)});

  /// Starts from this position instead of the normal one (tests).
  final String? startFen;
  final Duration thinkDelay;
  @override
  State<ChessBoardGame> createState() => _ChessBoardGameState();
}

class _ChessBoardGameState extends State<ChessBoardGame> {
  late ChessPos _pos;
  final List<ChessPos> _history = [];
  final List<ChessMove?> _moves = [];
  int? _selected;
  List<ChessMove> _targets = const [];
  ChessMove? _last;
  int _level = 2;
  bool _thinking = false;
  ChessStatus _status = ChessStatus.playing;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    _timer?.cancel();
    _pos = widget.startFen == null ? ChessPos.start() : ChessPos.fromFen(widget.startFen!);
    _history.clear();
    _moves.clear();
    _selected = null;
    _targets = const [];
    _last = null;
    _thinking = false;
    _status = ChessStatus.playing;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tap(int sq) {
    if (_thinking || _status != ChessStatus.playing || !_pos.whiteToMove) return;
    final move = _targets.where((m) => m.to == sq && (m.promo == 0 || m.promo == queen)).toList();
    if (_selected != null && move.isNotEmpty) {
      _play(move.first);
      return;
    }
    final p = _pos.board[sq];
    if (p > 0) {
      setState(() {
        _selected = sq;
        _targets = _pos.legalFrom(sq);
      });
    } else {
      setState(() {
        _selected = null;
        _targets = const [];
      });
    }
  }

  void _play(ChessMove m) {
    final capture = _pos.board[m.to] != 0 || m.ep;
    _history.add(_pos);
    _moves.add(_last);
    setState(() {
      _pos = _pos.apply(m);
      _last = m;
      _selected = null;
      _targets = const [];
      _status = _pos.status;
    });
    Sfx.play(capture ? 'chip' : 'card', volume: .8);
    if (_status == ChessStatus.playing && !_pos.whiteToMove) {
      setState(() => _thinking = true);
      _timer = Timer(widget.thinkDelay, _reply);
    } else if (_status != ChessStatus.playing) {
      _finished();
    }
  }

  void _reply() {
    if (!mounted) return;
    final m = chooseMove(_pos, _level);
    if (m == null) return;
    final capture = _pos.board[m.to] != 0 || m.ep;
    _history.add(_pos);
    _moves.add(_last);
    setState(() {
      _pos = _pos.apply(m);
      _last = m;
      _thinking = false;
      _status = _pos.status;
    });
    Sfx.play(capture ? 'chip' : 'card', volume: .8);
    if (_status != ChessStatus.playing) _finished();
  }

  void _finished() {
    if (_status == ChessStatus.checkmate && !_pos.whiteToMove) {
      BestScores.submit('chess', _level * 100 - (_history.length ~/ 2).clamp(0, 99));
      Sfx.play('win_big');
    }
  }

  void _undo() {
    if (_thinking || _history.isEmpty) return;
    _timer?.cancel();
    setState(() {
      // back to the last position where it was white's move
      do {
        _pos = _history.removeLast();
        _last = _moves.removeLast();
      } while (!_pos.whiteToMove && _history.isNotEmpty);
      _selected = null;
      _targets = const [];
      _thinking = false;
      _status = _pos.status;
    });
  }

  String _statusText(BuildContext context) {
    switch (_status) {
      case ChessStatus.checkmate:
        return _pos.whiteToMove ? context.tr('Checkmate. The computer wins.', 'চেকমেট। কম্পিউটার জিতেছে।') : context.tr('Checkmate! You win!', 'চেকমেট! আপনি জিতেছেন!');
      case ChessStatus.stalemate:
        return context.tr('Stalemate. It is a draw.', 'স্টেলমেট। ড্র।');
      case ChessStatus.drawMaterial:
        return context.tr('Draw: not enough pieces left to win.', 'ড্র: জেতার মতো গুটি নেই।');
      case ChessStatus.drawFifty:
        return context.tr('Draw by the fifty-move rule.', 'ফিফটি-মুভ নিয়মে ড্র।');
      case ChessStatus.playing:
        if (_thinking) return context.tr('Computer is thinking…', 'কম্পিউটার ভাবছে…');
        return _pos.inCheck(true) ? context.tr('Check! Your move.', 'চেক! আপনার চাল।') : context.tr('Your move', 'আপনার চাল');
    }
  }

  @override
  Widget build(BuildContext context) {
    final over = _status != ChessStatus.playing;
    final won = _status == ChessStatus.checkmate && !_pos.whiteToMove;
    final levels = [(1, context.tr('Easy', 'সহজ')), (2, context.tr('Normal', 'মাঝারি')), (3, context.tr('Hard', 'কঠিন'))];
    return Stack(children: [
      Column(children: [
        const SizedBox(height: 4),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final (v, label) in levels)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: BwTap(
                onTap: () => setState(() => _level = v),
                child: Container(
                  key: ValueKey('chess_level_$v'),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: _level == v ? kGameGold : Colors.black.withValues(alpha: .35),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(label, style: TextStyle(color: _level == v ? const Color(0xFF3A1D00) : Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        HudChip(_statusText(context), key: const ValueKey('chess_status'), color: _pos.inCheck(_pos.whiteToMove) && !over ? const Color(0xFFFF8A80) : Colors.white),
        const SizedBox(height: 10),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(builder: (context, box) {
                  final cell = box.maxWidth / 8;
                  return GestureDetector(
                    key: const ValueKey('chess_board'),
                    onTapUp: (d) {
                      final f = (d.localPosition.dx / cell).floor().clamp(0, 7);
                      final r = 7 - (d.localPosition.dy / cell).floor().clamp(0, 7);
                      _tap(r * 8 + f);
                    },
                    child: CustomPaint(painter: _BoardPainter(_pos, _selected, _targets, _last), size: Size.square(box.maxWidth)),
                  );
                }),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _Btn(key: const ValueKey('chess_undo'), icon: Icons.undo_rounded, label: context.tr('Undo', 'ফিরুন'), onTap: _undo),
            const SizedBox(width: 12),
            _Btn(key: const ValueKey('chess_new'), icon: Icons.refresh_rounded, label: context.tr('New game', 'নতুন খেলা'), onTap: () => setState(_reset)),
          ]),
        ),
      ]),
      if (over)
        ResultCard(
          emoji: won ? '🏆' : (_status == ChessStatus.checkmate ? '😔' : '🤝'),
          title: _statusText(context),
          lines: const [],
          newBest: false,
          onAgain: () => setState(_reset),
        ),
    ]);
  }
}

class _Btn extends StatelessWidget {
  const _Btn({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => BwTap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: .4), borderRadius: BorderRadius.circular(18), border: Border.all(color: kGameGold.withValues(alpha: .5))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: kGameGold, size: 18), const SizedBox(width: 6), Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5))]),
        ),
      );
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.pos, this.selected, this.targets, this.last);
  final ChessPos pos;
  final int? selected;
  final List<ChessMove> targets;
  final ChessMove? last;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / 8;
    final checkSq = pos.inCheck(pos.whiteToMove) ? pos.kingSquare(pos.whiteToMove) : -1;
    for (var sq = 0; sq < 64; sq++) {
      final f = sq % 8, r = sq ~/ 8;
      final rect = Rect.fromLTWH(f * c, (7 - r) * c, c, c);
      canvas.drawRect(rect, Paint()..color = (f + r) % 2 == 1 ? _light : _dark);
      if (last != null && (sq == last!.from || sq == last!.to)) canvas.drawRect(rect, Paint()..color = const Color(0x66FFE066));
      if (sq == selected) canvas.drawRect(rect, Paint()..color = const Color(0x88FFD000));
      if (sq == checkSq) canvas.drawRect(rect, Paint()..color = const Color(0x99FF3B30));
    }
    // file / rank letters
    for (var i = 0; i < 8; i++) {
      _text(canvas, 'abcdefgh'[i], Offset(i * c + c - 9, size.height - 12), c * .17, (i % 2 == 0) ? _light : _dark);
      _text(canvas, '${i + 1}', Offset(2, (7 - i) * c + 1), c * .17, (i % 2 == 0) ? _dark : _light);
    }
    for (var sq = 0; sq < 64; sq++) {
      final p = pos.board[sq];
      if (p == 0) continue;
      paintPiece(canvas, Rect.fromLTWH((sq % 8) * c, (7 - sq ~/ 8) * c, c, c), p);
    }
    for (final m in targets) {
      if (m.promo != 0 && m.promo != queen) continue;
      final centre = Offset((m.to % 8) * c + c / 2, (7 - m.to ~/ 8) * c + c / 2);
      if (pos.board[m.to] != 0 || m.ep) {
        canvas.drawCircle(centre, c * .46, Paint()..style = PaintingStyle.stroke..strokeWidth = c * .08..color = const Color(0xAA1B5E20));
      } else {
        canvas.drawCircle(centre, c * .15, Paint()..color = const Color(0x881B5E20));
      }
    }
  }

  void _text(Canvas canvas, String t, Offset at, double size, Color color) {
    final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w700)), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}

/// Draws a piece (positive = white, negative = black) inside [r]. Simple vector silhouettes, so no font or image is needed.
void paintPiece(Canvas canvas, Rect r, int piece) {
  final white = piece > 0;
  final fill = Paint()..color = white ? const Color(0xFFFFFBF0) : const Color(0xFF2B1B17);
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = r.width * .035
    ..strokeJoin = StrokeJoin.round
    ..color = white ? const Color(0xFF3A2A22) : const Color(0xFFF3E6C8);
  canvas.save();
  canvas.translate(r.left, r.top);
  canvas.scale(r.width);
  void shape(Path p) {
    canvas.drawPath(p, fill);
    canvas.drawPath(p, line..strokeWidth = .035);
  }

  Path base() => Path()
    ..moveTo(.2, .86)
    ..lineTo(.8, .86)
    ..lineTo(.76, .76)
    ..lineTo(.24, .76)
    ..close();
  switch (piece.abs()) {
    case pawn:
      shape(Path()
        ..moveTo(.34, .76)
        ..quadraticBezierTo(.42, .56, .43, .48)
        ..lineTo(.57, .48)
        ..quadraticBezierTo(.58, .56, .66, .76)
        ..close());
      shape(Path()..addOval(Rect.fromCircle(center: const Offset(.5, .36), radius: .13)));
      shape(base());
    case rook:
      shape(Path()
        ..moveTo(.3, .76)
        ..lineTo(.34, .42)
        ..lineTo(.66, .42)
        ..lineTo(.7, .76)
        ..close());
      shape(Path()
        ..moveTo(.28, .42)
        ..lineTo(.28, .22)
        ..lineTo(.38, .22)
        ..lineTo(.38, .29)
        ..lineTo(.45, .29)
        ..lineTo(.45, .22)
        ..lineTo(.55, .22)
        ..lineTo(.55, .29)
        ..lineTo(.62, .29)
        ..lineTo(.62, .22)
        ..lineTo(.72, .22)
        ..lineTo(.72, .42)
        ..close());
      shape(base());
    case knight:
      shape(Path()
        ..moveTo(.27, .76)
        ..cubicTo(.3, .5, .4, .46, .46, .36)
        ..lineTo(.38, .38)
        ..lineTo(.28, .5)
        ..lineTo(.24, .44)
        ..cubicTo(.3, .3, .4, .2, .52, .18)
        ..lineTo(.56, .1)
        ..lineTo(.6, .19)
        ..cubicTo(.72, .27, .76, .5, .74, .76)
        ..close());
      canvas.drawCircle(const Offset(.5, .3), .022, Paint()..color = white ? const Color(0xFF2B1B17) : const Color(0xFFF3E6C8));
      shape(base());
    case bishop:
      shape(Path()
        ..moveTo(.32, .76)
        ..cubicTo(.4, .62, .3, .5, .38, .38)
        ..cubicTo(.43, .3, .47, .26, .5, .24)
        ..cubicTo(.53, .26, .57, .3, .62, .38)
        ..cubicTo(.7, .5, .6, .62, .68, .76)
        ..close());
      shape(Path()..addOval(Rect.fromCircle(center: const Offset(.5, .2), radius: .055)));
      canvas.drawLine(const Offset(.5, .32), const Offset(.5, .46), line..strokeWidth = .03);
      canvas.drawLine(const Offset(.43, .39), const Offset(.57, .39), line..strokeWidth = .03);
      shape(base());
    case queen:
      shape(Path()
        ..moveTo(.28, .76)
        ..lineTo(.2, .3)
        ..lineTo(.36, .5)
        ..lineTo(.5, .24)
        ..lineTo(.64, .5)
        ..lineTo(.8, .3)
        ..lineTo(.72, .76)
        ..close());
      for (final x in const [.2, .5, .8]) {
        shape(Path()..addOval(Rect.fromCircle(center: Offset(x, x == .5 ? .2 : .28), radius: .05)));
      }
      shape(base());
    case king:
      shape(Path()
        ..moveTo(.28, .76)
        ..cubicTo(.22, .55, .3, .42, .5, .4)
        ..cubicTo(.7, .42, .78, .55, .72, .76)
        ..close());
      shape(Path()
        ..moveTo(.46, .4)
        ..lineTo(.46, .3)
        ..lineTo(.4, .3)
        ..lineTo(.4, .24)
        ..lineTo(.46, .24)
        ..lineTo(.46, .17)
        ..lineTo(.54, .17)
        ..lineTo(.54, .24)
        ..lineTo(.6, .24)
        ..lineTo(.6, .3)
        ..lineTo(.54, .3)
        ..lineTo(.54, .4)
        ..close());
      shape(base());
  }
  canvas.restore();
}
