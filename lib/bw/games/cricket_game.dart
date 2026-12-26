import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'play_kit.dart';
import 'render3d.dart';

const _balls = 12, _wickets = 3, _target = 30;
const _sweet = .86; // ball progress (0..1) at which a tap is perfectly timed

/// Mini indoor cricket: chase 30 in 2 overs with 3 wickets. Each ball comes down one of three lines; tap that side of the
/// pitch just as the ball reaches the bat.
class CricketGameScreen extends StatelessWidget {
  const CricketGameScreen({super.key, this.seed});
  final int? seed;
  @override
  Widget build(BuildContext context) => GameFrame(
        id: 'cricket',
        title: context.tr('Indoor Cricket', 'ইনডোর ক্রিকেট'),
        hint: context.tr('Tap the side the ball is on, exactly when it reaches the bat. Chase $_target in 12 balls.', 'বল যেদিকে আসছে সেদিকে, ব্যাটে পৌঁছানোর ঠিক সময়ে ট্যাপ করুন। ১২ বলে $_target রান।'),
        child: CricketGame(seed: seed),
      );
}

enum CricketPhase { waiting, bowling, result, over }

class CricketGame extends StatefulWidget {
  const CricketGame({super.key, this.seed});
  final int? seed;
  @override
  State<CricketGame> createState() => CricketGameState();
}

class CricketGameState extends State<CricketGame> with SingleTickerProviderStateMixin, GameLoop {
  late final math.Random _rng = math.Random(widget.seed);
  CricketPhase phase = CricketPhase.waiting;
  double timer = .8;
  double t = 0, duration = 1.3;
  int lane = 1; // 0 left, 1 centre, 2 right
  int bowled = 0, runs = 0, wickets = 0;
  String result = '';
  Color resultColor = Colors.white;
  int swing = -1;
  double swingTime = 0;
  bool newBest = false;
  final List<String> thisOver = [];

  bool get won => runs >= _target;

  @override
  void initState() {
    super.initState();
    startLoop();
  }

  void _reset() {
    phase = CricketPhase.waiting;
    timer = .8;
    bowled = runs = wickets = 0;
    result = '';
    swing = -1;
    thisOver.clear();
    newBest = false;
  }

  @override
  void update(double dt) {
    swingTime = math.max(0, swingTime - dt);
    switch (phase) {
      case CricketPhase.waiting:
        timer -= dt;
        if (timer <= 0) {
          lane = _rng.nextInt(3);
          duration = 1.55 - math.min(.6, bowled * .045) - _rng.nextDouble() * .3; // quicker and quicker
          t = 0;
          swing = -1;
          phase = CricketPhase.bowling;
          Sfx.play('tick', volume: .5);
        }
      case CricketPhase.bowling:
        t += dt / duration;
        if (t >= 1.02) _outcome(null);
      case CricketPhase.result:
        timer -= dt;
        if (timer <= 0) {
          if (bowled >= _balls || wickets >= _wickets || won) {
            phase = CricketPhase.over;
            newBest = BestScores.submit('cricket', runs);
            Sfx.play(won ? 'win_big' : 'win_small');
          } else {
            phase = CricketPhase.waiting;
            timer = .7;
          }
        }
      case CricketPhase.over:
        break;
    }
  }

  void tapZone(int zone) {
    if (phase != CricketPhase.bowling) return;
    swing = zone;
    swingTime = .22;
    _outcome(zone);
  }

