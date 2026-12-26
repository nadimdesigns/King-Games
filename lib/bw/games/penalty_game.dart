import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'play_kit.dart';

const _w = 300.0, _h = 420.0;
const _goal = Rect.fromLTRB(50, 70, 250, 160);
const _ball = Offset(150, 350);
const _kicks = 5;

/// Penalty kick challenge: swipe from the ball to the spot you want, longer swipe = harder. Five kicks against the keeper.
class PenaltyGameScreen extends StatelessWidget {
  const PenaltyGameScreen({super.key, this.seed});
  final int? seed;
  @override
  Widget build(BuildContext context) => GameFrame(
        id: 'penalty',
        title: context.tr('Penalty Kicks', 'পেনাল্টি কিক'),
        hint: context.tr('Swipe up from the ball. Aim for the corners, but do not overshoot the goal!', 'বল থেকে উপরে সোয়াইপ করুন। কোণায় মারুন, কিন্তু গোলের বাইরে নয়!'),
        child: PenaltyGame(seed: seed),
      );
}

enum PenaltyPhase { aiming, flying, result, over }

class PenaltyGame extends StatefulWidget {
  const PenaltyGame({super.key, this.seed});
  final int? seed;
  @override
  State<PenaltyGame> createState() => PenaltyGameState();
}

class PenaltyGameState extends State<PenaltyGame> with SingleTickerProviderStateMixin, GameLoop {
  late final math.Random _rng = math.Random(widget.seed);
  PenaltyPhase phase = PenaltyPhase.aiming;
  Offset? dragStart, dragNow;
  Offset target = _ball;
  Offset ball = _ball;
  double flight = 0;
  double keeperX = 150, keeperY = 128, keeperTargetX = 150, keeperTargetY = 128;
  double timer = 0;
  int kick = 0, goals = 0, saved = 0, missed = 0, bonus = 0;
  String result = '';
  Color resultColor = Colors.white;
  final List<bool?> history = [];
  bool newBest = false;
  bool _wasSave = false;

  int get score => goals * 20 + bonus;

  @override
  void initState() {
    super.initState();
    startLoop();
  }

  void _reset() {
    phase = PenaltyPhase.aiming;
    kick = goals = saved = missed = bonus = 0;
    history.clear();
    _prepare();
    newBest = false;
  }

  void _prepare() {
    ball = _ball;
    keeperX = keeperTargetX = 150;
    keeperY = keeperTargetY = 128;
    flight = 0;
    result = '';
    dragStart = dragNow = null;
  }

  @override
  void update(double dt) {
    switch (phase) {
      case PenaltyPhase.flying:
        flight = math.min(1, flight + dt / .62);
        final e = Curves.easeOut.transform(flight);
        ball = Offset.lerp(_ball, target, e)!;
        // the keeper dives toward his guess as the ball leaves the foot
        final k = Curves.easeOut.transform((flight * 1.4).clamp(0.0, 1.0));
        keeperX = 150 + (keeperTargetX - 150) * k;
        keeperY = 128 + (keeperTargetY - 128) * k;
        if (flight >= 1) _judge();
      case PenaltyPhase.result:
        timer -= dt;
        if (timer <= 0) {
          if (kick >= _kicks) {
            phase = PenaltyPhase.over;
            newBest = BestScores.submit('penalty', score);
            Sfx.play(goals >= 3 ? 'win_big' : 'win_small');
          } else {
            phase = PenaltyPhase.aiming;
            _prepare();
          }
        }
      default:
        break;
    }
  }

  void _shoot(Offset swipe) {
    // the swipe vector decides the spot: sideways -> x, length -> height (and how hard)
    target = Offset(_ball.dx + swipe.dx * 1.15, _ball.dy + swipe.dy * 1.3);
    final inGoal = _goal.inflate(-3).contains(target);
    // the keeper guesses a side; he reads the shot correctly about half the time
    final col = target.dx < 110 ? 0 : (target.dx > 190 ? 2 : 1);
    final guess = _rng.nextDouble() < .5 ? col : _rng.nextInt(3);
    keeperTargetX = const [92.0, 150.0, 208.0][guess];
    keeperTargetY = target.dy < 100 ? 98 : 128;
    if (_rng.nextDouble() < .45) keeperTargetY = 98 + _rng.nextDouble() * 34;
    _wasSave = inGoal && (target.dx - keeperTargetX).abs() < 40 && (target.dy - keeperTargetY).abs() < 38;
    kick++;
    phase = PenaltyPhase.flying;
    flight = 0;
    Sfx.play('shoot', volume: .9);
    dragStart = dragNow = null;
  }

