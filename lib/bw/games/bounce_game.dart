import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'play_kit.dart';
import 'render3d.dart';

const _w = 300.0;
const _g = 1250.0, _jump = 690.0, _ballR = 11.0;

class BounceGameScreen extends StatelessWidget {
  const BounceGameScreen({super.key, this.seed});
  final int? seed;
  @override
  Widget build(BuildContext context) => GameFrame(
        id: 'bounce',
        title: context.tr('Bounce Ball', 'বাউন্স বল'),
        hint: context.tr('Drag left and right to steer. Keep bouncing up; don\'t fall!', 'ডানে-বাঁয়ে টেনে চালান। উপরে লাফাতে থাকুন, পড়ে যাবেন না!'),
        child: BounceGame(seed: seed),
      );
}

class BouncePlat {
  BouncePlat(this.x, this.y, this.kind);
  double x, y;
  final int kind; // 0 normal, 1 moving, 2 breaks
  double dir = 1;
  bool broken = false;
  static const w = 58.0;
}

class BounceStar {
  BounceStar(this.x, this.y);
  final double x, y;
  bool taken = false;
}

class BounceGame extends StatefulWidget {
  const BounceGame({super.key, this.seed});
  final int? seed;
  @override
  State<BounceGame> createState() => BounceGameState();
}

class BounceGameState extends State<BounceGame> with SingleTickerProviderStateMixin, GameLoop {
  late final math.Random _rng = math.Random(widget.seed);
  double worldH = 560;
  // y grows upwards in the world; camera is the world y shown at the bottom of the screen
  double bx = _w / 2, by = 60, vy = _jump;
  double camera = 0;
  double best = 0;
  int stars = 0;
  final List<BouncePlat> plats = [];
  final List<BounceStar> starList = [];
  double _nextY = 0;
  bool over = false, newBest = false;
  double _target = _w / 2;

  int get score => (best / 8).round() + stars * 15;

  @override
  void initState() {
    super.initState();
    _reset();
    startLoop();
  }

  void _reset() {
    bx = _target = _w / 2;
    by = 60;
    vy = _jump;
    camera = 0;
    best = 0;
    stars = 0;
    plats.clear();
    starList.clear();
    plats.add(BouncePlat(_w / 2 - BouncePlat.w / 2, 20, 0));
    _nextY = 20;
    _fill();
    over = newBest = false;
  }

  void _fill() {
    while (_nextY < camera + worldH + 200) {
      final climb = _nextY / 400;
      _nextY += 52 + _rng.nextDouble() * (34 + math.min(40, climb * 6));
      final r = _rng.nextDouble();
      final kind = r < .12 + math.min(.2, climb * .02) ? 2 : (r < .38 + math.min(.15, climb * .02) ? 1 : 0);
      final p = BouncePlat(_rng.nextDouble() * (_w - BouncePlat.w), _nextY, kind);
      plats.add(p);
      if (_rng.nextDouble() < .22 && kind != 2) starList.add(BounceStar(p.x + BouncePlat.w / 2, p.y + 32));
    }
    plats.removeWhere((p) => p.y < camera - 40);
    starList.removeWhere((s) => s.y < camera - 40);
  }

