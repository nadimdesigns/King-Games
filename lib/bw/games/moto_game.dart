import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'play_kit.dart';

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
          child: SizedBox.expand(child: CustomPaint(painter: _MotoPainter(this))),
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

class _MotoPainter extends CustomPainter {
  _MotoPainter(this.g);
  final MotoGameState g;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _w;
    canvas.save();
    canvas.scale(s);
    final h = size.height / s;
    canvas.drawRect(Rect.fromLTWH(0, 0, _w, h), Paint()..color = const Color(0xFF1C4A2A));
    canvas.drawRect(Rect.fromLTRB(_roadL - 6, 0, _roadR + 6, h), Paint()..color = const Color(0xFFD9D9D9));
    canvas.drawRect(Rect.fromLTRB(_roadL, 0, _roadR, h), Paint()..color = const Color(0xFF2B2B30));
    // rumble strips and lane dashes scroll with the road
    for (var y = -80 + g.scroll; y < h; y += 40) {
      final red = ((y + 80 - g.scroll) ~/ 40).isEven;
      canvas.drawRect(Rect.fromLTWH(_roadL - 6, y, 6, 40), Paint()..color = red ? const Color(0xFFD93025) : Colors.white);
      canvas.drawRect(Rect.fromLTWH(_roadR, y, 6, 40), Paint()..color = red ? const Color(0xFFD93025) : Colors.white);
    }
    for (final lx in [113.5, 186.5]) {
      for (var y = -80 + g.scroll; y < h; y += 80) {
        canvas.drawRect(Rect.fromLTWH(lx - 1.5, y, 3, 40), Paint()..color = Colors.white70);
      }
    }
    for (final o in g.objs) {
      final ox = _laneX[o.lane];
      if (o.kind == 2) {
        final p = Path()
          ..moveTo(ox + 3, o.y - 14)
          ..lineTo(ox - 8, o.y + 2)
          ..lineTo(ox - 1, o.y + 2)
          ..lineTo(ox - 4, o.y + 14)
          ..lineTo(ox + 8, o.y - 3)
          ..lineTo(ox + 1, o.y - 3)
          ..close();
        canvas.drawCircle(Offset(ox, o.y), 17, Paint()..color = kGameGold.withValues(alpha: .25));
        canvas.drawPath(p, Paint()..color = kGameGold);
      } else {
        final w = o.kind == 1 ? 17.0 : 14.0, hh = o.kind == 1 ? 38.0 : 24.0;
        final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(ox, o.y), width: w * 2, height: hh * 2), const Radius.circular(6));
        canvas.drawRRect(r.shift(const Offset(2, 3)), Paint()..color = Colors.black38);
        canvas.drawRRect(r, Paint()..color = o.color);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(ox, o.y + hh * .25), width: w * 1.5, height: hh * .55), const Radius.circular(4)), Paint()..color = Colors.black54);
        canvas.drawRect(Rect.fromCenter(center: Offset(ox, o.y - hh * .72), width: w * 1.5, height: 3), Paint()..color = const Color(0xFFFFF3B0));
      }
    }
    // the bike, seen from behind
    final by = g.worldH * .8;
    canvas.save();
    canvas.translate(g.x, by);
    canvas.rotate(g.lean);
    if (g.boostTime > 0) {
      canvas.drawPath(
        Path()
          ..moveTo(-5, 22)
          ..lineTo(0, 22 + 30 + math.sin(g.dist * .3) * 6)
          ..lineTo(5, 22),
        Paint()..color = const Color(0xFFFF8A00),
      );
    }
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -24, 8, 48), const Radius.circular(4)), Paint()..color = const Color(0xFF111111)); // wheels / frame
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-8, -8, 16, 26), const Radius.circular(7)), Paint()..color = g.crashed ? Colors.grey : const Color(0xFFD93025)); // body
    canvas.drawCircle(const Offset(0, -6), 7, Paint()..color = const Color(0xFFFFC21A)); // helmet
    canvas.drawRect(const Rect.fromLTWH(-12, -17, 24, 3), Paint()..color = const Color(0xFF111111)); // handlebar
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MotoPainter old) => true;
}
