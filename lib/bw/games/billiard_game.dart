import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'ball_physics.dart';
import 'play_kit.dart';
import 'render3d.dart';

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

  void _start(Offset onTable) {
    if (moving || over) return;
    aimFrom = cue.p;
    aimTo = onTable;
  }

  void _move(Offset onTable) {
    if (moving || over || aimFrom == null) return;
    aimTo = onTable;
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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
            child: LayoutBuilder(builder: (context, box) {
              final cam = poolCamFor(box.biggest);
              return GestureDetector(
                key: const ValueKey('billiard_table'),
                onPanStart: (d) => _start(cam.unproject(d.localPosition)),
                onPanUpdate: (d) => _move(cam.unproject(d.localPosition)),
                onPanEnd: (_) => _end(),
                child: RepaintBoundary(child: CustomPaint(painter: _PoolPainter(this, cam), size: box.biggest)),
              );
            }),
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

const _railW = 6.0, _railH = 2.6, _cushion = 1.7;

/// The camera used for the pool table (public so tests can find a spot on the table).
Cam3 poolCamFor(Size size) => Cam3.fit(
      w: _tw,
      h: _th,
      size: size,
      fit: const [(-_railW, -_railW, _railH), (_tw + _railW, -_railW, _railH), (-_railW, _th + _railW, 0), (_tw + _railW, _th + _railW, 0)],
      pitch: 1.08,
      distance: 2.0,
      pad: const EdgeInsets.fromLTRB(4, 4, 4, 4),
    );

class _PoolPainter extends CustomPainter {
  _PoolPainter(this.g, this.cam);
  final BilliardGameState g;
  final Cam3 cam;

  static const _woodTop = Color(0xFF7A4322), _woodSide = Color(0xFF4A2812), _woodDark = Color(0xFF331B0C);
  static const _cushTop = Color(0xFF0F7A45), _cushSide = Color(0xFF0A5731);

  void _rails(Canvas canvas, {required bool near}) {
    if (near) {
      cam.box(canvas, -_railW, _th, _tw + _railW, _th + _railW, 0, _railH, top: _woodTop, side: _woodSide, sideDark: _woodDark);
    } else {
      cam.box(canvas, -_railW, -_railW, _tw + _railW, 0, 0, _railH, top: _woodTop, side: _woodSide, sideDark: _woodDark);
      cam.box(canvas, -_railW, 0, 0, _th, 0, _railH, top: _woodTop, side: _woodSide, sideDark: _woodDark);
      cam.box(canvas, _tw, 0, _tw + _railW, _th, 0, _railH, top: _woodTop, side: _woodSide, sideDark: _woodDark);
    }
  }

  void _cushions(Canvas canvas, {required bool near}) {
    if (near) {
      cam.box(canvas, 0, _th - _cushion, _tw, _th, 0, _railH * .62, top: _cushTop, side: _cushSide);
    } else {
      cam.box(canvas, 0, 0, _tw, _cushion, 0, _railH * .62, top: _cushTop, side: _cushSide);
      cam.box(canvas, 0, _cushion, _cushion, _th - _cushion, 0, _railH * .62, top: _cushTop, side: _cushSide);
      cam.box(canvas, _tw - _cushion, _cushion, _tw, _th - _cushion, 0, _railH * .62, top: _cushTop, side: _cushSide);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    boardShadow(canvas, cam, -_railW, -_railW, _tw + _railW, _th + _railW, spread: 5);
    _rails(canvas, near: false);
    // felt
    final felt = cam.quad(0, 0, _tw, _th);
    canvas.drawPath(felt, Paint()..color = const Color(0xFF137A47));
    canvas.drawPath(
      felt,
      Paint()..shader = const RadialGradient(center: Alignment(0, -.2), radius: 1.0, colors: [Color(0x4429C27A), Color(0x00000000), Color(0x55000000)], stops: [0, .5, 1]).createShader(felt.getBounds()),
    );
    canvas.drawLine(cam.project(0, 70), cam.project(_tw, 70), Paint()
      ..color = Colors.white24
      ..strokeWidth = 1);
    canvas.drawOval(cam.ellipse(_tw / 2, 70, 1.0), Paint()..color = Colors.white30);
    _cushions(canvas, near: false);
    _rails(canvas, near: true);
    _cushions(canvas, near: true);
    // rail diamonds
    final diamond = Paint()..color = const Color(0xFFF1DDA8);
    for (var i = 1; i < 8; i++) {
      if (i == 4) continue;
      final y = _th * i / 8, x = _tw * i / 8;
      if (i != 4) {
        canvas.drawOval(cam.ellipse(-_railW / 2, y, .7, _railH), diamond);
        canvas.drawOval(cam.ellipse(_tw + _railW / 2, y, .7, _railH), diamond);
      }
      if (i % 2 == 0) continue;
      canvas.drawOval(cam.ellipse(x, -_railW / 2, .7, _railH), diamond);
      canvas.drawOval(cam.ellipse(x, _th + _railW / 2, .7, _railH), diamond);
    }
    for (final k in g.table.pockets) {
      final e = cam.ellipse(k.dx, k.dy, _pocketR);
      canvas.drawOval(e, Paint()..shader = const RadialGradient(colors: [Color(0xFF020202), Color(0xFF0B0907), Color(0xFF3A2A1E)], stops: [0, .8, 1]).createShader(e));
      canvas.drawOval(e, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFB08A4A));
    }
    // aim guide on the cloth
    if (g.aimFrom != null && g.aimTo != null && !g.moving) {
      final pull = g.aimFrom! - g.aimTo!;
      if (pull.distance > 1) {
        final dir = pull / pull.distance;
        final hit = _firstContact(dir);
        final guide = Paint()
          ..color = Colors.white70
          ..strokeWidth = 1.2;
        canvas.drawLine(cam.project(g.cue.p.dx, g.cue.p.dy, .15), cam.project(hit.$1.dx, hit.$1.dy, .15), guide);
        canvas.drawOval(cam.ellipse(hit.$1.dx, hit.$1.dy, _ballR), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = Colors.white70);
      }
    }
    final balls = g.balls.where((b) => !b.pocketed).toList()..sort((a, b) => a.p.dy.compareTo(b.p.dy));
    for (final b in balls) {
      softShadow(canvas, cam, b.p.dx, b.p.dy, b.r, alpha: .5, shift: const Offset(.4, .35));
    }
    for (final b in balls) {
      _ball(canvas, b);
    }
    // cue stick, lifted and pointing at the ball
    if (g.aimFrom != null && g.aimTo != null && !g.moving) {
      final pull = g.aimFrom! - g.aimTo!;
      if (pull.distance > 1) {
        final dir = pull / pull.distance;
        final power = math.min(pull.distance, _maxPull) / _maxPull;
        final tip = g.cue.p - dir * (_ballR + 1.5 + power * 10);
        final butt = tip - dir * 40;
        final a = cam.project(tip.dx, tip.dy, _ballR + .6), z = cam.project(butt.dx, butt.dy, _ballR + 7);
        final w = cam.unit(tip.dx, tip.dy, _ballR) * .8;
        canvas.drawLine(a + const Offset(1.5, 2.5), z + const Offset(1.5, 2.5), Paint()
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..color = const Color(0x55000000));
        final mid = Offset.lerp(a, z, .72)!;
        canvas.drawLine(a, mid, Paint()
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..color = Color.lerp(const Color(0xFFF0D7A0), const Color(0xFFFF7A5A), power)!);
        canvas.drawLine(mid, z, Paint()
          ..strokeWidth = w * 1.35
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF3A2112));
        canvas.drawCircle(a, w * .55, Paint()..color = const Color(0xFF6FA8DC));
      }
    }
  }

  void _ball(Canvas canvas, Ball b) {
    final c = cam.project(b.p.dx, b.p.dy, b.r);
    final r = cam.unit(b.p.dx, b.p.dy, b.r) * b.r;
    final isCue = b == g.cue;
    final col = isCue ? const Color(0xFFFFFBF0) : _ballColors[b.kind - 1];
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    canvas.drawCircle(c, r, Paint()..color = isCue || b.kind == 9 ? const Color(0xFFFFFBF0) : col);
    if (!isCue && b.kind == 9) {
      canvas.drawRect(Rect.fromCenter(center: c, width: r * 2.2, height: r * 1.15), Paint()..color = col);
    }
    if (!isCue) {
      final disc = c + Offset(0, -r * .04);
      canvas.drawCircle(disc, r * .5, Paint()..color = const Color(0xFFFFFBF0));
      final tp = TextPainter(text: TextSpan(text: '${b.kind}', style: TextStyle(color: Colors.black, fontSize: r * .78, fontWeight: FontWeight.w900)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, disc - Offset(tp.width / 2, tp.height / 2));
    }
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(c, r, Paint()..shader = const RadialGradient(center: Alignment(-.4, -.45), radius: 1.12, colors: [Color(0x55FFFFFF), Color(0x00000000), Color(0xAA000000)], stops: [0, .45, 1]).createShader(rect));
    canvas.restore();
    paintSpecular(canvas, c, r);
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