  void _judge() {
    final inGoal = _goal.inflate(-3).contains(target);
    String text;
    Color col;
    bool? outcome;
    if (!inGoal) {
      final nearPost = (target.dx - _goal.left).abs() < 9 || (target.dx - _goal.right).abs() < 9;
      text = target.dy < _goal.top ? context.tr('Over the bar!', 'বারের উপর দিয়ে!') : (nearPost ? context.tr('Off the post!', 'পোস্টে লেগে বাইরে!') : context.tr('Wide!', 'বাইরে!'));
      col = const Color(0xFFFF6A5A);
      missed++;
      outcome = false;
    } else if (_wasSave) {
      text = context.tr('SAVED!', 'সেভ!');
      col = const Color(0xFFFFB347);
      saved++;
      outcome = false;
    } else {
      final corner = ((target.dx - _goal.left).abs() < 26 || (target.dx - _goal.right).abs() < 26) && (target.dy - _goal.top) < 32;
      text = corner ? context.tr('GOAL! Top corner!', 'গোল! উপরের কোণা!') : context.tr('GOAL!', 'গোল!');
      col = kGameGold;
      goals++;
      if (corner) bonus += 10;
      outcome = true;
      Sfx.buzz(heavy: true);
    }
    history.add(outcome);
    result = text;
    resultColor = col;
    phase = PenaltyPhase.result;
    timer = 1.1;
    Sfx.play(outcome ? 'win_small' : 'chip');
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Column(children: [
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          HudChip(context.tr('Goals $goals', 'গোল $goals'), key: const ValueKey('penalty_goals')),
          const SizedBox(width: 8),
          HudChip(context.tr('Kick ${math.min(kick + (phase == PenaltyPhase.aiming ? 1 : 0), _kicks)}/$_kicks', 'কিক ${math.min(kick + (phase == PenaltyPhase.aiming ? 1 : 0), _kicks)}/$_kicks')),
          const SizedBox(width: 8),
          for (var i = 0; i < _kicks; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Icon(i < history.length ? (history[i] == true ? Icons.check_circle_rounded : Icons.cancel_rounded) : Icons.circle_outlined, size: 18, color: i < history.length ? (history[i] == true ? const Color(0xFF4ADE80) : const Color(0xFFFF6A5A)) : Colors.white38),
            ),
        ]),
        ),
        SizedBox(height: 28, child: Text(result, key: const ValueKey('penalty_result'), style: TextStyle(color: resultColor, fontSize: 20, fontWeight: FontWeight.w900))),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: _w / _h,
              child: LayoutBuilder(builder: (context, box) {
                final s = box.maxWidth / _w;
                return GestureDetector(
                  key: const ValueKey('penalty_area'),
                  onPanStart: (d) {
                    if (phase == PenaltyPhase.aiming) dragStart = dragNow = d.localPosition / s;
                  },
                  onPanUpdate: (d) {
                    if (phase == PenaltyPhase.aiming && dragStart != null) dragNow = d.localPosition / s;
                  },
                  onPanEnd: (_) {
                    if (phase != PenaltyPhase.aiming || dragStart == null || dragNow == null) return;
                    final v = dragNow! - dragStart!;
                    if (v.dy > -25) {
                      dragStart = dragNow = null; // needs a real upward swipe
                      return;
                    }
                    _shoot(v);
                  },
                  child: CustomPaint(painter: _PenaltyPainter(this), size: Size(box.maxWidth, box.maxHeight)),
                );
              }),
            ),
          ),
        ),
      ]),
      if (phase == PenaltyPhase.over)
        ResultCard(
          emoji: goals >= 3 ? '🏆' : '⚽',
          title: goals >= 3 ? context.tr('Great shooting!', 'দারুণ শট!') : context.tr('Keep practising', 'অনুশীলন চালিয়ে যান'),
          lines: [context.tr('$goals goals · $saved saved · $missed missed', '$goals গোল · $saved সেভ · $missed মিস'), context.tr('Score $score', 'স্কোর $score')],
          newBest: newBest,
          onAgain: () => setState(_reset),
        ),
    ]);
  }
}

