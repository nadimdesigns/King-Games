import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'play_kit.dart';
import 'render3d.dart';

const _w = 300.0; // world width; the height follows the screen
const _roadL = 40.0, _roadR = 260.0;
const _laneX = [77.0, 150.0, 223.0];

class MotoGameScreen extends StatelessWidget {
  const MotoGameScreen({super.key, this.seed});
  final int? seed;
  @override
  Widget build(BuildContext context) => GameFrame(
        id: 'moto',
        title: context.tr('Moto GP Rush', 'মোটো জিপি রাশ'),
        hint: context.tr('Tap the left or right side (or swipe) to change lane. Dodge the traffic, grab the bolts.', 'লেন বদলাতে বাঁ বা ডান দিকে ট্যাপ করুন বা সোয়াইপ করুন। ট্রাফিক এড়ান, বোল্ট নিন।'),
        child: MotoGame(seed: seed),
      );
}

class MotoObj {
  MotoObj(this.lane, this.y, this.kind, this.color, this.speed);
  final int lane;
  double y;
  final int kind; // 0 car, 1 truck, 2 bolt
  final Color color;
  final double speed; // own forward speed, so it moves down the screen more slowly than the road
}

class MotoGame extends StatefulWidget {
  const MotoGame({super.key, this.seed});
  final int? seed;
  @override
  State<MotoGame> createState() => MotoGameState();
}

class MotoGameState extends State<MotoGame> with SingleTickerProviderStateMixin, GameLoop {
  late final math.Random _rng = math.Random(widget.seed);
  double worldH = 560;
  int lane = 1;
  double x = _laneX[1];
  double speed = 230;
  double dist = 0, scroll = 0, _spawn = .6, boostTime = 0;
  int bolts = 0;
  final List<MotoObj> objs = [];
  bool over = false, newBest = false, crashed = false;
  double lean = 0;

  int get score => (dist / 8).round() + bolts * 25;

  static const _carColors = [Color(0xFFD93025), Color(0xFF1F5FD0), Color(0xFF1E9E4A), Color(0xFFF57C00), Color(0xFF7B2FBE), Color(0xFFEEEEEE)];

  @override
  void initState() {
    super.initState();
    startLoop();
  }

  void _reset() {
    lane = 1;
    x = _laneX[1];
    speed = 230;
    dist = scroll = boostTime = 0;
    _spawn = .6;
    bolts = 0;
    objs.clear();
    over = newBest = crashed = false;
  }

  void _steer(int d) {
    if (over) return;
    final n = (lane + d).clamp(0, 2);
    if (n != lane) {
      lane = n;
      Sfx.play('tick', volume: .4);
    }
  }