  @override
  void update(double dt) {
    if (over) return;
    // steering: the ball slides toward the finger
    bx += (_target - bx) * math.min(1, dt * 14);
    if (bx < -_ballR) bx = _w + _ballR;
    if (bx > _w + _ballR) bx = -_ballR;
    final oldY = by;
    vy -= _g * dt;
    by += vy * dt;
    for (final p in plats) {
      if (p.kind == 1) {
        p.x += p.dir * 55 * dt;
        if (p.x < 0 || p.x > _w - BouncePlat.w) p.dir = -p.dir;
      }
      if (vy < 0 && !p.broken && oldY - _ballR >= p.y + 9 - 1 && by - _ballR <= p.y + 9 && bx > p.x - 4 && bx < p.x + BouncePlat.w + 4) {
        by = p.y + 9 + _ballR;
        vy = _jump;
        Sfx.play('tick', volume: .5);
        if (p.kind == 2) p.broken = true;
      }
    }
    for (final s in starList) {
      if (!s.taken && (s.x - bx).abs() < 20 && (s.y - by).abs() < 20) {
        s.taken = true;
        stars++;
        Sfx.play('coin', volume: .7);
      }
    }
    best = math.max(best, by);
    camera = math.max(camera, by - worldH * .55);
    _fill();
    if (by < camera - 30) {
      over = true;
      newBest = BestScores.submit('bounce', score);
      Sfx.play('win_small');
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final s = box.maxWidth / _w;
      worldH = box.maxHeight / s;
      return Stack(children: [
        GestureDetector(
          key: const ValueKey('bounce_area'),
          behavior: HitTestBehavior.opaque,
          onPanStart: (d) => _target = d.localPosition.dx / s,
          onPanUpdate: (d) => _target = d.localPosition.dx / s,
          onTapDown: (d) => _target = d.localPosition.dx / s,
          child: SizedBox.expand(child: RepaintBoundary(child: CustomPaint(painter: _BouncePainter(this)))),
        ),
        Positioned(top: 8, left: 12, child: HudChip(context.tr('Height $score', 'উচ্চতা $score'), key: const ValueKey('bounce_score'))),
        Positioned(top: 8, right: 12, child: HudChip('★ $stars', color: kGameGold)),
        if (over)
          ResultCard(
            emoji: '🏀',
            title: context.tr('You fell!', 'পড়ে গেছেন!'),
            lines: [context.tr('Height ${(best / 8).round()}  ·  Stars $stars', 'উচ্চতা ${(best / 8).round()}  ·  তারা $stars'), context.tr('Score $score', 'স্কোর $score')],
            newBest: newBest,
            onAgain: () => setState(_reset),
          ),
      ]);
    });
  }
}

class _BouncePainter extends CustomPainter {
  _BouncePainter(this.g);
  final BounceGameState g;

