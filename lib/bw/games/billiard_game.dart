import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'ball_physics.dart';
import 'play_kit.dart';

const _tw = 50.0, _th = 100.0; // table units (portrait)
const _ballR = 2.35, _pocketR = 4.6;
const _maxPull = 40.0, _maxSpeed = 175.0;
const _shotLimit = 15;
const _ballColors = [
  Color(0xFFF2C500), // 1
  Color(0xFF1F5FD0), // 2
  Color(0xFFD93025), // 3
  Color(0xFF7B2FBE), // 4
  Color(0xFFF57C00), // 5
  Color(0xFF1E9E4A), // 6
  Color(0xFF8B1A1A), // 7
  Color(0xFF151515), // 8
  Color(0xFFF2C500), // 9
];

/// Billiard (pool) challenge: pot all nine balls in at most 15 shots. A pocketed cue ball (scratch) costs a shot.
class BilliardGameScreen extends StatelessWidget {
  const BilliardGameScreen({super.key});
  @override
  Widget build(BuildContext context) => GameFrame(
        id: 'billiard',
        title: context.tr('Billiard', 'বিলিয়ার্ড'),
        hint: context.tr('Drag back from anywhere and let go to shoot. Pot all 9 balls in 15 shots.', 'যেকোনো জায়গা থেকে পিছনে টেনে ছেড়ে দিন। ১৫ শটে ৯টি বল পকেটে ফেলুন।'),
        child: const BilliardGame(),
      );
}

class BilliardGame extends StatefulWidget {
  const BilliardGame({super.key});
  @override
  State<BilliardGame> createState() => BilliardGameState();
}

class BilliardGameState extends State<BilliardGame> with SingleTickerProviderStateMixin, GameLoop {
  final BallTable table = BallTable(
    bounds: const Rect.fromLTWH(0, 0, _tw, _th),
    pockets: const [Offset(1, 1), Offset(_tw - 1, 1), Offset(0, _th / 2), Offset(_tw, _th / 2), Offset(1, _th - 1), Offset(_tw - 1, _th - 1)],
    pocketR: _pocketR,
    friction: .45,
    wall: .8,
    hit: .96,
  );
  late Ball cue;
  List<Ball> balls = [];
  Offset? aimFrom, aimTo;
  bool moving = false;
  bool over = false;
  bool newBest = false;
  int shots = 0, potted = 0;
  String message = '';
  bool _cuePotted = false;
  int _pottedThisShot = 0;

  int get score => potted * 10 + (potted == 9 ? (_shotLimit - shots) * 5 : 0);

  @override
  void initState() {
    super.initState();
    _rack();
    startLoop();
  }

  void _rack() {
    cue = Ball(p: const Offset(_tw / 2, 76), r: _ballR, kind: 0, tag: 'cue');
    balls = [cue];
    // diamond rack: 1 - 2 - 3 - 2 - 1, the 9 in the middle
    const rows = [1, 2, 3, 2, 1];
    final order = [1, 2, 3, 4, 9, 5, 6, 7, 8];
    var idx = 0;
    const dy = _ballR * 1.75, dx = _ballR * 2.02;
    for (var r = 0; r < rows.length; r++) {
      for (var c = 0; c < rows[r]; c++) {
        final n = order[idx++];
        balls.add(Ball(p: Offset(_tw / 2 + (c - (rows[r] - 1) / 2) * dx, 28 - r * dy), r: _ballR, kind: n, tag: 'n$n'));
      }
    }
    shots = potted = 0;
    over = newBest = moving = false;
    message = '';
    aimFrom = aimTo = null;
  }

  @override
  void update(double dt) {
    if (!moving) return;
    final dropped = table.step(balls.where((b) => !b.pocketed).toList(), dt, onHit: (s) {
      if (s > 10) Sfx.play('tick', volume: .5);
    });
    for (final b in dropped) {
      Sfx.play('coin', volume: .7);
      if (b == cue) {
        _cuePotted = true;
      } else {
        potted++;
        _pottedThisShot++;
      }
    }
    if (!table.anyMoving(balls)) _shotDone();
  }

