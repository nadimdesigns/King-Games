import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../i18n.dart';
import '../sfx.dart';
import '../widgets/glass.dart';
import '../widgets/tap.dart';
import 'moto_cockpit.dart';
import 'moto_scene.dart';
import 'play_kit.dart';

/// Metres from the middle of the road to the middle of each lane; the road itself is 10.8 m wide.
const kLaneM = [-3.6, 0.0, 3.6];

/// Top speed of each gear (km/h, index = gear) and how hard the engine pulls in it (km/h per second).
const kGearTop = [0.0, 38.0, 70.0, 106.0, 146.0, 190.0, 245.0];
const _gearPull = [0.0, 40.0, 32.0, 25.0, 19.0, 14.0, 10.5];

class MotoGameScreen extends StatelessWidget {
  const MotoGameScreen({super.key, this.seed});
  final int? seed;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(child: MotoGame(seed: seed)),
        Positioned(
          top: pad.top + 8,
          left: 12,
          child: BwTap(
            onTap: () => Navigator.of(context).maybePop(),
            child: const Glass(radius: 21, blur: 0, tint: Color(0xFF0A1226), strength: 1.4, child: SizedBox(width: 42, height: 42, child: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 23))),
          ),
        ),
        Positioned(
          top: pad.top + 8,
          right: 12,
          child: ValueListenableBuilder<bool>(
            valueListenable: Sfx.enabled,
            builder: (context, on, _) => BwTap(
              onTap: () => Sfx.enabled.value = !on,
              child: Glass(radius: 21, blur: 0, tint: const Color(0xFF0A1226), strength: 1.4, child: SizedBox(width: 42, height: 42, child: Icon(on ? Icons.volume_up_rounded : Icons.volume_off_rounded, color: on ? Colors.white : Colors.white54, size: 22))),
            ),
          ),
        ),
      ]),
    );
  }
}

/// A vehicle (or a bolt) on the road. [z] is how many metres it is ahead of the rider (negative once passed), [lx] its lateral position.
class MotoObj {
  MotoObj(this.lane, this.z, this.kind, this.color, this.speed, {double? baseX, this.weave = 0, this.phase = 0}) : _base = baseX ?? kLaneM[lane] {
    lx = _base;
  }

  /// Which body style a car or truck has (cars: sedan, SUV, hatchback; trucks: container, tanker), picked from its speed.
  int get variant => (speed * 7).floor() % (kind == 1 ? 2 : 3);

  final int lane;
  final double _base;

  /// Where it is across the road: its lane, plus a gentle side-to-side weave for the riders (who never hold a straight line).
  double lx = 0;
  final double weave, phase;
  double z;

  /// After the rider hits it: seconds since, and which way it is thrown.
  double hitT = 0, hitDir = 0;
  bool hit = false;
  void sway(double t) => lx = _base + (weave == 0 ? 0 : math.sin(t * 1.3 + phase) * weave + math.sin(t * .47 + phase * 2) * weave * .5);
  final int kind; // 0 car, 1 truck, 2 bolt, 3 motorbike
  final Color color;
  final double speed; // own speed in m/s
  bool passed = false;

  /// Traffic is drawn a bit larger than life so that it reads on a phone screen, and it hits as large as it looks.
  double get scale => kind == 1 ? 1.12 : kind == 2 ? 1 : 1.3;
  double get hw => (kind == 1 ? 1.3 : kind == 2 ? .8 : kind == 3 ? .42 : .95) * scale;
  double get hl => (kind == 1 ? 4.9 : kind == 2 ? .8 : kind == 3 ? 1.1 : 2.25) * scale;
}

class MotoPopup {
  MotoPopup(this.text, this.t0);
  final String text;
  final double t0;
}

class MotoGame extends StatefulWidget {
  const MotoGame({super.key, this.seed});
  final int? seed;
  @override
  State<MotoGame> createState() => MotoGameState();
}

