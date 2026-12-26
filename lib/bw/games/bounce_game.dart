import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'play_kit.dart';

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
          child: SizedBox.expand(child: CustomPaint(painter: _BouncePainter(this))),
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

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _w;
    final h = size.height / s;
    canvas.save();
    canvas.scale(s);
    canvas.drawRect(Rect.fromLTWH(0, 0, _w, h), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0D172D), Color(0xFF3A1B33)]).createShader(Rect.fromLTWH(0, 0, _w, h)));
    // far dots for depth
    for (var i = 0; i < 18; i++) {
      final yy = (i * 97.0 - g.camera * .25) % h;
      canvas.drawCircle(Offset((i * 53.0) % _w, h - yy), 1.2, Paint()..color = Colors.white24);
    }
    double sy(double wy) => h - (wy - g.camera); // world y (up) to screen y (down)
    for (final p in g.plats) {
      if (p.broken) continue;
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(p.x, sy(p.y) - 9, BouncePlat.w, 9), const Radius.circular(4.5));
      final c = p.kind == 1 ? const Color(0xFF38BDF8) : (p.kind == 2 ? const Color(0xFFB07A4A) : const Color(0xFF4ADE80));
      canvas.drawRRect(r, Paint()..color = c);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(p.x + 3, sy(p.y) - 8, BouncePlat.w - 6, 2.5), const Radius.circular(2)), Paint()..color = Colors.white38);
      if (p.kind == 2) {
        canvas.drawLine(Offset(p.x + 20, sy(p.y) - 9), Offset(p.x + 26, sy(p.y)), Paint()..color = Colors.black54..strokeWidth = 1.2);
      }
    }
    for (final st in g.starList) {
      if (st.taken) continue;
      _star(canvas, Offset(st.x, sy(st.y)), 9, kGameGold);
    }
    final c = Offset(g.bx, sy(g.by));
    final squash = (g.vy.abs() / _jump).clamp(0.0, 1.0);
    canvas.drawCircle(c + const Offset(2, 3), _ballR, Paint()..color = Colors.black26);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(1 - .12 * squash, 1 + .16 * squash);
    canvas.drawCircle(Offset.zero, _ballR, Paint()..shader = const RadialGradient(center: Alignment(-.4, -.4), colors: [Color(0xFFFFB59A), Color(0xFFE5483A), Color(0xFF8A1A12)]).createShader(Rect.fromCircle(center: Offset.zero, radius: _ballR)));
    canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: _ballR), -.6, 1.6, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.black38);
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