  void _shotDone() {
    moving = false;
    if (_cuePotted) {
      cue.pocketed = false;
      var p = const Offset(_tw / 2, 76);
      while (balls.any((b) => b != cue && !b.pocketed && (b.p - p).distance < _ballR * 2.2)) {
        p = Offset(p.dx, p.dy - _ballR * 2.4);
      }
      cue.p = p;
      cue.v = Offset.zero;
      message = context.tr('Scratch! The cue ball dropped in (-1 shot).', 'স্ক্র্যাচ! সাদা বল পকেটে পড়েছে (-১ শট)।');
      shots++;
    } else if (_pottedThisShot > 0) {
      message = context.tr('Potted $_pottedThisShot!', '$_pottedThisShot টি পকেটে!');
    } else {
      message = '';
    }
    _cuePotted = false;
    _pottedThisShot = 0;
    if (potted == 9 || shots >= _shotLimit) {
      over = true;
      newBest = BestScores.submit('billiard', score);
      Sfx.play(potted == 9 ? 'win_big' : 'win_small');
    }
  }

  void _shoot(Offset pull) {
    final len = math.min(pull.distance, _maxPull);
    cue.v = pull / pull.distance * (_maxSpeed * (len / _maxPull).clamp(.05, 1.0));
    shots++;
    moving = true;
    _pottedThisShot = 0;
    aimFrom = aimTo = null;
    Sfx.play('shoot', volume: .8);
  }

  void _start(Offset local, double s) {
    if (moving || over) return;
    aimFrom = cue.p;
    aimTo = local / s;
  }

  void _move(Offset local, double s) {
    if (moving || over || aimFrom == null) return;
    aimTo = local / s;
  }

  void _end() {
    if (moving || over || aimFrom == null || aimTo == null) return;
    final pull = aimFrom! - aimTo!;
    if (pull.distance < 3) {
      aimFrom = aimTo = null;
      return;
    }
    _shoot(pull);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Column(children: [
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          HudChip(context.tr('Shots ${math.min(shots, _shotLimit)}/$_shotLimit', 'শট ${math.min(shots, _shotLimit)}/$_shotLimit'), key: const ValueKey('billiard_shots')),
          const SizedBox(width: 10),
          HudChip(context.tr('Potted $potted/9', 'পকেটে $potted/৯'), key: const ValueKey('billiard_potted'), color: const Color(0xFFFFD27A)),
        ]),
        SizedBox(height: 22, child: Text(message, key: const ValueKey('billiard_msg'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13))),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
              child: AspectRatio(
                aspectRatio: _tw / _th,
                child: LayoutBuilder(builder: (context, box) {
                  final s = box.maxWidth / _tw;
                  return GestureDetector(
                    key: const ValueKey('billiard_table'),
                    onPanStart: (d) => _start(d.localPosition, s),
                    onPanUpdate: (d) => _move(d.localPosition, s),
                    onPanEnd: (_) => _end(),
                    child: CustomPaint(painter: _PoolPainter(this), size: Size(box.maxWidth, box.maxHeight)),
                  );
                }),
              ),
            ),
          ),
        ),
      ]),
      if (over)
        ResultCard(
          emoji: potted == 9 ? '🏆' : '🎱',
          title: potted == 9 ? context.tr('Table cleared!', 'টেবিল পরিষ্কার!') : context.tr('Out of shots', 'শট শেষ'),
          lines: [context.tr('Potted $potted of 9 in $shots shots', '$shots শটে $potted/৯ পকেটে'), context.tr('Score: $score', 'স্কোর: $score')],
          newBest: newBest,
          onAgain: () => setState(_rack),
        ),
    ]);
  }
}

