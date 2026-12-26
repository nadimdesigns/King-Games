import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'play_kit.dart';
import 'moto_scene.dart';

const _w = 300.0; // world width; the height follows the screen
const kLaneX = [77.0, 150.0, 223.0];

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
  double x = kLaneX[1];
  double speed = 230;
  double dist = 0, scroll = 0, _spawn = .6, boostTime = 0;
  int bolts = 0;
  final List<MotoObj> objs = [];
  bool over = false, newBest = false, crashed = false;
  double lean = 0, camX = 0, time = 0, crashT = 0, boostK = 0;

  int get score => (dist / 8).round() + bolts * 25;

  static const _carColors = [Color(0xFFD93025), Color(0xFF1F5FD0), Color(0xFF1E9E4A), Color(0xFFF57C00), Color(0xFF7B2FBE), Color(0xFFEEEEEE)];

  @override
  void initState() {
    super.initState();
    startLoop();
  }

  void _reset() {
    lane = 1;
    x = kLaneX[1];
    speed = 230;
    dist = scroll = boostTime = 0;
    _spawn = .6;
    bolts = 0;
    objs.clear();
    over = newBest = crashed = false;
    crashT = boostK = 0;
    camX = 0;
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
    time += dt;
    if (over) {
      crashT += dt;
      return;
    }
    final boost = boostTime > 0 ? 1.35 : 1.0;
    boostTime = math.max(0, boostTime - dt);
    speed = math.min(560, speed + 6.5 * dt);
    final v = speed * boost;
    dist += v * dt;
    scroll = (scroll + v * dt) % 80;
    final tx = kLaneX[lane];
    final dx = tx - x;
    final step = dx.sign * math.min(dx.abs(), 520 * dt);
    x += step;
    lean += (clampd(dx / 40, -1, 1) * .45 - lean) * math.min(1, dt * 12);
    camX += ((x - 150) * kMx * .78 - camX) * math.min(1, dt * 5);
    boostK += ((boostTime > 0 ? 1.0 : 0.0) - boostK) * math.min(1, dt * 4);
    _spawn -= dt;
    if (_spawn <= 0) {
      final l = _rng.nextInt(3);
      final r = _rng.nextDouble();
      if (r < .2) {
        objs.add(MotoObj(l, -400, 2, kGameGold, 0));
      } else {
        objs.add(MotoObj(l, -420, r < .35 ? 1 : 0, _carColors[_rng.nextInt(_carColors.length)], 60 + _rng.nextDouble() * 70));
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
      final ox = kLaneX[o.lane];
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
          child: SizedBox.expand(child: RepaintBoundary(child: CustomPaint(painter: MotoScenePainter(this)))),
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
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: Center(child: HudChip('${(speed * (boostTime > 0 ? 1.35 : 1.0) * .36).round()} km/h', key: const ValueKey('moto_speed'))),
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