  @override
  void update(double dt) {
    if (over) return;
    final boost = boostTime > 0 ? 1.35 : 1.0;
    boostTime = math.max(0, boostTime - dt);
    speed = math.min(560, speed + 6.5 * dt);
    final v = speed * boost;
    dist += v * dt;
    scroll = (scroll + v * dt) % 80;
    final tx = _laneX[lane];
    final dx = tx - x;
    final step = dx.sign * math.min(dx.abs(), 520 * dt);
    x += step;
    lean += (clampd(dx / 40, -1, 1) * .45 - lean) * math.min(1, dt * 12);
    _spawn -= dt;
    if (_spawn <= 0) {
      final l = _rng.nextInt(3);
      final r = _rng.nextDouble();
      if (r < .2) {
        objs.add(MotoObj(l, -40, 2, kGameGold, 0));
      } else {
        objs.add(MotoObj(l, -60, r < .35 ? 1 : 0, _carColors[_rng.nextInt(_carColors.length)], 60 + _rng.nextDouble() * 70));
      }
      // never close all three lanes: leave a gap that gets shorter as the speed grows
      _spawn = clampd(1.15 - (speed - 230) / 420, .42, 1.15) * (.75 + _rng.nextDouble() * .5);
    }
    final bikeY = worldH * .8;
    for (final o in objs) {
      o.y += (v - o.speed) * dt;
    }
    objs.removeWhere((o) {
      if (o.y > worldH + 80) return true;
      final ox = _laneX[o.lane];
      final hw = o.kind == 1 ? 17.0 : 14.0, hh = o.kind == 1 ? 38.0 : 24.0;
      final hit = (ox - x).abs() < hw + 6 && (o.y - bikeY).abs() < hh + 20;
      if (!hit) return false;
      if (o.kind == 2) {
        bolts++;
        boostTime = 2.2;
        Sfx.play('coin');
        return true;
      }
      over = true;
      crashed = true;
      newBest = BestScores.submit('moto', score);
      Sfx.play('win_small');
      Sfx.buzz(heavy: true);
      return false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      worldH = box.maxHeight / (box.maxWidth / _w);
      return Stack(children: [
        GestureDetector(
          key: const ValueKey('moto_area'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _steer(d.localPosition.dx < box.maxWidth / 2 ? -1 : 1),
          onHorizontalDragEnd: (d) {
            final vx = d.primaryVelocity ?? 0;
            if (vx.abs() > 150) _steer(vx < 0 ? -1 : 1);
          },
          child: SizedBox.expand(child: RepaintBoundary(child: CustomPaint(painter: _MotoPainter(this)))),
        ),
        Positioned(
          top: 8,
          left: 12,
          child: HudChip(context.tr('Score $score', 'স্কোর $score'), key: const ValueKey('moto_score')),
        ),
        Positioned(
          top: 8,
          right: 12,
          child: HudChip('⚡ $bolts', color: kGameGold),
        ),
        if (over)
          ResultCard(
            emoji: '🏁',
            title: context.tr('Crashed!', 'দুর্ঘটনা!'),
            lines: [context.tr('Distance ${(dist / 10).round()} m', 'দূরত্ব ${(dist / 10).round()} মিটার'), context.tr('Bolts $bolts', 'বোল্ট $bolts'), context.tr('Score $score', 'স্কোর $score')],
            newBest: newBest,
            onAgain: () => setState(_reset),
          ),
      ]);
    });
  }
}

/// Chase-camera view: the road runs away to a horizon. The game keeps its flat world (x across, y down the screen, the bike at 80%
/// of the height); here that is turned into distance ahead of the bike and then into perspective.
class _MotoPainter extends CustomPainter {
  _MotoPainter(this.g);
  final MotoGameState g;

  static const _k = .0046; // how fast things shrink with distance

  late double _h, _hz, _yb;
  double _sc(double a) => 1 / (1 + _k * a);
  Offset _p(double x, double a) {
    final s = _sc(math.max(a, -60.0));
    return Offset(150 + (x - 150) * s, _hz + (_yb - _hz) * s);
  }