  void _outcome(int? zone) {
    var r = 0;
    var out = false;
    var text = '';
    Color col = Colors.white;
    final err = t - _sweet;
    if (zone == null) {
      text = context.tr('Dot ball', 'ডট বল');
      if (_rng.nextDouble() < .25) {
        out = true;
        text = context.tr('BOWLED!', 'বোল্ড!');
      }
    } else if (zone != lane) {
      text = context.tr('Missed it', 'মিস');
      if (_rng.nextDouble() < .35) {
        out = true;
        text = context.tr('BOWLED!', 'বোল্ড!');
      }
    } else if (err.abs() <= .035) {
      r = 6;
      text = context.tr('SIX! Perfect!', 'ছয়! দারুণ!');
      col = kGameGold;
    } else if (err.abs() <= .07) {
      r = 4;
      text = context.tr('FOUR!', 'চার!');
      col = const Color(0xFF7CE08A);
    } else if (err.abs() <= .11) {
      r = 2;
      text = context.tr('Two runs', 'দুই রান');
    } else if (err.abs() <= .17) {
      r = 1;
      text = err < 0 ? context.tr('Early: 1 run', 'আগে হয়েছে: ১ রান') : context.tr('Late: 1 run', 'দেরি হয়েছে: ১ রান');
    } else if (_rng.nextDouble() < .5) {
      out = true;
      text = err < 0 ? context.tr('Caught! Too early', 'ক্যাচ! খুব আগে') : context.tr('Edged and caught!', 'এজ লেগে ক্যাচ!');
    } else {
      r = 1;
      text = context.tr('Mistimed: 1 run', 'ভুল টাইমিং: ১ রান');
    }
    if (out) col = const Color(0xFFFF6A5A);
    bowled++;
    runs += r;
    if (out) wickets++;
    thisOver.add(out ? 'W' : (r == 0 ? '•' : '$r'));
    if (thisOver.length > 6) thisOver.removeAt(0);
    result = text;
    resultColor = col;
    phase = CricketPhase.result;
    timer = 1.0;
    Sfx.play(r >= 4 ? 'win_small' : (out ? 'chip' : 'tick'), volume: .8);
    if (r >= 4) Sfx.buzz();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Column(children: [
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          HudChip(context.tr('$runs / $wickets', '$runs / $wickets'), key: const ValueKey('cricket_score')),
          const SizedBox(width: 8),
          HudChip(context.tr('Balls ${_balls - bowled}', 'বল ${_balls - bowled}'), key: const ValueKey('cricket_balls')),
          const SizedBox(width: 8),
          HudChip(context.tr('Target $_target', 'লক্ষ্য $_target'), color: const Color(0xFFFFD27A)),
        ]),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 26,
          child: Text(result, key: const ValueKey('cricket_result'), style: TextStyle(color: resultColor, fontSize: 19, fontWeight: FontWeight.w900)),
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            return GestureDetector(
              key: const ValueKey('cricket_area'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => tapZone((d.localPosition.dx / box.maxWidth * 3).floor().clamp(0, 2)),
              child: SizedBox.expand(child: RepaintBoundary(child: CustomPaint(painter: _CricketPainter(this, cricketCamFor(box.biggest))))),
            );
          }),
        ),
        SizedBox(
          height: 30,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final b in thisOver)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: b == 'W' ? const Color(0xFFD93025) : (b == '4' || b == '6' ? const Color(0xFF1E9E4A) : Colors.black38)),
                child: Text(b, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
              ),
          ]),
        ),
        const SizedBox(height: 6),
      ]),
      if (phase == CricketPhase.over)
        ResultCard(
          emoji: won ? '🏆' : '🏏',
          title: won ? context.tr('You won the chase!', 'চেজ জিতেছেন!') : context.tr('Not enough runs', 'রান কম হয়েছে'),
          lines: [context.tr('$runs runs, $wickets wickets, $bowled balls', '$runs রান, $wickets উইকেট, $bowled বল'), if (!won) context.tr('${_target - runs} short of $_target', '$_target থেকে ${_target - runs} কম')],
          newBest: newBest,
          onAgain: () => setState(_reset),
        ),
    ]);
  }
}

// The hall in game units: x 0..30 across, gy 0 (bowler's end) .. 100 (behind the batter's stumps).
const _hallW = 22.0, _hallL = 100.0;
const _bowlY = 8.0, _batY = 85.0;

/// The camera used for the cricket hall: low, behind the batter's stumps, looking down the pitch.
Cam3 cricketCamFor(Size size) => Cam3.fit(
      w: _hallW,
      h: _hallL,
      size: size,
      fit: const [(-2, 0, 13), (_hallW + 2, 0, 13), (-2, 106, 0), (_hallW + 2, 106, 0)],
      pitch: .36,
      distance: 1.35,
      pad: const EdgeInsets.fromLTRB(0, 0, 0, 44),
    );