class _PenaltyPainter extends CustomPainter {
  _PenaltyPainter(this.g);
  final PenaltyGameState g;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _w;
    canvas.save();
    canvas.scale(s);
    canvas.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B3B2A), Color(0xFF2F7A46)]).createShader(const Rect.fromLTWH(0, 0, _w, _h)));
    for (var i = 0; i < 6; i++) {
      canvas.drawRect(Rect.fromLTWH(0, 160 + i * 52.0, _w, 26), Paint()..color = Colors.white.withValues(alpha: .04));
    }
    // penalty box + spot
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white54;
    canvas.drawRect(const Rect.fromLTWH(20, 160, 260, 150), line);
    canvas.drawRect(const Rect.fromLTWH(80, 160, 140, 55), line);
    canvas.drawCircle(const Offset(150, 350), 3, Paint()..color = Colors.white54);
    // goal: net, posts
    final net = Paint()
      ..color = Colors.white24
      ..strokeWidth = .8;
    for (var x = _goal.left; x <= _goal.right; x += 10) {
      canvas.drawLine(Offset(x, _goal.top), Offset(x, _goal.bottom), net);
    }
    for (var y = _goal.top; y <= _goal.bottom; y += 10) {
      canvas.drawLine(Offset(_goal.left, y), Offset(_goal.right, y), net);
    }
    canvas.drawRect(_goal, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = Colors.white);
    // keeper
    final kx = g.keeperX, ky = g.keeperY;
    final dive = (kx - 150) / 60;
    canvas.save();
    canvas.translate(kx, ky);
    canvas.rotate(dive * .7);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-10, -22, 20, 40), const Radius.circular(8)), Paint()..color = const Color(0xFFFFB300));
    canvas.drawCircle(const Offset(0, -29), 8, Paint()..color = const Color(0xFFF2C79B));
    canvas.drawLine(const Offset(-10, -14), Offset(-26 - dive.abs() * 6, -34), Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFB300));
    canvas.drawLine(const Offset(10, -14), Offset(26 + dive.abs() * 6, -34), Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFB300));
    canvas.drawCircle(Offset(-27 - dive.abs() * 6, -35), 5, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(27 + dive.abs() * 6, -35), 5, Paint()..color = Colors.white);
    canvas.restore();
    // swipe guide
    if (g.dragStart != null && g.dragNow != null && g.phase == PenaltyPhase.aiming) {
      final v = g.dragNow! - g.dragStart!;
      final tgt = Offset(_ball.dx + v.dx * 1.15, _ball.dy + v.dy * 1.3);
      final ok = _goal.inflate(-3).contains(tgt);
      canvas.drawLine(_ball, tgt, Paint()
        ..strokeWidth = 2
        ..color = ok ? const Color(0xFFFFE27A) : const Color(0xFFFF8A80));
      canvas.drawCircle(tgt, 8, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ok ? const Color(0xFFFFE27A) : const Color(0xFFFF8A80));
    }
    // ball (shrinks as it flies away)
    final shrink = g.phase == PenaltyPhase.aiming ? 1.0 : 1 - .45 * Curves.easeOut.transform(g.flight);
    final r = 13 * shrink;
    canvas.drawCircle(g.ball + const Offset(0, 4), r, Paint()..color = Colors.black26);
    canvas.drawCircle(g.ball, r, Paint()..color = Colors.white);
    final pent = Path();
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5 + g.flight * 6;
      final p = g.ball + Offset(math.cos(a), math.sin(a)) * r * .45;
      i == 0 ? pent.moveTo(p.dx, p.dy) : pent.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(pent..close(), Paint()..color = Colors.black87);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PenaltyPainter old) => true;
}
