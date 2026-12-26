import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'play_kit.dart';
import 'render3d.dart';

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
    target = Offset(_ball.dx + swipe.dx * 1.6, _ball.dy + swipe.dy * 1.8);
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
                  child: RepaintBoundary(child: CustomPaint(painter: _PenaltyPainter(this), size: Size(box.maxWidth, box.maxHeight))),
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

  static final List<(double, double, Color)> _crowd = () {
    final r = math.Random(5);
    const cols = [Color(0xFFE5483A), Color(0xFFFFC21A), Color(0xFF5BC0EB), Color(0xFFEDEDED), Color(0xFF9BD770)];
    return [for (var i = 0; i < 160; i++) (r.nextDouble() * _w, 66 + r.nextDouble() * 70, cols[i % 5].withValues(alpha: .55))];
  }();

  // ground: z 0 at the goal line (y 160) .. 1 at the bottom of the view (y 420); lines widen towards the viewer
  double _gy(double z) => 160 + 260 * z;
  double _gx(double x, double z) => 150 + (x - 150) * (1 + 1.2 * z);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _w;
    canvas.save();
    canvas.scale(s);
    const full = Rect.fromLTWH(0, 0, _w, _h);
    // night sky and stands behind the goal
    canvas.drawRect(full, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF070D1E), Color(0xFF18284A)], stops: [0, .4]).createShader(full));
    for (final x in const [30.0, 150.0, 270.0]) {
      const r = 90.0;
      canvas.drawCircle(Offset(x, 6), r, Paint()..shader = const RadialGradient(colors: [Color(0x55FFF6D0), Color(0x00FFF6D0)]).createShader(Rect.fromCircle(center: Offset(x, 6), radius: r)));
    }
    final stand = Path()
      ..moveTo(0, 62)
      ..lineTo(_w, 62)
      ..lineTo(_w, 150)
      ..lineTo(0, 150)
      ..close();
    canvas.drawPath(stand, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B2540), Color(0xFF0F1830)]).createShader(const Rect.fromLTWH(0, 62, _w, 88)));
    for (final (x, y, col) in _crowd) {
      canvas.drawCircle(Offset(x, y), 1.6 + (y - 66) / 70, Paint()..color = col);
    }
    canvas.drawRect(const Rect.fromLTWH(0, 138, _w, 22), Paint()..color = const Color(0xFF0B1226));
    // pitch in perspective
    final pitchTop = _gy(0);
    final pitchRect = Rect.fromLTWH(0, pitchTop, _w, _h - pitchTop);
    canvas.drawRect(pitchRect, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1C5A33), Color(0xFF2E8A4C)]).createShader(pitchRect));
    for (var i = 0; i < 9; i++) {
      final z0 = math.pow(i / 9, 1.5).toDouble(), z1 = math.pow((i + 1) / 9, 1.5).toDouble();
      if (i.isOdd) canvas.drawRect(Rect.fromLTRB(0, _gy(z0), _w, _gy(z1)), Paint()..color = const Color(0x16FFFFFF));
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white70;
    canvas.drawLine(Offset(0, _gy(0)), Offset(_w, _gy(0)), line);
    canvas.drawLine(Offset(0, _gy(.3)), Offset(_w, _gy(.3)), line);
    // six-yard box sides run towards the viewer
    canvas.drawLine(Offset(_gx(-20, 0), _gy(0)), Offset(_gx(-20, .3), _gy(.3)), line);
    canvas.drawLine(Offset(_gx(320, 0), _gy(0)), Offset(_gx(320, .3), _gy(.3)), line);
    final spot = Rect.fromCenter(center: const Offset(150, 350), width: 16, height: 6);
    canvas.drawOval(spot, Paint()..color = Colors.white70);

    // ----- goal (it has depth: the back is smaller and higher than the front)
    const depthX = 14.0, depthUp = 12.0, depthDown = 16.0;
    final fl = _goal.left, fr = _goal.right, ft = _goal.top, fb = _goal.bottom;
    final bl = fl + depthX, br = fr - depthX, bt = ft + depthUp, bb = fb - depthDown;
    final netLine = Paint()
      ..color = const Color(0x55FFFFFF)
      ..strokeWidth = .8;
    // back net
    canvas.drawRect(Rect.fromLTRB(bl, bt, br, bb), Paint()..color = const Color(0x22FFFFFF));
    for (var i = 0; i <= 14; i++) {
      final f = i / 14;
      canvas.drawLine(Offset(bl + (br - bl) * f, bt), Offset(bl + (br - bl) * f, bb), netLine);
    }
    for (var i = 0; i <= 6; i++) {
      final f = i / 6;
      canvas.drawLine(Offset(bl, bt + (bb - bt) * f), Offset(br, bt + (bb - bt) * f), netLine);
    }
    // side nets and roof net
    for (final left in [true, false]) {
      final x0 = left ? fl : fr, x1 = left ? bl : br;
      canvas.drawPath(Path()..moveTo(x0, ft)..lineTo(x1, bt)..lineTo(x1, bb)..lineTo(x0, fb)..close(), Paint()..color = const Color(0x18FFFFFF));
      for (var i = 0; i <= 6; i++) {
        final f = i / 6;
        canvas.drawLine(Offset(x0, ft + (fb - ft) * f), Offset(x1, bt + (bb - bt) * f), netLine);
      }
    }
    canvas.drawPath(Path()..moveTo(fl, ft)..lineTo(fr, ft)..lineTo(br, bt)..lineTo(bl, bt)..close(), Paint()..color = const Color(0x22FFFFFF));
    for (var i = 0; i <= 10; i++) {
      final f = i / 10;
      canvas.drawLine(Offset(fl + (fr - fl) * f, ft), Offset(bl + (br - bl) * f, bt), netLine);
    }
    final frameBack = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xAAE0E0E0);
    canvas.drawRect(Rect.fromLTRB(bl, bt, br, bb), frameBack);

    // keeper (between the back of the net and the posts)
    final kx = g.keeperX, ky = g.keeperY;
    final dive = (kx - 150) / 60;
    canvas.drawOval(Rect.fromCenter(center: Offset(kx, 158 - 2), width: 44 + dive.abs() * 20, height: 9), Paint()..color = const Color(0x55000000));
    canvas.save();
    canvas.translate(kx, ky);
    canvas.rotate(dive * .7);
    final arm = Paint()
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFE59A00);
    // legs
    final leg = Paint()
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1B2A4A);
    canvas.drawLine(const Offset(-5, 12), const Offset(-7, 30), leg);
    canvas.drawLine(const Offset(5, 12), const Offset(7, 30), leg);
    canvas.drawLine(Offset(-10, -14), Offset(-26 - dive.abs() * 6, -34), arm);
    canvas.drawLine(Offset(10, -14), Offset(26 + dive.abs() * 6, -34), arm);
    const body = Rect.fromLTWH(-11, -22, 22, 38);
    canvas.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(9)), Paint()..shader = const LinearGradient(colors: [Color(0xFFFFE066), Color(0xFFFFB300), Color(0xFFB87400)]).createShader(body));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-11, 8, 22, 10), const Radius.circular(4)), Paint()..color = const Color(0xFF1B2A4A));
    paintSphere(canvas, const Offset(0, -29), 8.5, const Color(0xFFF2C79B), specular: false);
    canvas.drawArc(Rect.fromCircle(center: const Offset(0, -30), radius: 8.8), math.pi, math.pi, true, Paint()..color = const Color(0xFF2A1A12));
    paintSphere(canvas, Offset(-27 - dive.abs() * 6, -35), 5.5, Colors.white);
    paintSphere(canvas, Offset(27 + dive.abs() * 6, -35), 5.5, Colors.white);
    canvas.restore();

    // front frame: round posts and crossbar with a lit side
    void post(Offset a, Offset b) {
      canvas.drawLine(a, b, Paint()
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF9A9A9A));
      canvas.drawLine(a, b, Paint()
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFF2F2F2));
      canvas.drawLine(a + const Offset(-1, 0), b + const Offset(-1, 0), Paint()
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white);
    }
    post(Offset(fl, fb + 1), Offset(fl, ft));
    post(Offset(fr, fb + 1), Offset(fr, ft));
    post(Offset(fl, ft), Offset(fr, ft));
    for (final x in [fl, fr]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x + 3, fb + 2), width: 14, height: 5), Paint()..color = const Color(0x55000000));
    }

    // swipe guide
    if (g.dragStart != null && g.dragNow != null && g.phase == PenaltyPhase.aiming) {
      final v = g.dragNow! - g.dragStart!;
      final tgt = Offset(_ball.dx + v.dx * 1.6, _ball.dy + v.dy * 1.8);
      final ok = _goal.inflate(-3).contains(tgt);
      final col = ok ? const Color(0xFFFFE27A) : const Color(0xFFFF8A80);
      final dir = tgt - _ball;
      for (var d = 22.0; d < dir.distance - 6; d += 12) {
        canvas.drawCircle(_ball + dir / dir.distance * d, 2.2, Paint()..color = col);
      }
      canvas.drawOval(Rect.fromCenter(center: tgt, width: 22, height: 22), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = col);
      canvas.drawCircle(tgt, 2.5, Paint()..color = col);
    }
    // ball: shadow on the grass, then a lit sphere with spinning panels (it gets smaller as it flies away)
    final e = Curves.easeOut.transform(g.flight);
    final shrink = g.phase == PenaltyPhase.aiming ? 1.0 : 1 - .45 * e;
    final r = 13 * shrink;
    final shadowY = g.phase == PenaltyPhase.aiming ? _ball.dy + 12 : (_ball.dy + 12) + ((_goal.bottom + 4) - (_ball.dy + 12)) * e;
    canvas.drawOval(Rect.fromCenter(center: Offset(g.ball.dx + 3, shadowY), width: r * 2.2, height: r * .8), Paint()..color = const Color(0x66000000));
    final c = g.ball;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.save();
    canvas.clipPath(Path()..addOval(rect));
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFF7F7F4));
    final spin = g.flight * 7;
    for (var i = 0; i < 6; i++) {
      final a = spin + i * math.pi / 3;
      final dist = i == 0 ? 0.0 : r * .66;
      final pc = c + Offset(math.cos(a) * dist, math.sin(a) * dist * .8);
      final facing = i == 0 ? 1.0 : (.4 + .6 * math.cos(a + 1));
      final pent = Path();
      for (var k = 0; k < 5; k++) {
        final ang = -math.pi / 2 + k * 2 * math.pi / 5 + a;
        final q = pc + Offset(math.cos(ang), math.sin(ang)) * r * .3 * facing;
        k == 0 ? pent.moveTo(q.dx, q.dy) : pent.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(pent..close(), Paint()..color = const Color(0xFF222222));
    }
    canvas.drawCircle(c, r, Paint()..shader = const RadialGradient(center: Alignment(-.4, -.45), radius: 1.1, colors: [Color(0x66FFFFFF), Color(0x00000000), Color(0xAA000000)], stops: [0, .45, 1]).createShader(rect));
    canvas.restore();
    paintSpecular(canvas, c, r);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PenaltyPainter old) => true;
}