class _PoolPainter extends CustomPainter {
  _PoolPainter(this.g);
  final BilliardGameState g;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _tw;
    canvas.save();
    canvas.scale(s);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3, -3, _tw + 6, _th + 6), const Radius.circular(4)), Paint()..color = const Color(0xFF5A2E16));
    canvas.drawRect(const Rect.fromLTWH(0, 0, _tw, _th), Paint()..shader = const RadialGradient(center: Alignment(0, -.1), radius: 1.0, colors: [Color(0xFF1F8F55), Color(0xFF136B3D)]).createShader(const Rect.fromLTWH(0, 0, _tw, _th)));
    canvas.drawLine(const Offset(0, 70), const Offset(_tw, 70), Paint()..color = Colors.white24..strokeWidth = .3);
    for (final k in g.table.pockets) {
      canvas.drawCircle(k, _pocketR - .4, Paint()..color = const Color(0xFF0E0B09));
    }
    // aim guide: the ray from the cue ball to the first ball (or wall) it meets
    if (g.aimFrom != null && g.aimTo != null && !g.moving) {
      final pull = g.aimFrom! - g.aimTo!;
      if (pull.distance > 1) {
        final dir = pull / pull.distance;
        final hit = _firstContact(dir);
        final guide = Paint()
          ..color = Colors.white70
          ..strokeWidth = .35;
        canvas.drawLine(g.cue.p, hit.$1, guide);
        canvas.drawCircle(hit.$1, _ballR, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .3
          ..color = Colors.white70);
        final power = math.min(pull.distance, _maxPull) / _maxPull;
        // cue stick behind the ball
        final tip = g.cue.p - dir * (_ballR + 1.5 + power * 10);
        canvas.drawLine(tip, tip - dir * 42, Paint()
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round
          ..color = Color.lerp(const Color(0xFFE8C98A), const Color(0xFFFF7A5A), power)!);
      }
    }
    for (final b in g.balls) {
      if (b.pocketed) continue;
      canvas.drawCircle(b.p + const Offset(.5, .7), b.r, Paint()..color = Colors.black26);
      if (b == g.cue) {
        canvas.drawCircle(b.p, b.r, Paint()..color = const Color(0xFFFFFBF0));
      } else {
        final col = _ballColors[b.kind - 1];
        canvas.drawCircle(b.p, b.r, Paint()..color = b.kind == 9 ? const Color(0xFFFFFBF0) : col);
        if (b.kind == 9) {
          canvas.save();
          canvas.clipPath(Path()..addOval(Rect.fromCircle(center: b.p, radius: b.r)));
          canvas.drawRect(Rect.fromCenter(center: b.p, width: b.r * 2, height: b.r * 1.15), Paint()..color = col);
          canvas.restore();
        }
        canvas.drawCircle(b.p, b.r * .52, Paint()..color = const Color(0xFFFFFBF0));
        final tp = TextPainter(text: TextSpan(text: '${b.kind}', style: TextStyle(color: Colors.black, fontSize: b.r * .78, fontWeight: FontWeight.w900)), textDirection: TextDirection.ltr)..layout();
        tp.paint(canvas, b.p - Offset(tp.width / 2, tp.height / 2));
      }
      canvas.drawCircle(b.p - Offset(b.r * .3, b.r * .35), b.r * .22, Paint()..color = Colors.white54);
    }
    canvas.restore();
  }

  /// Where the cue ball would first touch another ball (or the cushion) travelling along [dir].
  (Offset, Ball?) _firstContact(Offset dir) {
    final from = g.cue.p;
    double best = double.infinity;
    Ball? hit;
    for (final b in g.balls) {
      if (b == g.cue || b.pocketed) continue;
      final d = b.p - from;
      final t = d.dx * dir.dx + d.dy * dir.dy;
      if (t <= 0) continue;
      final perp2 = d.distanceSquared - t * t;
      final rr = (b.r + _ballR) * (b.r + _ballR);
      if (perp2 > rr) continue;
      final dist = t - math.sqrt(rr - perp2);
      if (dist < best) {
        best = dist;
        hit = b;
      }
    }
    double wall = double.infinity;
    if (dir.dx > 0) wall = math.min(wall, (_tw - _ballR - from.dx) / dir.dx);
    if (dir.dx < 0) wall = math.min(wall, (_ballR - from.dx) / dir.dx);
    if (dir.dy > 0) wall = math.min(wall, (_th - _ballR - from.dy) / dir.dy);
    if (dir.dy < 0) wall = math.min(wall, (_ballR - from.dy) / dir.dy);
    if (wall < best) return (from + dir * wall, null);
    return (from + dir * best, hit);
  }

  @override
  bool shouldRepaint(_PoolPainter old) => true;
}
