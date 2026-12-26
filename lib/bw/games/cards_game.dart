import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import '../widgets/tap.dart';
import 'cards_engine.dart';
import 'play_kit.dart';

class CardsGameScreen extends StatelessWidget {
  const CardsGameScreen({super.key, this.seed});
  final int? seed;
  @override
  Widget build(BuildContext context) => GameFrame(
        id: 'cards',
        title: context.tr('Crazy Eights', 'ক্রেজি এইটস'),
        hint: context.tr('Match the suit or number. An 8 is wild. Empty your hand first!', 'একই সুট বা নম্বর দিন। ৮ যেকোনো সুট। আগে হাত খালি করুন!'),
        child: CardsGame(seed: seed),
      );
}

class CardsGame extends StatefulWidget {
  const CardsGame({super.key, this.seed, this.thinkDelay = const Duration(milliseconds: 900)});
  final int? seed;
  final Duration thinkDelay;
  @override
  State<CardsGame> createState() => CardsGameState();
}

class CardsGameState extends State<CardsGame> {
  late CrazyEights game = CrazyEights(widget.seed);
  int _round = 0;
  String message = '';
  PlayingCard? _pendingEight;
  bool newBest = false;
  int rounds = 0, points = 0;
  Timer? _timer;

  bool get _myTurn => game.turn == 0 && game.winner == null;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _again() {
    _timer?.cancel();
    setState(() {
      _round++;
      game = CrazyEights(widget.seed == null ? null : widget.seed! + _round);
      message = '';
      _pendingEight = null;
      newBest = false;
    });
  }

  void _tapCard(PlayingCard c) {
    if (!_myTurn || _pendingEight != null || !game.canPlay(c)) return;
    if (c.rank == 8) {
      setState(() => _pendingEight = c);
      return;
    }
    _play(c);
  }

  void _play(PlayingCard c, {int? chosen}) {
    if (!game.play(0, c, chosen: chosen)) return;
    Sfx.play('card');
    setState(() {
      _pendingEight = null;
      message = '';
    });
    _afterMove();
  }

  void _drawTap() {
    if (!_myTurn) return;
    final c = game.draw(0);
    if (c == null) {
      if (game.turn == 1) _afterMove(); // nothing left to draw: turn passes
      return;
    }
    Sfx.play('card', volume: .6);
    setState(() => message = context.tr('You drew ${c.rankLabel}', 'আপনি ${c.rankLabel} তুলেছেন'));
  }

  void _afterMove() {
    if (game.winner != null) {
      _finish();
      return;
    }
    if (game.turn == 1) {
      setState(() => message = context.tr('Computer is thinking…', 'কম্পিউটার ভাবছে…'));
      _timer = Timer(widget.thinkDelay, () {
        if (!mounted) return;
        final r = game.computerTurn();
        Sfx.play('card');
        setState(() {
          message = r.played == null
              ? context.tr('Computer cannot play and passes', 'কম্পিউটার খেলতে পারছে না')
              : (r.drawn > 0 ? context.tr('Computer drew ${r.drawn} and played ${r.played}', 'কম্পিউটার ${r.drawn}টি তুলে ${r.played} খেলেছে') : context.tr('Computer played ${r.played}', 'কম্পিউটার ${r.played} খেলেছে'));
        });
        if (game.winner != null) {
          _finish();
        } else if (game.turn == 1) {
          _afterMove(); // computer must go again (it passed back to itself)
        }
      });
    }
  }