class _CricketPainter extends CustomPainter {
  _CricketPainter(this.g, this.cam);
  final CricketGameState g;
  final Cam3 cam;

  double _gy(double p) => _bowlY + p * (_batY - _bowlY) / _sweet;
  double _laneX(num l) => _hallW / 2 + (l - 1) * 2.7;

  /// Ball height above the floor along the delivery: it drops, bounces, then rises to bat height.
  double _z(double p) {
    const r = .62, bounce = .56;
    if (p < bounce) {
      final k = 1 - p / bounce;
      return r + 3.2 * k * k;
    }
    return r + 1.2 * math.sin(((p - bounce) / (_sweet - bounce)).clamp(0.0, 1.0) * math.pi / 2);
  }

  void _stumps(Canvas canvas, double gy, double scale) {
    final cx = _hallW / 2;
    for (var i = -1; i <= 1; i++) {
      final b = cam.project(cx + i * .62 * scale, gy, 0), t = cam.project(cx + i * .62 * scale, gy, 2.3 * scale);
      final w = cam.unit(cx, gy) * .3 * scale;
      final rect = Rect.fromLTRB(b.dx - w / 2, t.dy, b.dx + w / 2, b.dy);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(w * .4)), Paint()..shader = const LinearGradient(colors: [Color(0xFFFFF3D0), Color(0xFFD9BE86), Color(0xFF8A7448)]).createShader(rect));
    }
    final l = cam.project(cx - .9 * scale, gy, 2.3 * scale), r = cam.project(cx + .9 * scale, gy, 2.3 * scale);
    canvas.drawLine(l, r, Paint()
      ..strokeWidth = math.max(1.5, cam.unit(cx, gy) * .18 * scale)
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFE6A0));
  }

  void _person(Canvas canvas, double gx, double gy, double h, {required Color shirt, required Color legs, bool helmet = false, double armUp = 0}) {
    final base = cam.project(gx, gy, 0);
    final u = cam.unit(gx, gy) * h; // pixels for the whole body height
    final sw = u * .26;
    softShadow(canvas, cam, gx, gy, h * .22, alpha: .4);
    // legs
    final legPaint = Paint()
      ..strokeWidth = u * .11
      ..strokeCap = StrokeCap.round
      ..color = legs;
    canvas.drawLine(base + Offset(-sw * .35, 0), base + Offset(-sw * .35, -u * .46), legPaint);
    canvas.drawLine(base + Offset(sw * .35, 0), base + Offset(sw * .35, -u * .46), legPaint);
    // torso
    final torso = Rect.fromLTRB(base.dx - sw / 2, base.dy - u * .8, base.dx + sw / 2, base.dy - u * .42);
    canvas.drawRRect(RRect.fromRectAndRadius(torso, Radius.circular(sw * .35)), Paint()..shader = LinearGradient(colors: [lighten(shirt, .25), shirt, darken(shirt, .4)]).createShader(torso));
    // arms
    final armPaint = Paint()
      ..strokeWidth = u * .08
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFE9B98C);
    canvas.drawLine(Offset(torso.right, torso.top + u * .05), Offset(torso.right + sw * .25, torso.top - armUp * u * .32 + u * .22), armPaint);
    canvas.drawLine(Offset(torso.left, torso.top + u * .05), Offset(torso.left - sw * .15, torso.top + u * .26), armPaint);
    // head
    final head = Offset(base.dx, torso.top - u * .1);
    paintSphere(canvas, head, u * .095, const Color(0xFFF2C79B), specular: false);
    if (helmet) {
      canvas.drawArc(Rect.fromCircle(center: head, radius: u * .105), math.pi, math.pi, true, Paint()..color = const Color(0xFF1B4F8A));
    } else {
      canvas.drawArc(Rect.fromCircle(center: head, radius: u * .1), math.pi, math.pi, true, Paint()..color = const Color(0xFF2A1A12));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final w = size.width, h = size.height;
    // back wall of the hall
    final wall = Path()
      ..moveTo(cam.project(-40, 0, 0).dx, cam.project(-40, 0, 0).dy)
      ..lineTo(cam.project(_hallW + 40, 0, 0).dx, cam.project(_hallW + 40, 0, 0).dy)
      ..lineTo(cam.project(_hallW + 40, 0, 16).dx, cam.project(_hallW + 40, 0, 16).dy)
      ..lineTo(cam.project(-40, 0, 16).dx, cam.project(-40, 0, 16).dy)
      ..close();
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF111B33), Color(0xFF1C2B4A)]).createShader(Rect.fromLTWH(0, 0, w, h)));
    canvas.drawPath(wall, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B2A4C), Color(0xFF34507D)]).createShader(wall.getBounds()));
    // scoreboard banner on the wall
    final banner = [cam.project(4, 0, 9.2), cam.project(_hallW - 4, 0, 9.2), cam.project(_hallW - 4, 0, 13), cam.project(4, 0, 13)];
    canvas.drawPath(Path()..addPolygon(banner, true), Paint()..color = const Color(0xFF0A1226));
    canvas.drawPath(Path()..addPolygon(banner, true), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = kGameGold);
    final bw = (banner[1].dx - banner[0].dx), bh = (banner[0].dy - banner[3].dy);
    final tpB = TextPainter(text: TextSpan(text: 'KING GAMES', style: TextStyle(color: kGameGold, fontSize: bh * .5, fontWeight: FontWeight.w900, letterSpacing: bw * .02)), textDirection: TextDirection.ltr)..layout();
    tpB.paint(canvas, Offset(banner[0].dx + (bw - tpB.width) / 2, banner[3].dy + (bh - tpB.height) / 2));
    // hall lights
    for (var i = 0; i < 5; i++) {
      final c = cam.project(i * 5.5 - 0.5, 0, 15);
      final glow = Rect.fromCircle(center: c, radius: cam.unit(15, 0) * 2.4);
      canvas.drawCircle(c, glow.width / 2, Paint()..shader = const RadialGradient(colors: [Color(0x66FFF3C8), Color(0x00FFF3C8)]).createShader(glow));
    }
    // floor
    final floor = cam.quad(-40, 0, _hallW + 40, _hallL + 8);
    canvas.drawPath(floor, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3B5B88), Color(0xFF2B4468)]).createShader(floor.getBounds()));
    for (var i = 0; i <= 10; i++) {
      final y = i * 10.0;
      canvas.drawLine(cam.project(-40, y), cam.project(_hallW + 40, y), Paint()..color = const Color(0x14FFFFFF)..strokeWidth = 1);
    }
    // side nets
    for (final x in const [0.0, _hallW]) {
      final net = Path()
        ..moveTo(cam.project(x, 0, 0).dx, cam.project(x, 0, 0).dy)
        ..lineTo(cam.project(x, _hallL, 0).dx, cam.project(x, _hallL, 0).dy)
        ..lineTo(cam.project(x, _hallL, 8).dx, cam.project(x, _hallL, 8).dy)
        ..lineTo(cam.project(x, 0, 8).dx, cam.project(x, 0, 8).dy)
        ..close();
      canvas.drawPath(net, Paint()..color = const Color(0x1AAEC8FF));
      for (var i = 0; i <= 20; i++) {
        canvas.drawLine(cam.project(x, i * 5.0, 0), cam.project(x, i * 5.0, 8), Paint()..color = const Color(0x22FFFFFF)..strokeWidth = .7);
      }
      for (var z = 2.0; z <= 8; z += 2) {
        canvas.drawLine(cam.project(x, 0, z), cam.project(x, _hallL, z), Paint()..color = const Color(0x22FFFFFF)..strokeWidth = .7);
      }
    }
    // the pitch: a mat laid on the floor
    boardShadow(canvas, cam, _hallW / 2 - 5.2, 2, _hallW / 2 + 5.2, 98, spread: 1.2);
    cam.box(canvas, _hallW / 2 - 5, 3, _hallW / 2 + 5, 97, 0, .22, top: const Color(0xFFCFA86A), side: const Color(0xFF8A6A3A), sideDark: const Color(0xFF6E5230));
    final line = Paint()
      ..color = Colors.white70
      ..strokeWidth = 1.4;
    for (final y in const [_bowlY + 4, _batY + 1]) {
      canvas.drawLine(cam.project(_hallW / 2 - 5, y, .23), cam.project(_hallW / 2 + 5, y, .23), line);
    }
    for (final f in [1 / 3, 2 / 3]) {
      final x = _hallW / 2 - 5 + 10 * f;
      canvas.drawLine(cam.project(x, 3, .23), cam.project(x, 97, .23), Paint()..color = Colors.white24..strokeWidth = 1);
    }
    // hit zone rings, where the ball is when the bat meets it
    for (var l = 0; l < 3; l++) {
      final active = g.phase == CricketPhase.bowling && g.lane == l;
      final e = cam.ellipse(_laneX(l), _gy(_sweet), 1.9, .23);
      if (active) canvas.drawOval(e.inflate(2), Paint()..color = const Color(0x33FFC21A));
      canvas.drawOval(e, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = active ? 3 : 1.5
        ..color = active ? kGameGold : Colors.white38);
    }
    _stumps(canvas, _bowlY - 2, .8);
    // bowler
    _person(canvas, _hallW / 2, _bowlY - 4, 6.5, shirt: const Color(0xFF2F7FD8), legs: const Color(0xFF16305A), armUp: g.phase == CricketPhase.bowling && g.t < .12 ? 1.2 : .5);
    // the ball
    if (g.phase == CricketPhase.bowling || (g.phase == CricketPhase.result && g.t < 1.0)) {
      final p = g.t.clamp(0.0, 1.02);
      final x = _laneX(g.lane), gy = _gy(p), z = _z(p);
      final shadowA = (.5 - z * .07).clamp(.15, .5);
      softShadow(canvas, cam, x, gy, .6, alpha: shadowA, shift: Offset.zero);
      final c = cam.project(x, gy, z);
      final r = cam.unit(x, gy, z) * .62;
      paintSphere(canvas, c, r, const Color(0xFFD22B20));
      canvas.drawArc(Rect.fromCircle(center: c, radius: r * .78), .6, 2.0, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(.8, r * .09)
        ..color = Colors.white70);
    }
    // batter, seen from behind, in front of his stumps
    final side = g.swing < 0 ? 0.0 : (g.swing - 1) * 1.0;
    _stumps(canvas, _batY + 8, 1.0);
    _person(canvas, _hallW / 2 - .6, _batY + 1, 8.4, shirt: const Color(0xFFEFEFEF), legs: const Color(0xFFD8D8D8), helmet: true);
    final hand = cam.project(_hallW / 2 + 1.0, _batY + 1, 3.0);
    final u = cam.unit(_hallW / 2, _batY + 1) * 8.4;
    canvas.save();
    canvas.translate(hand.dx, hand.dy);
    canvas.rotate(g.swingTime > 0 ? side * .9 * (g.swingTime / .22) : -.18);
    final bat = Rect.fromLTWH(-u * .045, -u * .1, u * .09, u * .55);
    canvas.drawRRect(RRect.fromRectAndRadius(bat, Radius.circular(u * .03)), Paint()..shader = const LinearGradient(colors: [Color(0xFFF2CE92), Color(0xFFD9A860), Color(0xFF9A6E34)]).createShader(bat));
    canvas.drawRect(Rect.fromLTWH(-u * .026, -u * .26, u * .052, u * .17), Paint()..color = const Color(0xFF3A2414));
    canvas.restore();
    // tap zone arrows
    final labels = ['◀', '●', '▶'];
    for (var i = 0; i < 3; i++) {
      final tp = TextPainter(text: TextSpan(text: labels[i], style: const TextStyle(color: Colors.white38, fontSize: 18, fontWeight: FontWeight.w800)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(w * (i + .5) / 3 - tp.width / 2, h - 28));
    }
  }

  @override
  bool shouldRepaint(_CricketPainter old) => true;
}
