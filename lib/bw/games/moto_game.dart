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

  /// Which body style a car or truck has (cars: sedan, SUV, hatchback; trucks: container, tanker), picked from its speed.
  int get variant => (speed * 7).floor() % (kind == 1 ? 2 : 3);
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
    if (b.dy > _h + 100) return;
    final fade = (1 - (a - 1200) / 800).clamp(0.0, 1.0);
    final layer = fade < .999;
    if (layer) canvas.saveLayer(null, Paint()..color = Color.fromRGBO(255, 255, 255, fade));
    final v = o.variant;
    if (o.kind == 1) {
      v == 0 ? _container(canvas, b, k, o.color) : _tanker(canvas, b, k, o.color);
    } else {
      _carBody(canvas, b, k, o.color, v);
    }
    if (layer) canvas.restore();
  }

  void _tyre(Canvas canvas, Offset c, double w, double h) {
    final r = Rect.fromCenter(center: c, width: w, height: h);
    canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(w * .3)), Paint()..shader = const LinearGradient(colors: [Color(0xFF2E2E2E), Color(0xFF080808), Color(0xFF2A2A2A)]).createShader(r));
    canvas.drawRect(Rect.fromCenter(center: c.translate(0, h * .12), width: w * .5, height: h * .35), Paint()..color = const Color(0x33888888));
  }

  void _taillight(Canvas canvas, Rect r, {Color color = const Color(0xFFFF2A1A)}) {
    final gl = math.min(r.width, r.height) * .6;
    canvas.drawRRect(RRect.fromRectAndRadius(r.inflate(gl), Radius.circular(gl * 1.4)), Paint()..color = color.withValues(alpha: .16));
    canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(r.height * .3)), Paint()..shader = LinearGradient(colors: [lighten(color, .35), color, darken(color, .35)]).createShader(r));
    canvas.drawRect(Rect.fromLTWH(r.left + r.width * .1, r.top + r.height * .15, r.width * .8, r.height * .18), Paint()..color = const Color(0x66FFFFFF));
  }

  void _plate(Canvas canvas, Rect r) {
    canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(r.height * .15)), Paint()..color = const Color(0xFFF4F1E4));
    canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(r.height * .15)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(.4, r.height * .06)
          ..color = const Color(0xFF333333));
    final ink = Paint()..color = const Color(0xFF1B1B1B);
    for (var i = 0; i < 5; i++) {
      canvas.drawRect(Rect.fromLTWH(r.left + r.width * (.1 + i * .17), r.top + r.height * .28, r.width * .1, r.height * .44), ink);
    }
  }

  void _glass(Canvas canvas, Path p) {
    final r = p.getBounds();
    canvas.drawPath(p, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFA7BED4), Color(0xFF2A3A4A), Color(0xFF0F1822)], stops: [0, .5, 1]).createShader(r));
    canvas.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x66000000));
  }

  Path _trap(double cx, double yb, double yt, double wb, double wt) => Path()
    ..moveTo(cx - wb / 2, yb)
    ..lineTo(cx + wb / 2, yb)
    ..lineTo(cx + wt / 2, yt)
    ..lineTo(cx - wt / 2, yt)
    ..close();

  /// A car seen from behind and a little above. [v]: 0 sedan, 1 SUV, 2 hatchback.
  void _carBody(Canvas canvas, Offset b, double k, Color c, int v) {
    final w = 42.0 * k;
    final hh = (v == 1 ? 40.0 : v == 2 ? 32.0 : 34.0) * k;
    canvas.drawOval(Rect.fromCenter(center: b.translate(2 * k, 0), width: w * 1.3, height: 11 * k), Paint()..color = const Color(0x77000000));
    // tyres first: only their lower part shows under the body
    for (final s in const [-1.0, 1.0]) {
      _tyre(canvas, b.translate(s * w * .4, -hh * .13), w * .15, hh * .27);
    }
    double y(double f) => b.dy - hh * f; // a height as a fraction of the body height
    final bodyRect = Rect.fromLTRB(b.dx - w / 2, y(v == 1 ? .52 : .5), b.dx + w / 2, y(.09));
    final dark = darken(c, .45);
    // lower body: bumper and boot, lit from above
    canvas.drawRRect(RRect.fromRectAndRadius(bodyRect, Radius.circular(w * .09)), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [lighten(c, .32), c, dark]).createShader(bodyRect));
    // the roof and the cabin
    final cabinBottom = y(v == 1 ? .51 : .49);
    final cabinTop = y(v == 1 ? .9 : v == 2 ? .86 : .85);
    final wb = w * (v == 1 ? .9 : .84), wt = w * (v == 1 ? .86 : v == 2 ? .7 : .66);
    final cabin = _trap(b.dx, cabinBottom, cabinTop, wb, wt);
    canvas.drawPath(cabin, Paint()..color = darken(c, .2)); // the pillars
    final gb = cabinBottom - hh * .02, gt = cabinTop + hh * .03;
    _glass(canvas, _trap(b.dx, gb, gt, wb * .86, wt * .86));
    if (v == 1) {
      // wiper and the roof rails of an SUV
      canvas.drawLine(Offset(b.dx - wb * .1, gb - hh * .05), Offset(b.dx + wb * .24, gb - hh * .05), Paint()
        ..color = const Color(0xFF111111)
        ..strokeWidth = math.max(.5, k * .8));
    }
    // the roof top, seen from above
    final roofTop = _trap(b.dx, cabinTop, cabinTop - hh * .08, wt, wt * .94);
    canvas.drawPath(roofTop, Paint()..color = lighten(c, .38));
    if (v == 1) {
      for (final dx in const [-.3, .3]) {
        canvas.drawLine(Offset(b.dx + dx * wt, cabinTop - hh * .075), Offset(b.dx + dx * wt, cabinTop - hh * .005), Paint()
          ..color = const Color(0xFF222222)
          ..strokeWidth = math.max(.6, k));
      }
    }
    if (v == 2) {
      // spoiler lip on the hatch
      canvas.drawRect(Rect.fromCenter(center: Offset(b.dx, cabinTop + hh * .02), width: wt * 1.06, height: hh * .035), Paint()..color = darken(c, .3));
    }
    // the shut line of the boot or tailgate, and the badge
    final seam = Paint()
      ..color = const Color(0x55000000)
      ..strokeWidth = math.max(.5, .7 * k);
    canvas.drawLine(Offset(b.dx - w * .46, y(.46)), Offset(b.dx + w * .46, y(.46)), seam);
    canvas.drawCircle(Offset(b.dx, y(.385)), w * .035, Paint()..color = const Color(0xFFD7D7D7));
    // bumper: a dark valance with the plate and the exhaust
    final valance = Rect.fromLTRB(b.dx - w * .47, y(.2), b.dx + w * .47, y(.085));
    canvas.drawRRect(RRect.fromRectAndRadius(valance, Radius.circular(w * .04)), Paint()..color = const Color(0xFF1B1B1F));
    canvas.drawRect(Rect.fromLTRB(valance.left + w * .02, valance.top + hh * .02, valance.right - w * .02, valance.top + hh * .035), Paint()..color = const Color(0x33FFFFFF));
    _plate(canvas, Rect.fromCenter(center: Offset(b.dx, y(.31)), width: w * .27, height: hh * .1));
    canvas.drawOval(Rect.fromCenter(center: Offset(b.dx + w * .3, y(.1)), width: w * .1, height: hh * .05), Paint()..color = const Color(0xFF3A3A3A));
    // tail lights: wide on a sedan, tall bars on an SUV
    if (v == 1) {
      for (final s in const [-1.0, 1.0]) {
        _taillight(canvas, Rect.fromCenter(center: Offset(b.dx + s * w * .43, y(.36)), width: w * .08, height: hh * .26));
      }
    } else {
      for (final s in const [-1.0, 1.0]) {
        _taillight(canvas, Rect.fromCenter(center: Offset(b.dx + s * w * .34, y(.405)), width: w * .24, height: hh * .075));
      }
      if (v == 0) canvas.drawRect(Rect.fromCenter(center: Offset(b.dx, y(.405)), width: w * .2, height: hh * .018), Paint()..color = const Color(0xCCFF2A1A));
    }
    // mirrors
    for (final s in const [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(b.dx + s * (wb / 2 + w * .025), cabinBottom + hh * .03), width: w * .07, height: hh * .06), Paint()..color = darken(c, .1));
    }
  }

  /// A box truck from behind: ribbed container, two doors with locking bars, tail lights, mud flaps and a striped under-run bar.
  void _container(Canvas canvas, Offset b, double k, Color c) {
    final w = 54.0 * k, hh = 64.0 * k;
    double y(double f) => b.dy - hh * f;
    canvas.drawOval(Rect.fromCenter(center: b.translate(2 * k, 0), width: w * 1.25, height: 12 * k), Paint()..color = const Color(0x77000000));
    for (final s in const [-1.0, 1.0]) {
      _tyre(canvas, b.translate(s * w * .39, -hh * .1), w * .19, hh * .2);
    }
    // the cab top peeks over the container
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(b.dx - w * .38, y(1.1), b.dx + w * .38, y(.99)), Radius.circular(w * .05)), Paint()..color = darken(c, .35));
    // the container
    final box = Rect.fromLTRB(b.dx - w / 2, y(.98), b.dx + w / 2, y(.2));
    canvas.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(w * .025)), Paint()..shader = LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [darken(c, .25), lighten(c, .12), c, darken(c, .3)], stops: const [0, .3, .65, 1]).createShader(box));
    // roof seen from above
    canvas.drawPath(_trap(b.dx, y(.98), y(1.0), w * .98, w * .96), Paint()..color = lighten(c, .45));
    final rib = Paint()
      ..color = const Color(0x2A000000)
      ..strokeWidth = math.max(.5, .8 * k);
    for (var i = 1; i < 8; i++) {
      canvas.drawLine(Offset(box.left + box.width * i / 8, box.top + hh * .03), Offset(box.left + box.width * i / 8, box.bottom - hh * .02), rib);
    }
    // doors: seam, locking bars and handles
    canvas.drawLine(Offset(b.dx, box.top + hh * .02), Offset(b.dx, box.bottom), Paint()
      ..color = const Color(0x77000000)
      ..strokeWidth = math.max(.7, 1.2 * k));
    for (final dx in const [-.3, -.12, .12, .3]) {
      canvas.drawLine(Offset(b.dx + dx * w, box.top + hh * .06), Offset(b.dx + dx * w, box.bottom - hh * .04), Paint()
        ..color = const Color(0xFFB9BEC4)
        ..strokeWidth = math.max(.6, 1.1 * k));
      canvas.drawRect(Rect.fromCenter(center: Offset(b.dx + dx * w, y(.55)), width: w * .035, height: hh * .05), Paint()..color = const Color(0xFF6A7078));
    }
    // red and white conspicuity strip along the bottom of the doors
    for (var i = 0; i < 12; i++) {
      canvas.drawRect(Rect.fromLTWH(box.left + box.width * i / 12, box.bottom - hh * .06, box.width / 12, hh * .035), Paint()..color = i.isEven ? const Color(0xFFE53A2C) : Colors.white);
    }
    // under-run bar, tail lights, plate, mud flaps
    canvas.drawRect(Rect.fromLTRB(b.dx - w * .46, y(.2), b.dx + w * .46, y(.145)), Paint()..color = const Color(0xFF2B2B2E));
    for (final s in const [-1.0, 1.0]) {
      _taillight(canvas, Rect.fromCenter(center: Offset(b.dx + s * w * .44, y(.3)), width: w * .06, height: hh * .1));
      canvas.drawRect(Rect.fromCenter(center: Offset(b.dx + s * w * .44, y(.2)), width: w * .06, height: hh * .03), Paint()..color = const Color(0xFFFFA11A));
      canvas.drawRect(Rect.fromLTRB(b.dx + s * w * .36 - w * .05, y(.16), b.dx + s * w * .36 + w * .05, y(.03)), Paint()..color = const Color(0xFF111111));
    }
    _plate(canvas, Rect.fromCenter(center: Offset(b.dx, y(.165)), width: w * .26, height: hh * .075));
  }

  /// A tanker from behind: a round silver tank on a dark chassis, with bands, a hazard label and a ladder.
  void _tanker(Canvas canvas, Offset b, double k, Color c) {
    final w = 54.0 * k, hh = 62.0 * k;
    double y(double f) => b.dy - hh * f;
    canvas.drawOval(Rect.fromCenter(center: b.translate(2 * k, 0), width: w * 1.25, height: 12 * k), Paint()..color = const Color(0x77000000));
    for (final s in const [-1.0, 1.0]) {
      _tyre(canvas, b.translate(s * w * .4, -hh * .1), w * .19, hh * .2);
    }
    // chassis and under-run bar
    canvas.drawRect(Rect.fromLTRB(b.dx - w * .44, y(.28), b.dx + w * .44, y(.14)), Paint()..color = const Color(0xFF26262A));
    // the tank is a circle seen end-on
    final centre = Offset(b.dx, y(.64));
    final r = w * .46;
    final rect = Rect.fromCircle(center: centre, radius: r);
    canvas.drawCircle(centre, r, Paint()..shader = const RadialGradient(center: Alignment(-.35, -.4), radius: 1.05, colors: [Color(0xFFF3F6F8), Color(0xFFB6BDC4), Color(0xFF59616A)], stops: [0, .55, 1]).createShader(rect));
    canvas.drawCircle(centre, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(.8, 1.4 * k)
      ..color = const Color(0xFF3A4048));
    canvas.drawCircle(centre, r * .86, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(.6, 1 * k)
      ..color = c.withValues(alpha: .85));
    // end cap with a manhole, and the hazard diamond
    canvas.drawCircle(centre.translate(0, -r * .1), r * .22, Paint()..color = const Color(0xFF8A929A));
    canvas.drawCircle(centre.translate(0, -r * .1), r * .22, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(.5, .9 * k)
      ..color = const Color(0xFF2B3036));
    final d = r * .2;
    final dc = centre.translate(0, r * .42);
    canvas.drawPath(Path()..moveTo(dc.dx, dc.dy - d)..lineTo(dc.dx + d, dc.dy)..lineTo(dc.dx, dc.dy + d)..lineTo(dc.dx - d, dc.dy)..close(), Paint()..color = const Color(0xFFE53A2C));
    canvas.drawPath(Path()..moveTo(dc.dx, dc.dy - d * .55)..lineTo(dc.dx + d * .55, dc.dy)..lineTo(dc.dx, dc.dy + d * .55)..lineTo(dc.dx - d * .55, dc.dy)..close(), Paint()..color = Colors.white);
    // ladder on one side
    canvas.drawLine(Offset(b.dx + r * .7, y(.28)), Offset(b.dx + r * .7, y(.92)), Paint()
      ..color = const Color(0xFF30363C)
      ..strokeWidth = math.max(.6, 1 * k));
    // lights and plate
    for (final s in const [-1.0, 1.0]) {
      _taillight(canvas, Rect.fromCenter(center: Offset(b.dx + s * w * .42, y(.23)), width: w * .07, height: hh * .08));
      canvas.drawRect(Rect.fromLTRB(b.dx + s * w * .36 - w * .05, y(.14), b.dx + s * w * .36 + w * .05, y(.03)), Paint()..color = const Color(0xFF111111));
    }
    _plate(canvas, Rect.fromCenter(center: Offset(b.dx, y(.2)), width: w * .26, height: hh * .075));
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

  /// The player's sports bike and rider from behind and above: drawn from the front of the bike to the back, so the near parts
  /// (tail, rear tyre, exhausts) cover the far ones.
  void _bike(Canvas canvas) {
    final b = Offset(g.x, _yb);
    final crashed = g.crashed;
    Color tint(Color c) => crashed ? Color.lerp(c, const Color(0xFF7A7A7A), .75)! : c;
    final body = tint(const Color(0xFFD93025));
    final leather = tint(const Color(0xFF1C2233));
    final accent = tint(const Color(0xFFFFC21A));
    final metal = tint(const Color(0xFFB8BEC6));
    canvas.drawOval(Rect.fromCenter(center: b.translate(3, 3), width: 46, height: 13), Paint()..color = const Color(0x88000000));
    canvas.save();
    canvas.translate(b.dx, b.dy);
    canvas.rotate(g.lean * .7);
    // nitro flames out of the two exhausts
    if (g.boostTime > 0) {
      final fl = 24 + math.sin(g.dist * .4) * 6;
      for (final sx in const [-13.0, 13.0]) {
        final r = Rect.fromCenter(center: Offset(sx, -8 + fl * .3), width: 9, height: fl);
        canvas.drawOval(r, Paint()..shader = const RadialGradient(colors: [Color(0xFFFFF3B0), Color(0xCCFF8A00), Color(0x00FF3A00)]).createShader(r));
      }
    }

    // ---- the front of the bike, far away: windscreen, mirrors, handlebar and fork
    final screen = Path()
      ..moveTo(-11, -94)
      ..quadraticBezierTo(0, -108, 11, -94)
      ..close();
    canvas.drawPath(screen, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint(const Color(0xCC6FA8D8)), tint(const Color(0xDD1B3550))]).createShader(screen.getBounds()));
    canvas.drawPath(screen, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = tint(const Color(0xFF223046)));
    for (final s in const [-1.0, 1.0]) {
      // mirror on a stalk
      canvas.drawLine(Offset(s * 19, -80), Offset(s * 24, -88), Paint()
        ..color = const Color(0xFF222222)
        ..strokeWidth = 1.6);
      final m = Rect.fromCenter(center: Offset(s * 25, -89), width: 7, height: 5);
      canvas.drawOval(m, Paint()..color = body);
      canvas.drawOval(m.deflate(1.2), Paint()..color = tint(const Color(0xFF9DB9D2)));
    }
    // handlebar with its grips
    canvas.drawLine(const Offset(-23, -77), const Offset(23, -77), Paint()
      ..color = metal
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round);
    // fuel tank: the dark top of it between the knees
    final tank = Path()
      ..moveTo(-9, -62)
      ..quadraticBezierTo(-12, -78, -6, -86)
      ..lineTo(6, -86)
      ..quadraticBezierTo(12, -78, 9, -62)
      ..close();
    canvas.drawPath(tank, Paint()..shader = LinearGradient(colors: [lighten(body, .3), body, darken(body, .4)]).createShader(tank.getBounds()));

    // ---- rider: knees, torso, arms, helmet
    for (final s in const [-1.0, 1.0]) {
      limb(canvas, Offset(s * 8, -52), Offset(s * 15.5, -63), 10, 8, leather, outline: .8);
      canvas.drawOval(Rect.fromCenter(center: Offset(s * 18, -63), width: 5, height: 8), Paint()..color = accent); // knee slider
      limb(canvas, Offset(s * 15.5, -63), Offset(s * 13.5, -46), 7, 6, tint(const Color(0xFF12151F)), outline: .6); // boot
    }
    // back: hips, jacket and the aero hump
    final hips = Rect.fromCenter(center: const Offset(0, -52), width: 22, height: 11);
    canvas.drawRRect(RRect.fromRectAndRadius(hips, const Radius.circular(5)), Paint()..color = darken(leather, .25));
    final back = Path()
      ..moveTo(-10, -52)
      ..quadraticBezierTo(-15, -64, -13, -73)
      ..quadraticBezierTo(0, -79, 13, -73)
      ..quadraticBezierTo(15, -64, 10, -52)
      ..close();
    canvas.drawPath(back, Paint()..shader = LinearGradient(colors: [lighten(leather, .3), leather, darken(leather, .5)]).createShader(back.getBounds()));
    canvas.drawPath(
        back,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x66000000));
    // shoulder panels, a reflective band and the hump with the team mark
    for (final s in const [-1.0, 1.0]) {
      final p = Path()
        ..moveTo(s * 7, -75)
        ..lineTo(s * 13.5, -73)
        ..quadraticBezierTo(s * 15, -66, s * 13, -62)
        ..lineTo(s * 8, -66)
        ..close();
      canvas.drawPath(p, Paint()..color = body);
    }
    canvas.drawRect(const Rect.fromLTWH(-11.5, -59, 23, 2.2), Paint()..color = tint(const Color(0xCCD8E3EA)));
    final hump = Path()
      ..moveTo(-6, -58)
      ..quadraticBezierTo(-7.5, -70, 0, -73)
      ..quadraticBezierTo(7.5, -70, 6, -58)
      ..close();
    canvas.drawPath(hump, Paint()..shader = LinearGradient(colors: [lighten(body, .25), body, darken(body, .4)]).createShader(hump.getBounds()));
    final kg = TextPainter(text: TextSpan(text: 'KG', style: TextStyle(color: tint(Colors.white), fontSize: 6.5, fontWeight: FontWeight.w900)), textDirection: TextDirection.ltr)..layout();
    kg.paint(canvas, Offset(-kg.width / 2, -69));
    // arms reach forward to the grips
    for (final s in const [-1.0, 1.0]) {
      limb(canvas, Offset(s * 11, -70), Offset(s * 18, -65), 7.5, 6.5, leather, outline: .8);
      canvas.drawCircle(Offset(s * 18, -65), 3.2, Paint()..color = body); // elbow guard
      limb(canvas, Offset(s * 18, -65), Offset(s * 20, -74), 5.8, 4.8, leather, outline: .8);
      final glove = Rect.fromCenter(center: Offset(s * 20.5, -76), width: 7.5, height: 7);
      canvas.drawRRect(RRect.fromRectAndRadius(glove, const Radius.circular(3)), Paint()..color = tint(const Color(0xFF0E1018)));
      canvas.drawRect(Rect.fromCenter(center: Offset(s * 20.5, -78.5), width: 6, height: 1.4), Paint()..color = accent);
    }
    // helmet
    final helmetCol = crashed ? const Color(0xFF8A8A8A) : const Color(0xFFFFC21A);
    paintSphere(canvas, const Offset(0, -83), 9.6, helmetCol);
    canvas.drawRect(const Rect.fromLTWH(-1.7, -92.4, 3.4, 18), Paint()..color = tint(const Color(0xFF16305A)));
    canvas.drawRect(const Rect.fromLTWH(-.5, -92.4, 1, 18), Paint()..color = const Color(0x88FFFFFF));
    canvas.drawPath(Path()..moveTo(-5.5, -76)..quadraticBezierTo(0, -73, 5.5, -76)..lineTo(4, -73.5)..quadraticBezierTo(0, -71.5, -4, -73.5)..close(), Paint()..color = tint(const Color(0xFF14141C))); // neck roll
    canvas.drawPath(Path()..moveTo(-3.5, -91)..lineTo(3.5, -91)..lineTo(2.5, -94.5)..lineTo(-2.5, -94.5)..close(), Paint()..color = darken(helmetCol, .35)); // rear spoiler

    // ---- the rear of the bike, the nearest part
    // seat and tail cowl
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, -48), width: 20, height: 9), Paint()..color = const Color(0xFF0E0E12));
    final tail = Path()
      ..moveTo(-8.5, -29)
      ..quadraticBezierTo(-10.5, -44, -6, -53)
      ..quadraticBezierTo(0, -57, 6, -53)
      ..quadraticBezierTo(10.5, -44, 8.5, -29)
      ..close();
    canvas.drawPath(tail, Paint()..shader = LinearGradient(colors: [lighten(body, .35), body, darken(body, .45)]).createShader(tail.getBounds()));
    canvas.drawPath(
        tail,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x55000000));
    canvas.drawLine(const Offset(0, -33), const Offset(0, -53), Paint()
      ..color = tint(const Color(0xAAFFFFFF))
      ..strokeWidth = 2.2);
    // LED tail light
    final led = Rect.fromCenter(center: const Offset(0, -31), width: 13, height: 3);
    canvas.drawRRect(RRect.fromRectAndRadius(led.inflate(3), const Radius.circular(4)), Paint()..color = const Color(0x44FF2A1A));
    canvas.drawRRect(RRect.fromRectAndRadius(led, const Radius.circular(1.5)), Paint()..color = const Color(0xFFFF3B2A));
    // swing arm, chain and brake caliper
    for (final s in const [-1.0, 1.0]) {
      canvas.drawRect(Rect.fromLTRB(s < 0 ? -11.5 : 7.5, -27, s < 0 ? -7.5 : 11.5, -4), Paint()..color = tint(const Color(0xFF3A3F48)));
    }
    canvas.drawLine(const Offset(-9.5, -26), const Offset(-9.5, -5), Paint()
      ..color = tint(const Color(0xFFC9A227))
      ..strokeWidth = 1.2);
    canvas.drawRect(const Rect.fromLTWH(8, -15, 3.5, 6), Paint()..color = body);
    // rear tyre with tread and the hugger over it
    const tyre = Rect.fromLTWH(-6.5, -24, 13, 27);
    canvas.drawRRect(RRect.fromRectAndRadius(tyre, const Radius.circular(5.5)), Paint()..shader = const LinearGradient(colors: [Color(0xFF353535), Color(0xFF080808), Color(0xFF2A2A2A)]).createShader(tyre));
    final tread = Paint()
      ..color = const Color(0x44CCCCCC)
      ..strokeWidth = 1;
    for (var y = -20.0; y < 1; y += 4.5) {
      canvas.drawLine(Offset(-5.2, y), Offset(5.2, y + 1.6), tread);
    }
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-8, -33, 16, 11), const Radius.circular(5)), Paint()..color = tint(const Color(0xFF16181F)));
    // number plate on the hugger
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5.2, -29.5, 10.4, 5.5), const Radius.circular(1)), Paint()..color = tint(const Color(0xFFF4F1E4)));
    canvas.drawRect(const Rect.fromLTWH(-4, -28, 1.6, 2.6), Paint()..color = const Color(0xFF1B1B1B));
    canvas.drawRect(const Rect.fromLTWH(-1.6, -28, 1.6, 2.6), Paint()..color = const Color(0xFF1B1B1B));
    canvas.drawRect(const Rect.fromLTWH(.8, -28, 1.6, 2.6), Paint()..color = const Color(0xFF1B1B1B));
    canvas.drawRect(const Rect.fromLTWH(3, -28, 1.2, 2.6), Paint()..color = const Color(0xFF1B1B1B));
    // twin exhaust cans pointing at us
    for (final s in const [-1.0, 1.0]) {
      limb(canvas, Offset(s * 14, -41), Offset(s * 13, -14), 6.5, 7.5, metal, outline: .8, shade: .35);
      canvas.drawOval(Rect.fromCenter(center: Offset(s * 13, -13.5), width: 7, height: 4.6), Paint()..color = const Color(0xFF1B1B1F));
      canvas.drawOval(Rect.fromCenter(center: Offset(s * 13, -13.2), width: 4, height: 2.4), Paint()..color = const Color(0xFF050505));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MotoPainter old) => true;
}