  void _finish() {
    final won = game.winner == 0;
    points = won ? game.playerPoints : 0;
    newBest = won && BestScores.submit('cards', points);
    if (!won) BestScores.noteGame();
    Sfx.play(won ? 'win_big' : 'win_small');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = game;
    final canDraw = _myTurn && c.playable(0).isEmpty;
    return Stack(children: [
      const Positioned.fill(child: CustomPaint(painter: _FeltPainter())),
      Column(children: [
        const SizedBox(height: 8),
        HudChip(context.tr('Computer: ${c.hands[1].length} cards', 'কম্পিউটার: ${c.hands[1].length}টি কার্ড'), key: const ValueKey('cards_ai_count')),
        SizedBox(
          height: 78,
          child: Center(
            child: SizedBox(
              width: math.min(c.hands[1].length, 10) * 16.0 + 40,
              height: 64,
              child: Transform(
                alignment: Alignment.bottomCenter,
                transform: _tilt(.5),
                child: Stack(children: [
                  for (var i = 0; i < math.min(c.hands[1].length, 10); i++) Positioned(left: i * 16.0, top: 0, child: const CardBack(width: 40, height: 60)),
                ]),
              ),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: Transform(
              alignment: Alignment.center,
              transform: _tilt(.72, depth: .0018),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
              BwTap(
                onTap: _drawTap,
                child: Container(
                  key: const ValueKey('cards_draw'),
                  decoration: canDraw ? BoxDecoration(borderRadius: BorderRadius.circular(10), boxShadow: const [BoxShadow(color: kGameGold, blurRadius: 14)]) : null,
                  child: Stack(alignment: Alignment.center, children: [
                    for (var i = math.min(6, (c.drawPile.length / 6).ceil()); i >= 1; i--) Transform.translate(offset: Offset(i * 1.2, i * 1.8), child: const CardBack(width: 84, height: 120, flat: true)),
                    const CardBack(width: 84, height: 120),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)), child: Text('${c.drawPile.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
                  ]),
                ),
              ),
              const SizedBox(width: 22),
              Column(mainAxisSize: MainAxisSize.min, children: [
                CardFace(c.top, width: 84, height: 120, key: const ValueKey('cards_top')),
                const SizedBox(height: 8),
                Container(
                  key: const ValueKey('cards_suit'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(context.tr('Suit', 'সুট'), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(width: 6),
                    SuitIcon(c.suit, 16, color: c.suit == 1 || c.suit == 2 ? const Color(0xFFFF6A5A) : Colors.white),
                  ]),
                ),
              ]),
            ]),
            ),
          ),
        ),
        SizedBox(height: 26, child: Text(message, key: const ValueKey('cards_msg'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5))),
        SizedBox(
          height: 156,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            scrollDirection: Axis.horizontal,
            itemCount: c.hands[0].length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, i) {
              final card = c.hands[0][i];
              final ok = _myTurn && c.canPlay(card);
              return BwTap(
                onTap: () => _tapCard(card),
                child: AnimatedContainer(
                  key: ValueKey('hand_$i'),
                  duration: const Duration(milliseconds: 140),
                  transform: _tilt(-.22, depth: .0016)..translateByDouble(0, ok ? -10 : 0, 0, 1),
                  child: ColorFiltered(colorFilter: ColorFilter.mode(_myTurn && !ok ? const Color(0x66000A1E) : const Color(0x00000000), BlendMode.srcATop), child: CardFace(card, width: 80, height: 116, glow: ok)),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 4),
      ]),
      if (_pendingEight != null)
        Center(
          child: Container(
            key: const ValueKey('suit_picker'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xEE0A1226), borderRadius: BorderRadius.circular(20), border: Border.all(color: kGameGold)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(context.tr('Pick a suit', 'সুট বেছে নিন'), style: const TextStyle(color: kGameInk, fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (var s = 0; s < 4; s++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: BwTap(
                      onTap: () => _play(_pendingEight!, chosen: s),
                      child: Container(key: ValueKey('pick_$s'), width: 54, height: 54, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: Center(child: SuitIcon(s, 30, color: s == 1 || s == 2 ? const Color(0xFFD93025) : const Color(0xFF1A1A1A)))),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
      if (game.winner != null)
        ResultCard(
          emoji: game.winner == 0 ? '🏆' : '🃏',
          title: game.winner == 0 ? context.tr('You won the round!', 'আপনি রাউন্ড জিতেছেন!') : context.tr('Computer won this round', 'কম্পিউটার জিতেছে'),
          lines: [if (game.winner == 0) context.tr('Points: $points', 'পয়েন্ট: $points') else context.tr('You still hold ${game.hands[0].length} cards', 'আপনার হাতে ${game.hands[0].length}টি কার্ড বাকি')],
          newBest: newBest,
          onAgain: _again,
        ),
    ]);
  }
}

Matrix4 _tilt(double angle, {double depth = .0014}) => Matrix4.identity()
  ..setEntry(3, 2, depth)
  ..rotateX(angle);

/// The card table: green felt under a spotlight with a wooden rim, drawn in perspective.
class _FeltPainter extends CustomPainter {
  const _FeltPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rim = Path()
      ..moveTo(w * .02, h * .06)
      ..lineTo(w * .98, h * .06)
      ..lineTo(w * 1.04, h * .98)
      ..lineTo(w * -.04, h * .98)
      ..close();
    canvas.drawPath(rim, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A2A14), Color(0xFF2B170A)]).createShader(Rect.fromLTWH(0, 0, w, h)));
    final felt = Path()
      ..moveTo(w * .05, h * .075)
      ..lineTo(w * .95, h * .075)
      ..lineTo(w * 1.0, h * .98)
      ..lineTo(0, h * .98)
      ..close();
    canvas.drawPath(felt, Paint()..shader = RadialGradient(center: const Alignment(0, .1), radius: .95, colors: const [Color(0xFF187148), Color(0xFF0F5233), Color(0xFF062A1B)], stops: const [0, .55, 1]).createShader(Rect.fromLTWH(0, 0, w, h)));
    // woven felt: fine horizontal lines that get wider apart towards the viewer
    for (var i = 1; i < 26; i++) {
      final t = i / 26;
      final y = h * (.075 + .9 * t * t);
      canvas.drawLine(Offset(0, y), Offset(w, y), Paint()..color = const Color(0x0DFFFFFF)..strokeWidth = .8);
    }
    canvas.drawPath(felt, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0x55F5D58A));
  }

  @override
  bool shouldRepaint(_FeltPainter old) => false;
}

/// Face of a playing card.
class CardFace extends StatelessWidget {
  const CardFace(this.card, {super.key, required this.width, required this.height, this.glow = false});
  final PlayingCard card;
  final double width, height;
  final bool glow;
  @override
  Widget build(BuildContext context) {
    final col = card.red ? const Color(0xFFD93025) : const Color(0xFF1A1A1A);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: glow ? kGameGold : const Color(0xFFB9A989), width: glow ? 2 : 1),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFFFFF), Color(0xFFFFFDF6), Color(0xFFEDE4CC)]),
        boxShadow: [
          const BoxShadow(color: Color(0xFFCFC3A5), offset: Offset(0, 2.5)), // the card's edge
          BoxShadow(color: glow ? kGameGold.withValues(alpha: .55) : Colors.black54, blurRadius: glow ? 12 : 7, offset: const Offset(0, 5)),
        ],
      ),
      child: Stack(children: [
        Positioned(left: 6, top: 4, child: Column(children: [Text(card.rankLabel, style: TextStyle(color: col, fontSize: width * .27, fontWeight: FontWeight.w900, height: 1)), SuitIcon(card.suit, width * .2, color: col)])),
        Center(child: SuitIcon(card.suit, width * .48, color: col)),
      ]),
    );
  }
}