  static const _depthX = 7.0, _depthY = 9.0; // how far the top of a slab recedes (up and to the right on screen)

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _w;
    final h = size.height / s;
    canvas.save();
    canvas.scale(s);
    final full = Rect.fromLTWH(0, 0, _w, h);
    canvas.drawRect(full, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF080F22), Color(0xFF2A1740)]).createShader(full));
    // a tunnel of glowing frames that rush towards you as the camera climbs
    const vp = Offset(_w / 2, 0);
    final center = Offset(vp.dx, h * .42);
    final prog = (g.camera * .004) % 1;
    for (var i = 7; i >= 0; i--) {
      final d = (i + 1 - prog) / 8; // 0 near .. 1 far
      final k = math.pow(1 - d, 2.2).toDouble() * 1.9 + .06;
      final half = Offset(_w * .5 * k, h * .5 * k);
      final r = Rect.fromCenter(center: center, width: half.dx * 2, height: half.dy * 2);
      final a = (1 - d).clamp(0.0, 1.0);
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(18 * k)), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 + 2.5 * k
        ..color = Color.fromRGBO(140, 110, 255, .10 + .22 * a));
    }
    for (var i = 0; i < 4; i++) {
      final ang = i * math.pi / 2 + math.pi / 4;
      canvas.drawLine(center, center + Offset(math.cos(ang) * _w, math.sin(ang) * h), Paint()..color = const Color(0x14A58CFF)..strokeWidth = 1);
    }
    // far dots for depth
    for (var i = 0; i < 18; i++) {
      final yy = (i * 97.0 - g.camera * .25) % h;
      canvas.drawCircle(Offset((i * 53.0) % _w, h - yy), 1.2, Paint()..color = Colors.white24);
    }
    double sy(double wy) => h - (wy - g.camera); // world y (up) to screen y (down)

    // platforms are slabs: a lit top that recedes, a front face and a side
    final sorted = g.plats.where((p) => !p.broken).toList()..sort((a, b) => a.y.compareTo(b.y));
    for (final p in sorted) {
      final y = sy(p.y), x = p.x, w = BouncePlat.w;
      final base = p.kind == 1 ? const Color(0xFF38BDF8) : (p.kind == 2 ? const Color(0xFFB07A4A) : const Color(0xFF4ADE80));
      const th = 9.0; // slab thickness
      // shadow below
      canvas.drawOval(Rect.fromLTWH(x + 4, y + th + 2, w, 7), Paint()..color = const Color(0x33000000));
      final front = Rect.fromLTWH(x, y, w, th);
      final side = Path()
        ..moveTo(x + w, y)
        ..lineTo(x + w + _depthX, y - _depthY)
        ..lineTo(x + w + _depthX, y - _depthY + th)
        ..lineTo(x + w, y + th)
        ..close();
      final top = Path()
        ..moveTo(x, y)
        ..lineTo(x + _depthX, y - _depthY)
        ..lineTo(x + w + _depthX, y - _depthY)
        ..lineTo(x + w, y)
        ..close();
      canvas.drawPath(side, Paint()..color = darken(base, .5));
      canvas.drawRRect(RRect.fromRectAndRadius(front, const Radius.circular(3)), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [darken(base, .08), darken(base, .38)]).createShader(front));
      canvas.drawPath(top, Paint()..shader = LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [lighten(base, .25), lighten(base, .5)]).createShader(top.getBounds()));
      canvas.drawLine(Offset(x + 1, y + .5), Offset(x + w - 1, y + .5), Paint()..color = const Color(0x55FFFFFF)..strokeWidth = 1);
      if (p.kind == 2) {
        final crack = Paint()
          ..color = const Color(0xAA2A1608)
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(x + 20, y), Offset(x + 25, y + th - 1), crack);
        canvas.drawLine(Offset(x + 38, y), Offset(x + 34, y + th - 1), crack);
      }
      if (p.kind == 1) {
        canvas.drawLine(Offset(x + 6, y + th / 2), Offset(x + w - 6, y + th / 2), Paint()..color = const Color(0x55FFFFFF)..strokeWidth = 1.2);
      }
    }
    // stars: gold 3D stars with a thick edge
    final spin = g.camera * .02;
    for (final st in g.starList) {
      if (st.taken) continue;
      final c = Offset(st.x, sy(st.y));
      canvas.drawCircle(c, 15, Paint()..shader = const RadialGradient(colors: [Color(0x55FFD54A), Color(0x00FFD54A)]).createShader(Rect.fromCircle(center: c, radius: 15)));
      final squeeze = .55 + .45 * math.cos(spin + st.x);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(squeeze.abs().clamp(.25, 1.0), 1);
      _star(canvas, const Offset(1.8, 1.8), 9, const Color(0xFF9A6A00));
      _star(canvas, Offset.zero, 9, kGameGold);
      _star(canvas, const Offset(-.8, -.8), 5, const Color(0x77FFF3B0));
      canvas.restore();
    }
    // the ball: shadow on the slab under it, then a lit, squashing sphere
    final c = Offset(g.bx, sy(g.by));
    BouncePlat? under;
    for (final p in g.plats) {
      if (p.broken || p.y > g.by + 2) continue;
      if (g.bx + _ballR * .6 < p.x || g.bx - _ballR * .6 > p.x + BouncePlat.w) continue;
      if (under == null || p.y > under.y) under = p;
    }
    if (under != null) {
      final gap = (g.by - under.y).clamp(0.0, 400.0);
      final k = (1 - gap / 260).clamp(.25, 1.0);
      final sx = g.bx + _depthX * .5, syy = sy(under.y) - _depthY * .5;
      canvas.drawOval(Rect.fromCenter(center: Offset(sx, syy), width: _ballR * 2.2 * k, height: _ballR * .8 * k), Paint()..color = Color.fromRGBO(0, 0, 0, .45 * k));
    }
    final squash = (g.vy.abs() / _jump).clamp(0.0, 1.0);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(1 - .12 * squash, 1 + .16 * squash);
    paintSphere(canvas, Offset.zero, _ballR, const Color(0xFFE5483A));
    // seam of the ball
    canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: _ballR * .8), -.6, 2.2, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9
      ..color = const Color(0x55000000));
    canvas.restore();
    canvas.restore();
  }

  void _star(Canvas canvas, Offset c, double r, Color col) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r : r * .45;
      final pt = Offset(c.dx + rr * math.cos(a), c.dy + rr * math.sin(a));
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(p..close(), Paint()..color = col);
  }

  @override
  bool shouldRepaint(_BouncePainter old) => true;
}