class MotoGameState extends State<MotoGame> with SingleTickerProviderStateMixin, GameLoop {
  late final math.Random _rng = math.Random(widget.seed);

  // ---- the ride
  double kmh = 0; // speed
  double px = 0, vx = 0; // lateral position (m from the road's middle) and speed
  double lean = 0; // -1 .. 1, how far the bike leans
  double distM = 0, time = 0, crashT = 0, brakeK = 0, shake = 0;
  int gear = 1;
  double rpm = .2, shiftT = 0, countdown = 2.4;
  bool braking = false;

  // ---- score
  int bolts = 0, combo = 0, nearPts = 0;
  double comboT = 0;
  final List<MotoPopup> popups = [];
  bool crashed = false, newBest = false;

  final List<MotoObj> objs = [];
  double _spawnT = 1.2, _boltT = 3;
  static const _laneSpeeds = [15.5, 20.5, 26.5]; // m/s: the slow lane is on the left, as in a car-driving country
  static const _carColors = [Color(0xFFD93025), Color(0xFF1F5FD0), Color(0xFF1E9E4A), Color(0xFFF57C00), Color(0xFF7B2FBE), Color(0xFFEEEEEE)];

  bool get over => crashed;
  double get speed => kmh / 3.6;
  double get spK => clampd((kmh - 60) / 180, 0, 1);
  int get score => (distM / 2).round() + bolts * 25 + nearPts;
  bool get showResult => crashed && crashT > 1.1;

  // ---- steering: the phone's tilt, read relative to how it is held when the run starts, plus a sideways finger drag
  static bool tiltOn = true;
  StreamSubscription<AccelerometerEvent>? _tiltSub;
  double _tiltBase = 0, _tilt = 0, _calT = 0;
  bool _calFresh = true;
  final Stopwatch _sw = Stopwatch();
  double _frame = .016;

  /// True when the phone cannot keep up (under ~30 frames a second): the scene then skips its finer details.
  bool lowQuality = false;

  @override
  double get maxDt => .12;
  double _drag = 0;
  bool _down = false;
  double _x0 = 0;

  /// Steering input -1 (full left) .. 1 (full right).
  double get steerIn {
    var t = 0.0;
    if (tiltOn) {
      // about 4 degrees of dead zone, full lock at about 28 degrees, and a curve that is gentle near the middle
      final k = clampd((_tilt.abs() - .7) / 3.9, 0, 1);
      t = _tilt.sign * math.pow(k, 1.45).toDouble();
    }
    return clampd(t + _drag, -1, 1);
  }

  @override
  void initState() {
    super.initState();
    startLoop();
    try {
      _tiltSub = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen((e) => onTilt(e.x), onError: (_) {}, cancelOnError: false);
    } catch (_) {
      // no motion sensor (desktop, web, tests): a sideways finger drag steers instead
    }
  }

  @override
  void dispose() {
    _tiltSub?.cancel();
    super.dispose();
  }

  void _recalibrate() {
    _calFresh = true;
    _calT = .8;
    _tilt = 0;
  }

  /// One reading of the sensor's x axis (m/s²; negative when the right edge of the phone goes down).
  @visibleForTesting
  void onTilt(double x) {
    final v = -x;
    // while the 3-2-1 runs the player is getting settled: whatever pose the phone is in then is "straight ahead"
    if (countdown > 0 || _calT > 0) {
      _tiltBase = _calFresh ? v : _tiltBase + (v - _tiltBase) * .12;
      _calFresh = false;
      _tilt = 0;
      return;
    }
    _tilt += (v - _tiltBase - _tilt) * .16; // smoothed, so a shaky hand or a bumpy bus does not twitch the bike
  }

  /// Test hook: pretend a finger is dragged to the side (-1 .. 1).
  @visibleForTesting
  set dragSteer(double v) => _drag = v;

  @visibleForTesting
  set holdBrake(bool v) => braking = v;

