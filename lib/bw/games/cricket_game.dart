import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'play_kit.dart';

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
              child: SizedBox.expand(child: CustomPaint(painter: _CricketPainter(this))),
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

class _CricketPainter extends CustomPainter {
  _CricketPainter(this.g);
  final CricketGameState g;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // indoor hall floor + pitch (a trapezoid: narrow at the bowler, wide at the batter)
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2B3A55), Color(0xFF3D5A80)]).createShader(Rect.fromLTWH(0, 0, w, h)));
    final topW = w * .18, botW = w * .9;
    double xAt(double lane, double p) {
      final half = (topW + (botW - topW) * p) / 2;
      return w / 2 + (lane - 1) * half * .62;
    }

    double yAt(double p) => h * .1 + (h * .78) * p;
    final pitch = Path()
      ..moveTo(w / 2 - topW / 2, yAt(0))
      ..lineTo(w / 2 + topW / 2, yAt(0))
      ..lineTo(w / 2 + botW / 2, yAt(1))
      ..lineTo(w / 2 - botW / 2, yAt(1))
      ..close();
    canvas.drawPath(pitch, Paint()..color = const Color(0xFFD9B77E));
    for (final f in [1 / 3, 2 / 3]) {
      canvas.drawLine(Offset(w / 2 - topW / 2 + topW * f, yAt(0)), Offset(w / 2 - botW / 2 + botW * f, yAt(1)), Paint()..color = Colors.white24..strokeWidth = 1.5);
    }
    // stumps at both ends, bowler figure
    void stumps(double p, double scale) {
      final cx = w / 2, y = yAt(p);
      for (var i = -1; i <= 1; i++) {
        canvas.drawRect(Rect.fromCenter(center: Offset(cx + i * 8 * scale, y - 12 * scale), width: 3 * scale, height: 26 * scale), Paint()..color = const Color(0xFFF3E6C8));
      }
    }

    stumps(0.0, .6);
    final bowler = Offset(w / 2, yAt(0) - 8);
    canvas.drawCircle(bowler - const Offset(0, 14), 6, Paint()..color = const Color(0xFFF2C79B));
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: bowler + const Offset(0, 2), width: 14, height: 22), const Radius.circular(5)), Paint()..color = const Color(0xFF2F7FD8));
    // hit zone ring
    final zoneY = yAt(_sweet);
    for (var l = 0; l < 3; l++) {
      final c = Offset(xAt(l.toDouble(), _sweet), zoneY);
      final active = g.phase == CricketPhase.bowling && g.lane == l;
      canvas.drawOval(Rect.fromCenter(center: c, width: 74, height: 26), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = active ? 3 : 1.5
        ..color = active ? kGameGold : Colors.white30);
    }
    // the ball
    if (g.phase == CricketPhase.bowling || (g.phase == CricketPhase.result && g.t < 1.0)) {
      final p = g.t.clamp(0.0, 1.02);
      final bounce = (math.sin(((p - .55) / .45).clamp(0.0, 1.0) * math.pi)).abs() * 0; // flat bounce, kept simple
      final lift = math.max(0, math.sin(p * math.pi * 1.0)) * h * .04 + bounce;
      final c = Offset(xAt(g.lane.toDouble(), p), yAt(p) - lift);
      final r = 5 + 13 * p;
      canvas.drawOval(Rect.fromCenter(center: Offset(c.dx, yAt(p) + 2), width: r * 1.6, height: r * .6), Paint()..color = Colors.black26);
      canvas.drawCircle(c, r, Paint()..shader = const RadialGradient(center: Alignment(-.4, -.4), colors: [Color(0xFFFF8A7A), Color(0xFFD22B20), Color(0xFF7A100A)]).createShader(Rect.fromCircle(center: c, radius: r)));
      canvas.drawArc(Rect.fromCircle(center: c, radius: r * .75), .5, 2.2, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .08
        ..color = Colors.white70);
    }
    // the batter: stands at the bottom; the bat swings to the tapped side
    final bx = w / 2, by = yAt(1) - 6;
    final side = g.swing < 0 ? 0.0 : (g.swing - 1) * 1.0;
    stumps(1.0, 1.2);
    canvas.drawCircle(Offset(bx - 18, by - 62), 10, Paint()..color = const Color(0xFFF2C79B));
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(bx - 18, by - 32), width: 26, height: 44), const Radius.circular(8)), Paint()..color = const Color(0xFFEFEFEF));
    canvas.save();
    canvas.translate(bx - 6, by - 34);
    canvas.rotate(g.swingTime > 0 ? side * .9 * (g.swingTime / .22) : -.15);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -8, 10, 56), const Radius.circular(4)), Paint()..color = const Color(0xFFE2B470));
    canvas.drawRect(const Rect.fromLTWH(-3, -22, 6, 16), Paint()..color = const Color(0xFF5A3A1E));
    canvas.restore();
    // tap zone labels
    final labels = ['◀', '●', '▶'];
    for (var i = 0; i < 3; i++) {
      final tp = TextPainter(text: TextSpan(text: labels[i], style: const TextStyle(color: Colors.white38, fontSize: 18, fontWeight: FontWeight.w800)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(w * (i + .5) / 3 - tp.width / 2, h - 28));
    }
  }

  @override
  bool shouldRepaint(_CricketPainter old) => true;
}