class CardBack extends StatelessWidget {
  const CardBack({super.key, required this.width, required this.height, this.flat = false});
  final double width, height;

  /// A card of the pile under the top one: no soft shadow, just its edge.
  final bool flat;
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1F3A7A), Color(0xFF0D172D)]),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: kGameGold, width: 1.4),
          boxShadow: flat ? const [BoxShadow(color: Color(0xFF0A1226), offset: Offset(0, 1))] : const [BoxShadow(color: Color(0xFF09102A), offset: Offset(0, 2.5)), BoxShadow(color: Colors.black54, blurRadius: 7, offset: Offset(0, 5))],
        ),
        child: Center(child: Icon(Icons.star_rounded, color: kGameGold.withValues(alpha: .8), size: width * .42)),
      );
}

/// A suit symbol drawn as a path (no font needed): 0 spade, 1 heart, 2 diamond, 3 club.
class SuitIcon extends StatelessWidget {
  const SuitIcon(this.suit, this.size, {super.key, required this.color});
  final int suit;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _SuitPainter(suit, color));
}

class _SuitPainter extends CustomPainter {
  _SuitPainter(this.suit, this.color);
  final int suit;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width);
    final p = Paint()..color = color;
    final path = Path();
    switch (suit) {
      case 1: // heart
        path
          ..moveTo(.5, .92)
          ..cubicTo(.05, .6, .0, .3, .22, .17)
          ..cubicTo(.38, .08, .5, .2, .5, .3)
          ..cubicTo(.5, .2, .62, .08, .78, .17)
          ..cubicTo(1.0, .3, .95, .6, .5, .92);
      case 2: // diamond
        path
          ..moveTo(.5, .05)
          ..lineTo(.86, .5)
          ..lineTo(.5, .95)
          ..lineTo(.14, .5)
          ..close();
      case 0: // spade
        path
          ..moveTo(.5, .06)
          ..cubicTo(.95, .4, 1.0, .62, .78, .72)
          ..cubicTo(.64, .78, .54, .68, .52, .62)
          ..cubicTo(.54, .78, .6, .88, .68, .94)
          ..lineTo(.32, .94)
          ..cubicTo(.4, .88, .46, .78, .48, .62)
          ..cubicTo(.46, .68, .36, .78, .22, .72)
          ..cubicTo(.0, .62, .05, .4, .5, .06);
      default: // club
        canvas.drawCircle(const Offset(.5, .28), .2, p);
        canvas.drawCircle(const Offset(.29, .58), .2, p);
        canvas.drawCircle(const Offset(.71, .58), .2, p);
        path
          ..moveTo(.5, .45)
          ..lineTo(.54, .62)
          ..cubicTo(.55, .78, .6, .88, .68, .95)
          ..lineTo(.32, .95)
          ..cubicTo(.4, .88, .45, .78, .46, .62)
          ..close();
    }
    canvas.drawPath(path, p);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SuitPainter old) => old.suit != suit || old.color != color;
}