  void _reset() {
    kmh = 0;
    px = vx = lean = 0;
    distM = crashT = brakeK = shake = 0;
    gear = 1;
    rpm = .2;
    shiftT = 0;
    countdown = 2.4;
    braking = false;
    bolts = combo = nearPts = 0;
    comboT = 0;
    popups.clear();
    crashed = newBest = false;
    objs.clear();
    _spawnT = 1.2;
    _boltT = 3;
    _recalibrate();
  }

  int _gearFor(double v) {
    for (var g = 1; g < 6; g++) {
      if (v < kGearTop[g]) return g;
    }
    return 6;
  }

  @override
  void update(double dt) {
    // frame-rate health: an average of the real time between frames
    if (!_sw.isRunning) _sw.start();
    final real = _sw.elapsedMicroseconds / 1e6;
    _sw.reset();
    if (real < .5) _frame += (real - _frame) * .06;
    if (_frame > .036) lowQuality = true;
    if (_frame < .026) lowQuality = false;
    // slow frames are cut into small steps: the bike keeps its real speed even when the phone draws only 15 frames a second
    var left = dt;
    while (left > 1e-6) {
      final d = math.min(left, 1 / 30);
      left -= d;
      _step(d);
    }
  }

  void _step(double dt) {
    time += dt;
    _calT -= dt;
    popups.removeWhere((p) => time - p.t0 > 1.3);
    if (crashed) {
      crashT += dt;
      kmh = math.max(0, kmh - 90 * dt);
      distM += speed * dt;
      for (final o in objs) {
        o.z += (o.speed - speed) * dt;
        if (o.hit) {
          o.hitT += dt;
          o.z += 46 * dt * math.max(0.0, 1 - o.hitT * .9); // thrown forward by the blow
        }
      }
      shake = math.max(0, 1 - crashT / 1.6);
      return;
    }
    if (countdown > 0) {
      countdown -= dt;
      rpm = .25 + .08 * math.sin(time * 30) + (countdown < .5 ? .3 : 0);
      return;
    }
    _drive(dt);
    _traffic(dt);
  }

  void _drive(double dt) {
    // ---- throttle is automatic; a held finger brakes
    brakeK += ((braking ? 1.0 : 0.0) - brakeK) * math.min(1, dt * (braking ? 7 : 5));
    shiftT = math.max(0, shiftT - dt);
    final offRoad = px.abs() > 5.05;
    if (brakeK > .05) {
      kmh = math.max(0, kmh - (62 + 28 * clampd(kmh / 200, 0, 1)) * brakeK * dt);
      final g = _gearFor(kmh);
      if (g < gear) gear = g; // blip down through the gears
    } else if (shiftT <= 0) {
      final frac = clampd((kmh - kGearTop[gear - 1]) / (kGearTop[gear] - kGearTop[gear - 1]), 0, 1);
      kmh += _gearPull[gear] * (1 - .3 * frac) * dt;
      if (kmh >= kGearTop[gear] && gear < 6) {
        gear++;
        shiftT = .22; // the power cuts for a moment while the gear changes
        shake = math.max(shake, .25);
        Sfx.play('tick', volume: .25);
      }
    }
    if (offRoad) kmh = math.max(25, kmh - 45 * dt);
    kmh = math.min(kmh, kGearTop[6]);
    final lo = kGearTop[gear - 1], hi = kGearTop[gear];
    final target = shiftT > 0 ? .35 : .4 + .6 * clampd((kmh - lo) / (hi - lo), 0, 1);
    rpm += (target - rpm) * math.min(1, dt * 10);

    // ---- steering: slower to turn when stopped, calmer at speed
    final grip = clampd(speed / 8, 0, 1);
    final maxLat = 4.6 - 1.6 * clampd(kmh / 220, 0, 1); // m/s sideways at full lock: a lane change takes about a second
    final tvx = steerIn * maxLat * grip;
    vx += (tvx - vx) * math.min(1, dt * 4.5);
    px = clampd(px + vx * dt, -5.25, 5.25);
    lean += (clampd(vx / 4.6, -1, 1) - lean) * math.min(1, dt * 5);
    distM += speed * dt;
    shake = math.max(shake * math.pow(.02, dt), offRoad ? .35 : 0);

    comboT -= dt;
    if (comboT <= 0) combo = 0;
  }