  Path _strip(double x0, double x1, double a0, double a1) {
    final p = Path()
      ..moveTo(_p(x0, a0).dx, _p(x0, a0).dy)
      ..lineTo(_p(x1, a0).dx, _p(x1, a0).dy)
      ..lineTo(_p(x1, a1).dx, _p(x1, a1).dy)
      ..lineTo(_p(x0, a1).dx, _p(x0, a1).dy)
      ..close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _w;
    canvas.save();
    canvas.scale(s);
    _h = size.height / s;
    _hz = _h * .24;
    _yb = g.worldH * .8;
    final full = Rect.fromLTWH(0, 0, _w, _h);
    // sky
    final sky = Rect.fromLTWH(0, 0, _w, _hz + 2);
    canvas.drawRect(sky, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B2A5E), Color(0xFF7B4A8C), Color(0xFFFFA45B)]).createShader(sky));
    canvas.drawCircle(Offset(205, _hz - 16), 22, Paint()..shader = const RadialGradient(colors: [Color(0xFFFFF3B0), Color(0x00FFC261)]).createShader(Rect.fromCircle(center: Offset(205, _hz - 16), radius: 46)));
    final mount = Path()
      ..moveTo(0, _hz)
      ..lineTo(0, _hz - 20)
      ..lineTo(40, _hz - 38)
      ..lineTo(85, _hz - 14)
      ..lineTo(130, _hz - 30)
      ..lineTo(190, _hz - 10)
      ..lineTo(240, _hz - 34)
      ..lineTo(_w, _hz - 16)
      ..lineTo(_w, _hz)
      ..close();
    canvas.drawPath(mount, Paint()..color = const Color(0xFF2A2350));
    // grass and road
    final grass = Rect.fromLTRB(0, _hz, _w, _h);
    canvas.drawRect(grass, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3E7A3F), Color(0xFF1C4A2A)]).createShader(grass));
    const far = 4000.0, near = -60.0;
    canvas.drawPath(_strip(_roadL - 6, _roadR + 6, near, far), Paint()..color = const Color(0xFFD9D9D9));
    final road = _strip(_roadL, _roadR, near, far);
    canvas.drawPath(road, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF45454F), Color(0xFF2B2B30)]).createShader(grass));
    // rumble strips and lane dashes scroll with the road
    for (var y = -520 + g.scroll; y < _h + 300; y += 40) {
      final red = ((y + 520 - g.scroll) ~/ 40).isEven;
      final a1 = _yb - y, a0 = _yb - (y + 40);
      canvas.drawPath(_strip(_roadL - 6, _roadL, a0, a1), Paint()..color = red ? const Color(0xFFD93025) : Colors.white);
      canvas.drawPath(_strip(_roadR, _roadR + 6, a0, a1), Paint()..color = red ? const Color(0xFFD93025) : Colors.white);
    }
    for (final lx in const [113.5, 186.5]) {
      for (var y = -480 + g.scroll; y < _h + 300; y += 80) {
        canvas.drawPath(_strip(lx - 1.5, lx + 1.5, _yb - (y + 40), _yb - y), Paint()..color = Colors.white70);
      }
    }
    // haze at the horizon
    canvas.drawRect(Rect.fromLTRB(0, _hz - 1, _w, _hz + 28), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x88FFB067), Color(0x00FFB067)]).createShader(Rect.fromLTRB(0, _hz, _w, _hz + 28)));

    // everything standing on the road, far to near
    final items = <(double, void Function())>[];
    for (var y = -520 + (g.dist % 120) - 120; y < _h + 200; y += 120) {
      final a = _yb - y;
      final odd = ((y / 120).floor()).isOdd;
      items.add((a, () => _tree(canvas, 14, a, odd)));
      items.add((a - 40, () => _tree(canvas, 286, a - 40, !odd)));
    }
    for (final o in g.objs) {
      final a = _yb - o.y;
      items.add((a, () => o.kind == 2 ? _bolt(canvas, _laneX[o.lane], a) : _car(canvas, _laneX[o.lane], a, o)));
    }
    items.add((0, () => _bike(canvas)));
    items.sort((a, b) => b.$1.compareTo(a.$1));
    for (final it in items) {
      if (it.$1 > 3000) continue;
      it.$2();
    }
    // speed lines when boosting
    if (g.boostTime > 0) {
      final r = math.Random(3);
      for (var i = 0; i < 14; i++) {
        final ang = r.nextDouble() * math.pi * 2;
        final d0 = 90 + r.nextDouble() * 60, d1 = d0 + 40 + r.nextDouble() * 60;
        final c = Offset(150, _hz + 40);
        canvas.drawLine(c + Offset(math.cos(ang), math.sin(ang)) * d0, c + Offset(math.cos(ang), math.sin(ang)) * d1, Paint()..color = const Color(0x33FFFFFF)..strokeWidth = 1.4);
      }
    }
    // soft vignette
    canvas.drawRect(full, Paint()..shader = RadialGradient(radius: 1.0, colors: const [Color(0x00000000), Color(0x55000000)], stops: const [.6, 1]).createShader(full));
    canvas.restore();
  }

  void _tree(Canvas canvas, double x, double a, bool pine) {
    if (a < -60) return;
    final k = _sc(a);
    final base = _p(x, a);
    if (base.dy > _h + 60) return;
    final fade = ((1 - (a - 900) / 800)).clamp(0.0, 1.0);
    canvas.drawOval(Rect.fromCenter(center: base, width: 34 * k, height: 8 * k), Paint()..color = Color.fromRGBO(0, 0, 0, .3 * fade));
    canvas.drawRect(Rect.fromLTWH(base.dx - 2.5 * k, base.dy - 14 * k, 5 * k, 14 * k), Paint()..color = Color.fromRGBO(90, 58, 30, fade));
    for (var i = 0; i < 3; i++) {
      final y = base.dy - (10 + i * 18) * k, w = (26 - i * 6) * k;
      final path = Path()
        ..moveTo(base.dx - w, y)
        ..lineTo(base.dx + w, y)
        ..lineTo(base.dx, y - 34 * k)
        ..close();
      canvas.drawPath(path, Paint()..color = Color.fromRGBO(34, 110, 56, fade));
      // the lit left half, flat colour (cheaper than a gradient per tree)
      canvas.drawPath(Path()..moveTo(base.dx - w, y)..lineTo(base.dx, y)..lineTo(base.dx, y - 34 * k)..close(), Paint()..color = Color.fromRGBO(70, 160, 80, fade * .75));
    }
  }

  void _car(Canvas canvas, double x, double a, MotoObj o) {
    if (a < -60) return;
    final k = _sc(a);
    final b = _p(x, a);
    if (b.dy > _h + 80) return;
    final truck = o.kind == 1;
    final w = (truck ? 54.0 : 44.0) * k, hgt = (truck ? 50.0 : 30.0) * k;
    final fade = (1 - (a - 1200) / 800).clamp(0.0, 1.0);
    final layer = fade < .999;
    if (layer) canvas.saveLayer(null, Paint()..color = Color.fromRGBO(255, 255, 255, fade));
    canvas.drawOval(Rect.fromCenter(center: b.translate(3 * k, 1 * k), width: w * 1.25, height: 9 * k), Paint()..color = const Color(0x66000000));
    // wheels
    for (final sx in [-1, 1]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: b.translate(sx * w * .43, -4 * k), width: 6 * k, height: 9 * k), Radius.circular(2 * k)), Paint()..color = const Color(0xFF0C0C0C));
    }
    final body = Rect.fromLTWH(b.dx - w / 2, b.dy - hgt, w, hgt - 4 * k);
    final c = o.color;
    canvas.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(4 * k)), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [lighten(c, .3), c, darken(c, .35)]).createShader(body));
    if (truck) {
      // cargo box with door seam
      canvas.drawLine(Offset(b.dx, body.top + 3 * k), Offset(b.dx, body.bottom - 3 * k), Paint()..color = const Color(0x44000000)..strokeWidth = math.max(.6, 1 * k));
      canvas.drawRect(Rect.fromLTRB(body.left, body.top, body.right, body.top + 3 * k), Paint()..color = const Color(0x33FFFFFF));
    } else {
      // roof and rear window
      final roof = Path()
        ..moveTo(body.left + w * .12, body.top)
        ..lineTo(body.right - w * .12, body.top)
        ..lineTo(body.right - w * .06, body.top - 6 * k)
        ..lineTo(body.left + w * .06, body.top - 6 * k)
        ..close();
      canvas.drawPath(roof, Paint()..color = lighten(c, .35));
      final glass = Rect.fromLTWH(body.left + w * .12, body.top + 2 * k, w * .76, hgt * .32);
      canvas.drawRRect(RRect.fromRectAndRadius(glass, Radius.circular(2 * k)), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9FB4C8), Color(0xFF1B2733)]).createShader(glass));
    }
    // tail lights and bumper
    for (final sx in [-1, 1]) {
      final tl = Rect.fromCenter(center: Offset(b.dx + sx * w * .36, body.bottom - hgt * .22), width: 6 * k, height: 3.2 * k);
      canvas.drawRect(tl.inflate(2 * k), Paint()..color = const Color(0x44FF2A1A));
      canvas.drawRect(tl, Paint()..color = const Color(0xFFFF3B2A));
    }
    canvas.drawRect(Rect.fromLTRB(body.left, body.bottom - 3 * k, body.right, body.bottom), Paint()..color = const Color(0xFF1A1A1A));
    if (layer) canvas.restore();
  }

  void _bolt(Canvas canvas, double x, double a) {
    if (a < -60) return;
    final k = _sc(a);
    final b = _p(x, a);
    final bob = math.sin(g.dist * .05) * 3 * k;
    canvas.drawOval(Rect.fromCenter(center: b, width: 22 * k, height: 6 * k), Paint()..color = const Color(0x55000000));
    final c = b.translate(0, -20 * k + bob);
    canvas.drawCircle(c, 20 * k, Paint()..shader = const RadialGradient(colors: [Color(0x66FFD54A), Color(0x00FFD54A)]).createShader(Rect.fromCircle(center: c, radius: 20 * k)));
    final path = Path()
      ..moveTo(c.dx + 3 * k, c.dy - 14 * k)
      ..lineTo(c.dx - 8 * k, c.dy + 2 * k)
      ..lineTo(c.dx - 1 * k, c.dy + 2 * k)
      ..lineTo(c.dx - 4 * k, c.dy + 14 * k)
      ..lineTo(c.dx + 8 * k, c.dy - 3 * k)
      ..lineTo(c.dx + 1 * k, c.dy - 3 * k)
      ..close();
    canvas.drawPath(path.shift(Offset(1.6 * k, 1.6 * k)), Paint()..color = const Color(0xFF9A6A00));
    canvas.drawPath(path, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFF3B0), kGameGold, Color(0xFFE59A00)]).createShader(path.getBounds()));
  }

  void _bike(Canvas canvas) {
    final b = Offset(g.x, _yb);
    canvas.drawOval(Rect.fromCenter(center: b.translate(4, 4), width: 34, height: 11), Paint()..color = const Color(0x77000000));
    canvas.save();
    canvas.translate(b.dx, b.dy);
    canvas.rotate(g.lean * .7);
    if (g.boostTime > 0) {
      final fl = 22 + math.sin(g.dist * .4) * 5;
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, -6), width: 18, height: fl), Paint()..shader = const RadialGradient(colors: [Color(0xFFFFF3B0), Color(0xAAFF8A00), Color(0x00FF8A00)]).createShader(Rect.fromCenter(center: const Offset(0, -6), width: 18, height: fl)));
    }
    final crashed = g.crashed;
    // rear tyre
    const tyre = Rect.fromLTWH(-5, -16, 10, 22);
    canvas.drawRRect(RRect.fromRectAndRadius(tyre, const Radius.circular(5)), Paint()..shader = const LinearGradient(colors: [Color(0xFF3A3A3A), Color(0xFF0C0C0C), Color(0xFF2A2A2A)]).createShader(tyre));
    // mudguard + tail
    final tail = Rect.fromLTWH(-8, -34, 16, 20);
    final bodyCol = crashed ? const Color(0xFF8A8A8A) : const Color(0xFFD93025);
    canvas.drawRRect(RRect.fromRectAndRadius(tail, const Radius.circular(7)), Paint()..shader = LinearGradient(colors: [lighten(bodyCol, .3), bodyCol, darken(bodyCol, .4)]).createShader(tail));
    canvas.drawRect(const Rect.fromLTWH(-5, -17, 10, 3), Paint()..color = const Color(0xFFFF3B2A));
    // rider: back, arms, helmet
    final back = Rect.fromCenter(center: const Offset(0, -46), width: 22, height: 26);
    canvas.drawRRect(RRect.fromRectAndRadius(back, const Radius.circular(10)), Paint()..shader = const LinearGradient(colors: [Color(0xFF3B4A66), Color(0xFF1B2438), Color(0xFF0E1424)]).createShader(back));
    canvas.drawLine(const Offset(-9, -52), const Offset(-19, -64), Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1B2438));
    canvas.drawLine(const Offset(9, -52), const Offset(19, -64), Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1B2438));
    canvas.drawRect(const Rect.fromLTWH(-23, -67, 46, 3.5), Paint()..color = const Color(0xFF111111));
    paintSphere(canvas, const Offset(0, -63), 9, crashed ? Colors.grey : const Color(0xFFFFC21A));
    canvas.drawRect(const Rect.fromLTWH(-6, -66, 12, 2.5), Paint()..color = const Color(0xAA111111));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MotoPainter old) => true;
}
