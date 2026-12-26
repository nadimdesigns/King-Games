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

  static const _skin = Color(0xFFE0A877);
  static const _skinDark = Color(0xFFB57B4E);

  /// The bowler, facing the batter: blue kit, a cap, white shoes. [arm] is 0 (down) to 1 (straight up: the release).
  void _bowler(Canvas canvas, double gx, double gy, double h, double arm) {
    final base = cam.project(gx, gy, 0);
    final u = cam.unit(gx, gy) * h; // pixels for the whole body
    Offset pt(double dx, double dy) => Offset(base.dx + dx * u, base.dy - dy * u);
    // limb widths are given as fractions of the body height
    void lm(Offset a, Offset b, double wa, double wb, Color c, {double outline = 0, double shade = .3}) => limb(canvas, a, b, wa * u, wb * u, c, outline: outline, shade: shade);
    softShadow(canvas, cam, gx, gy, h * .2, alpha: .45);
    const trousers = Color(0xFFF1F1EC), shirt = Color(0xFF2F7FD8), shoe = Color(0xFFF7F7F7);
    // legs: the front foot is planted, the back foot a little behind
    lm(pt(-.06, .5), pt(-.085, .27), .15, .12, trousers, outline: 1);
    lm(pt(-.085, .27), pt(-.095, .05), .115, .085, trousers, outline: 1);
    lm(pt(.06, .5), pt(.1, .26), .15, .12, trousers, outline: 1);
    lm(pt(.1, .26), pt(.12, .045), .115, .085, trousers, outline: 1);
    for (final x in const [-.098, .125]) {
      canvas.drawOval(Rect.fromCenter(center: pt(x, .022), width: u * .11, height: u * .05), Paint()..color = shoe);
      canvas.drawOval(Rect.fromCenter(center: pt(x, .008), width: u * .11, height: u * .02), Paint()..color = const Color(0xFF8A8A8A));
    }
    // bowling arm (our right) and the other arm, drawn behind the shirt where it hangs
    final shL = pt(-.115, .77), shR = pt(.115, .77);
    final ang = arm.clamp(0.0, 1.0) * math.pi * .96; // 0 = hanging, pi = straight up
    final hand = shR + Offset(math.sin(ang) * u * .34 + u * .02, math.cos(ang) * u * .34);
    final elbow = shR + Offset(math.sin(ang) * u * .17 + u * .02, math.cos(ang) * u * .17);
    lm(shL, pt(-.165, .55), .075, .06, _skin, outline: .8);
    canvas.drawCircle(pt(-.165, .53), u * .033, Paint()..color = _skinDark);
    // torso
    final torso = Path()
      ..moveTo(pt(-.125, .785).dx, pt(-.125, .785).dy)
      ..quadraticBezierTo(pt(0, .825).dx, pt(0, .825).dy, pt(.125, .785).dx, pt(.125, .785).dy)
      ..lineTo(pt(.1, .47).dx, pt(.1, .47).dy)
      ..lineTo(pt(-.1, .47).dx, pt(-.1, .47).dy)
      ..close();
    final tb = torso.getBounds();
    canvas.drawPath(torso, Paint()..shader = LinearGradient(colors: [lighten(shirt, .22), shirt, darken(shirt, .42)]).createShader(tb));
    canvas.drawPath(torso, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = darken(shirt, .6).withValues(alpha: .5));
    // collar, a stripe across the chest and a badge
    canvas.drawPath(Path()..moveTo(pt(-.05, .8).dx, pt(-.05, .8).dy)..lineTo(pt(0, .72).dx, pt(0, .72).dy)..lineTo(pt(.05, .8).dx, pt(.05, .8).dy), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.4, u * .018)
      ..color = Colors.white);
    canvas.drawRect(Rect.fromLTRB(pt(-.115, .66).dx, pt(0, .66).dy, pt(.115, .66).dx, pt(0, .635).dy), Paint()..color = const Color(0xCCFFFFFF));
    canvas.drawCircle(pt(.06, .7), u * .017, Paint()..color = kGameGold);
    // belt
    canvas.drawRect(Rect.fromLTRB(pt(-.1, .5).dx, pt(0, .5).dy, pt(.1, .5).dx, pt(0, .475).dy), Paint()..color = const Color(0xFF16305A));
    // sleeves and the bowling arm
    lm(shR, elbow, .095, .078, shirt, outline: .8);
    lm(elbow, hand, .068, .055, _skin, outline: .8);
    canvas.drawCircle(hand, u * .033, Paint()..color = _skin);
    lm(shL, pt(-.14, .67), .095, .08, shirt, outline: .8);
    // neck and head
    lm(pt(0, .79), pt(0, .85), .055, .05, _skinDark);
    final head = pt(0, .9);
    paintSphere(canvas, head, u * .075, _skin, specular: false);
    // hair under a cap
    final cap = Path()..addArc(Rect.fromCircle(center: head, radius: u * .072), math.pi * 1.02, math.pi * .96)..close();
    canvas.drawPath(cap, Paint()..color = const Color(0xFF1B4F8A));
    canvas.drawRect(Rect.fromLTRB(head.dx - u * .075, head.dy - u * .018, head.dx + u * .075, head.dy - u * .004), Paint()..color = const Color(0xFF123A66));
    canvas.drawOval(Rect.fromCenter(center: head + Offset(0, -u * .006), width: u * .15, height: u * .03), Paint()..color = const Color(0xFF123A66));
    // face
    final eye = Paint()..color = const Color(0xFF2A1A12);
    canvas.drawCircle(head + Offset(-u * .027, u * .012), math.max(.8, u * .008), eye);
    canvas.drawCircle(head + Offset(u * .027, u * .012), math.max(.8, u * .008), eye);
    canvas.drawLine(head + Offset(0, u * .02), head + Offset(0, u * .036), Paint()
      ..color = _skinDark
      ..strokeWidth = math.max(.8, u * .007));
    canvas.drawLine(head + Offset(-u * .018, u * .05), head + Offset(u * .018, u * .05), Paint()
      ..color = const Color(0xFF8A4A3A)
      ..strokeWidth = math.max(.8, u * .007));
  }

  /// The batter, seen from behind: helmet with a neck guard, white shirt with the team colours, pads and gloves.
  void _batter(Canvas canvas, double gx, double gy, double h) {
    final base = cam.project(gx, gy, 0);
    final u = cam.unit(gx, gy) * h;
    Offset pt(double dx, double dy) => Offset(base.dx + dx * u, base.dy - dy * u);
    // limb widths are given as fractions of the body height
    void lm(Offset a, Offset b, double wa, double wb, Color c, {double outline = 0, double shade = .3}) => limb(canvas, a, b, wa * u, wb * u, c, outline: outline, shade: shade);
    softShadow(canvas, cam, gx, gy, h * .2, alpha: .5);
    const shirt = Color(0xFFF4F4F0), navy = Color(0xFF16305A), pad = Color(0xFFFBFAF3), trousers = Color(0xFFEDEDE6);
    // shoes and pads (the back of the pads, with their straps)
    for (final s in const [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: pt(s * .085, .02), width: u * .13, height: u * .05), Paint()..color = Colors.white);
      canvas.drawOval(Rect.fromCenter(center: pt(s * .085, .006), width: u * .13, height: u * .022), Paint()..color = const Color(0xFF6A6A6A));
      lm(pt(s * .085, .045), pt(s * .095, .3), .125, .15, pad, outline: 1, shade: .2);
      final strap = Paint()
        ..color = const Color(0xFFB0A88E)
        ..strokeWidth = math.max(1, u * .012);
      for (final y in const [.1, .17, .24]) {
        canvas.drawLine(pt(s * .085 - .06, y), pt(s * .095 + .06, y), strap);
        canvas.drawRect(Rect.fromCenter(center: pt(s * .09, y), width: u * .022, height: u * .02), Paint()..color = const Color(0xFF8A8268));
      }
      // thigh in trousers
      lm(pt(s * .095, .3), pt(s * .065, .53), .165, .175, trousers, outline: 1);
    }
    // seat of the trousers
    final seat = Rect.fromLTRB(pt(-.15, .55).dx, pt(0, .55).dy, pt(.15, .55).dx, pt(0, .43).dy);
    canvas.drawRRect(RRect.fromRectAndRadius(seat, Radius.circular(u * .05)), Paint()..shader = LinearGradient(colors: [lighten(trousers, .2), trousers, darken(trousers, .22)]).createShader(seat));
    // torso, leaning forward a little: the shoulders sit lower and narrower than they would standing straight
    final torso = Path()
      ..moveTo(pt(-.1, .5).dx, pt(0, .5).dy)
      ..lineTo(pt(-.135, .73).dx, pt(0, .73).dy)
      ..quadraticBezierTo(pt(0, .78).dx, pt(0, .78).dy, pt(.135, .73).dx, pt(0, .73).dy)
      ..lineTo(pt(.1, .5).dx, pt(0, .5).dy)
      ..close();
    final tb = torso.getBounds();
    canvas.drawPath(torso, Paint()..shader = LinearGradient(colors: [darken(shirt, .08), lighten(shirt, .12), darken(shirt, .3)]).createShader(tb));
    canvas.drawPath(torso, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = darken(shirt, .6).withValues(alpha: .4));
    // yoke in team colours, a seam down the back, name and number
    final yoke = Path()
      ..moveTo(pt(-.135, .73).dx, pt(0, .73).dy)
      ..quadraticBezierTo(pt(0, .78).dx, pt(0, .78).dy, pt(.135, .73).dx, pt(0, .73).dy)
      ..lineTo(pt(.132, .7).dx, pt(0, .7).dy)
      ..quadraticBezierTo(pt(0, .745).dx, pt(0, .745).dy, pt(-.132, .7).dx, pt(0, .7).dy)
      ..close();
    canvas.drawPath(yoke, Paint()..color = navy);
    canvas.drawLine(pt(0, .5), pt(0, .715), Paint()
      ..color = const Color(0x22000000)
      ..strokeWidth = 1);
    final name = TextPainter(text: TextSpan(text: 'OLYMPIC', style: TextStyle(color: navy, fontSize: u * .033, fontWeight: FontWeight.w900, letterSpacing: u * .003)), textDirection: TextDirection.ltr)..layout();
    name.paint(canvas, pt(0, .69) - Offset(name.width / 2, 0));
    final num = TextPainter(text: TextSpan(text: '29', style: TextStyle(color: navy, fontSize: u * .13, fontWeight: FontWeight.w900, height: 1)), textDirection: TextDirection.ltr)..layout();
    num.paint(canvas, pt(0, .645) - Offset(num.width / 2, 0));
    // belt
    canvas.drawRect(Rect.fromLTRB(pt(-.1, .515).dx, pt(0, .515).dy, pt(.1, .515).dx, pt(0, .5).dy), Paint()..color = navy);
    // arms: short sleeves, bare forearms, gloves
    for (final s in const [-1.0, 1.0]) {
      lm(pt(s * .135, .72), pt(s * .17, .6), .095, .085, shirt, outline: .8, shade: .15);
      canvas.drawRect(Rect.fromCenter(center: pt(s * .165, .625), width: u * .09, height: u * .012), Paint()..color = navy);
      lm(pt(s * .17, .6), pt(s * .13, .5), .068, .07, _skin, outline: .8);
      canvas.drawOval(Rect.fromCenter(center: pt(s * .125, .49), width: u * .095, height: u * .085), Paint()..color = const Color(0xFFEFEFEF));
      canvas.drawOval(Rect.fromCenter(center: pt(s * .125, .49), width: u * .095, height: u * .085), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF9A9A9A));
    }
    // neck and helmet
    lm(pt(0, .75), pt(0, .81), .065, .06, _skinDark);
    final head = pt(0, .865);
    final hr = u * .075;
    canvas.drawOval(Rect.fromCenter(center: head + Offset(0, hr * .95), width: hr * 1.35, height: hr * .75), Paint()..color = const Color(0xFF0F2447)); // neck guard
    paintSphere(canvas, head, hr, const Color(0xFF1B4F8A), specular: false);
    canvas.drawLine(head + Offset(0, -hr), head + Offset(0, hr * .85), Paint()
      ..color = Colors.white70
      ..strokeWidth = math.max(1, hr * .13));
    for (var i = -2; i <= 2; i++) {
      if (i == 0) continue;
      canvas.drawLine(head + Offset(i * hr * .24, -hr * .55), head + Offset(i * hr * .3, hr * .25), Paint()
        ..color = const Color(0x55000000)
        ..strokeWidth = math.max(.8, hr * .06));
    }
    paintSpecular(canvas, head, hr);
    // the bat, held low in front of him; it swings to the side he tapped and comes back
    final hand = pt(.125, .5);
    final side = g.swing < 0 ? 0.0 : (g.swing - 1) * 1.0;
    final swing = g.swingTime > 0 ? -side * .95 * (g.swingTime / .22) : -.12;
    canvas.save();
    canvas.translate(hand.dx, hand.dy);
    canvas.rotate(swing);
    final blade = Rect.fromLTRB(-u * .055, u * .04, u * .055, u * .5);
    canvas.drawRRect(RRect.fromRectAndRadius(blade, Radius.circular(u * .025)), Paint()..shader = const LinearGradient(colors: [Color(0xFFF6D8A0), Color(0xFFDDAE66), Color(0xFF9A6E34)]).createShader(blade));
    canvas.drawLine(Offset(0, u * .08), Offset(0, u * .48), Paint()
      ..color = const Color(0x33000000)
      ..strokeWidth = math.max(1, u * .012));
    canvas.drawRect(Rect.fromLTRB(-u * .026, -u * .12, u * .026, u * .05), Paint()..color = const Color(0xFF1B1B1B)); // rubber grip
    canvas.restore();
    canvas.drawOval(Rect.fromCenter(center: hand, width: u * .085, height: u * .075), Paint()..color = const Color(0xFFEFEFEF));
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
    final tpB = TextPainter(text: TextSpan(text: 'MY OLYMPIC', style: TextStyle(color: kGameGold, fontSize: bh * .5, fontWeight: FontWeight.w900, letterSpacing: bw * .02)), textDirection: TextDirection.ltr)..layout();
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
    _bowler(canvas, _hallW / 2, _bowlY - 4, 7.2, g.phase == CricketPhase.bowling && g.t < .12 ? 1.0 : .45);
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
    _stumps(canvas, _batY + 8, 1.0);
    _batter(canvas, _hallW / 2 - .6, _batY + 1, 9.2);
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