  void _traffic(double dt) {
    final v = speed;
    for (final o in objs) {
      o.z += (o.speed - v) * dt;
      o.sway(time);
    }
    // spawn ahead of the rider, thick enough that the road is never empty
    if (v > 3) {
      _spawnT -= dt;
      if (_spawnT <= 0) {
        _spawnT = clampd(26 / math.max(v, 14), .2, 1.1) * (.6 + _rng.nextDouble() * .8);
        final bike = _rng.nextDouble() < .34;
        if (bike) {
          // a motorbike: in a lane or squeezing along the line between two, faster than the cars
          final lane = _rng.nextInt(3);
          final bx = kLaneM[lane] + (_rng.nextBool() ? 0 : (_rng.nextBool() ? 1.7 : -1.7));
          if (bx.abs() < 4.6 && !objs.any((o) => o.kind != 2 && (o.z - 150).abs() < 26 && (o.lx - bx).abs() < 1.6)) {
            objs.add(MotoObj(lane, 150 + _rng.nextDouble() * 8, 3, _carColors[_rng.nextInt(_carColors.length)], 21 + _rng.nextDouble() * 9, baseX: bx, weave: .35 + _rng.nextDouble() * .3, phase: _rng.nextDouble() * 6.3));
          }
        } else {
          final lane = _rng.nextInt(3);
          final busy = {for (final o in objs) if (o.kind != 2 && o.kind != 3 && (o.z - 160).abs() < 40) o.lane};
          if (!busy.contains(lane) && busy.length < 2) {
            final truck = lane == 0 && _rng.nextDouble() < .28;
            final sp = _laneSpeeds[lane] * (truck ? .8 : 1) + (_rng.nextDouble() - .5) * .5;
            objs.add(MotoObj(lane, 160 + _rng.nextDouble() * 10, truck ? 1 : 0, _carColors[_rng.nextInt(_carColors.length)], sp));
          }
        }
      }
      _boltT -= dt;
      if (_boltT <= 0) {
        _boltT = 2.2 + _rng.nextDouble() * 2.6;
        final lane = _rng.nextInt(3);
        if (!objs.any((o) => o.lane == lane && (o.z - 155).abs() < 40)) objs.add(MotoObj(lane, 155, 2, kGameGold, 0));
      }
    }
    objs.removeWhere((o) {
      if (o.z < -90) return true;
      final dx = (o.lx - px).abs();
      if (o.kind == 2) {
        if (o.z.abs() < 1.6 && dx < 1.3) {
          bolts++;
          Sfx.play('coin');
          popups.add(MotoPopup('+25', time));
          return true;
        }
        return o.z < -4;
      }
      final hit = o.z.abs() < o.hl + .9 && dx < o.hw + .34;
      if (hit) {
        crashed = true;
        crashT = 0;
        o.hit = true;
        o.hitDir = o.lx == px ? 1 : (o.lx - px).sign;
        newBest = BestScores.submit('moto', score);
        Sfx.play('win_small');
        Sfx.buzz(heavy: true);
        return false;
      }
      // a close pass earns points, and the combo grows while they keep coming
      if (!o.passed && o.z < 0) {
        o.passed = true;
        final gap = dx - o.hw - .34;
        if (gap < 1.0 && kmh > 40) {
          combo = math.min(combo + 1, 5);
          comboT = 4;
          final pts = 40 * combo;
          nearPts += pts;
          popups.add(MotoPopup('+$pts', time));
          Sfx.play('tick', volume: .5);
        }
      }
      return false;
    });
  }

  // ---- touch: hold anywhere = brake; drag sideways = steer
  void _down0(PointerDownEvent e) {
    _down = true;
    _x0 = e.localPosition.dx;
    _drag = 0;
    braking = true;
  }

  void _move(PointerMoveEvent e) {
    if (!_down) return;
    final dx = e.localPosition.dx - _x0;
    if (dx.abs() > 14) {
      braking = false; // steering with a finger: the bike keeps going
    }
    _drag = clampd(dx / 80, -1, 1);
  }

  void _up(PointerEvent e) {
    _down = false;
    braking = false;
    _drag = 0;
  }

  String get _countText => countdown > 1.6 ? '3' : countdown > .8 ? '2' : countdown > 0 ? '1' : '';

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Listener(
      key: const ValueKey('moto_area'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down0,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: CustomPaint(painter: MotoScenePainter(this))),
        RepaintBoundary(child: CustomPaint(painter: CockpitPainter(this))),
        // top row (the back and sound buttons are drawn by the screen around us)
        Positioned(
          top: pad.top + 8,
          left: 0,
          right: 0,
          child: Center(child: HudChip(context.tr('Score $score', 'স্কোর $score'), key: const ValueKey('moto_score'))),
        ),
        Positioned(
          top: pad.top + 54,
          left: 12,
          child: GestureDetector(
            key: const ValueKey('moto_tilt'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() {
              tiltOn = !tiltOn;
              _recalibrate();
            }),
            child: HudChip(tiltOn ? context.tr('Tilt ON', 'টিল্ট চালু') : context.tr('Tilt OFF', 'টিল্ট বন্ধ'), color: tiltOn ? kGameGold : Colors.white54),
          ),
        ),
        Positioned(
          top: pad.top + 54,
          right: 12,
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            HudChip('⚡ $bolts', color: kGameGold),
            if (combo > 1) ...[const SizedBox(height: 6), HudChip('COMBO x$combo', color: const Color(0xFF7CFFB0), key: const ValueKey('moto_combo'))],
          ]),
        ),
        // "+40" pop-ups
        for (final p in popups)
          Positioned(
            top: pad.top + 120 - (time - p.t0) * 40,
            left: 0,
            right: 0,
            child: Center(child: Opacity(opacity: clampd(1.3 - (time - p.t0), 0, 1), child: Text(p.text, style: const TextStyle(color: Color(0xFFFFE27A), fontSize: 26, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black87, blurRadius: 6)])))),
          ),
        if (countdown > 0)
          Center(child: Text(_countText, style: const TextStyle(color: Colors.white, fontSize: 96, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black54, blurRadius: 14)]))),
        if (countdown <= 0 && countdown > -1.6 && !crashed)
          Positioned(
            bottom: MediaQuery.sizeOf(context).height * .36,
            left: 24,
            right: 24,
            child: IgnorePointer(
              child: Opacity(
                opacity: clampd(1.4 + countdown, 0, 1),
                child: Glass(radius: 16, blur: 0, tint: const Color(0xFF0A1226), strength: 1.4, padding: const EdgeInsets.all(10), child: Text(context.tr('Tilt to steer · hold the screen to brake · let go to speed up', 'হেলিয়ে চালান · ধরে রাখলে ব্রেক · ছাড়লে স্পিড বাড়বে'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700))),
              ),
            ),
          ),
        if (showResult)
          ResultCard(
            emoji: '🏁',
            title: context.tr('Crashed!', 'দুর্ঘটনা!'),
            lines: [context.tr('Distance ${distM.round()} m', 'দূরত্ব ${distM.round()} মিটার'), context.tr('Bolts $bolts', 'বোল্ট $bolts'), context.tr('Score $score', 'স্কোর $score')],
            newBest: newBest,
            onAgain: () => setState(_reset),
          ),
      ]),
    );
  }
}
