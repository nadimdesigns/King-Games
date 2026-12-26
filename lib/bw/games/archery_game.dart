import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'play_kit.dart';

const _view = 300.0;
const _targetR = 90.0; // ten rings of 9 units
const _arrows = 10;
const _flightTime = .34; // seconds an arrow takes to reach the target (drawing only)

/// Archery: the aim wobbles. Press and hold to steady it (you only have so much breath), release to shoot. Watch the wind.
class ArcheryGameScreen extends StatelessWidget {
  const ArcheryGameScreen({super.key, this.seed});
  final int? seed;
  @override
  Widget build(BuildContext context) => GameFrame(
        id: 'archery',
        title: context.tr('Archery', 'তীরন্দাজি'),
        hint: context.tr('Hold to steady your aim, release to shoot. The wind pushes the arrow.', 'ধরে রাখলে লক্ষ্য স্থির হয়, ছাড়লে তীর ছোটে। বাতাস তীরকে ঠেলে দেয়।'),
        child: ArcheryGame(seed: seed),
      );
}

class ArcheryGame extends StatefulWidget {
  const ArcheryGame({super.key, this.seed});
  final int? seed;
  @override
  State<ArcheryGame> createState() => ArcheryGameState();
}

class ArcheryGameState extends State<ArcheryGame> with SingleTickerProviderStateMixin, GameLoop {
  late final math.Random _rng = math.Random(widget.seed);
  double t = 0;
  bool holding = false;
  double breath = 1;
  Offset wind = Offset.zero;
  final List<Offset> hits = [];
  final List<int> points = [];
  int lastPoints = -1;
  double _flash = 0;

  /// Seconds since the last arrow was loosed (the flight is only a picture: the score is decided at release).
  double since = 9;
  bool over = false, newBest = false;
  final double _ph1 = 0, _ph2 = 1.7;

  int get total => points.fold(0, (a, b) => a + b);

  @override
  void initState() {
    super.initState();
    _newWind();
    startLoop();
  }

  void _newWind() {
    wind = Offset((_rng.nextDouble() - .5) * 2 * 18, (_rng.nextDouble() - .5) * 2 * 8);
  }

  /// Where the sight is pointing now, relative to the target centre.
  Offset get sight {
    final amp = holding && breath > 0 ? 6.0 : (breath <= 0 && holding ? 46.0 : 30.0);
    return Offset(math.sin(t * 1.35 + _ph1) * amp + math.sin(t * 2.9) * amp * .25, math.cos(t * 1.8 + _ph2) * amp * .8 + math.sin(t * 3.3) * amp * .2);
  }

  @override
  void update(double dt) {
    t += dt;
    _flash = math.max(0, _flash - dt);
    since += dt;
    if (holding) {
      breath = math.max(0, breath - dt * .33);
    } else {
      breath = math.min(1, breath + dt * .55);
    }
  }

  void _release() {
    if (over || !holding) {
      holding = false;
      return;
    }
    holding = false;
    final hit = sight + wind + Offset((_rng.nextDouble() - .5) * 3, (_rng.nextDouble() - .5) * 3);
    final d = hit.distance;
    final pts = d >= _targetR ? 0 : 10 - (d / (_targetR / 10)).floor();
    hits.add(hit);
    points.add(pts);
    lastPoints = pts;
    _flash = 1.2;
    since = 0;
    Sfx.play(pts >= 9 ? 'win_small' : 'shoot', volume: .8);
    _newWind();
    if (hits.length >= _arrows) {
      over = true;
      newBest = BestScores.submit('archery', total);
      Sfx.play('win_big');
    }
  }

  void _reset() {
    hits.clear();
    points.clear();
    lastPoints = -1;
    breath = 1;
    over = newBest = false;
    _newWind();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Column(children: [
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          HudChip(context.tr('Arrow ${math.min(hits.length + 1, _arrows)}/$_arrows', 'তীর ${math.min(hits.length + 1, _arrows)}/$_arrows'), key: const ValueKey('archery_arrow')),
          const SizedBox(width: 10),
          HudChip(context.tr('Score $total', 'স্কোর $total'), key: const ValueKey('archery_score'), color: const Color(0xFFFFD27A)),
        ]),
        ),
        SizedBox(
          height: 26,
          child: Center(
            child: Text(
              _flash > 0 && lastPoints >= 0 && since >= _flightTime ? (lastPoints == 10 ? context.tr('BULLSEYE! 10', 'বুলসআই! ১০') : (lastPoints == 0 ? context.tr('Missed', 'মিস') : '+$lastPoints')) : '',
              key: const ValueKey('archery_last'),
              style: const TextStyle(color: kGameGold, fontWeight: FontWeight.w900, fontSize: 17),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: AspectRatio(
                aspectRatio: 1,
                child: Listener(
                  key: const ValueKey('archery_area'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (_) => holding = !over,
                  onPointerUp: (_) => _release(),
                  onPointerCancel: (_) => holding = false,
                  child: RepaintBoundary(child: CustomPaint(painter: _ArcheryPainter(this), size: Size.infinite)),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 10),
          child: Row(children: [
            const Icon(Icons.air_rounded, color: Colors.white70, size: 18),
            const SizedBox(width: 6),
            Text(context.tr('Breath', 'দম'), style: const TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(width: 8),
            Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: breath, minHeight: 9, backgroundColor: Colors.black38, color: breath > .25 ? const Color(0xFF4ADE80) : const Color(0xFFFF6A5A)))),
          ]),
        ),
      ]),
      if (over)
        ResultCard(
          emoji: total >= 80 ? '🏆' : '🏹',
          title: context.tr('Round over', 'রাউন্ড শেষ'),
          lines: [context.tr('Total $total / 100', 'মোট $total / ১০০'), context.tr('Best arrow ${points.reduce(math.max)}', 'সেরা তীর ${points.reduce(math.max)}')],
          newBest: newBest,
          onAgain: () => setState(_reset),
        ),
    ]);
  }
}

class _ArcheryPainter extends CustomPainter {
  _ArcheryPainter(this.g);
  final ArcheryGameState g;

  /// Maps the flat target plane (centre = 0,0) into the slightly turned, perspective view of the target.
  static Float64List _plane(Offset c) {
    final m = Matrix4.identity()
      ..setEntry(3, 2, -.0016)
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..rotateY(-.42)
      ..rotateX(.1);
    return m.storage;
  }

  static Offset _proj(Float64List m, double x, double y, double z) {
    final px = m[0] * x + m[4] * y + m[8] * z + m[12];
    final py = m[1] * x + m[5] * y + m[9] * z + m[13];
    final pw = m[3] * x + m[7] * y + m[11] * z + m[15];
    return Offset(px / pw, py / pw);
  }

  /// An arrow whose point is at [hit] on the target plane and [z] in front of it, lying along the line of flight.
  void _arrow(Canvas canvas, Float64List face, Offset hit, double z) {
    final tip = _proj(face, hit.dx, hit.dy, z), tail = _proj(face, hit.dx, hit.dy, z + 90);
    final len = (tail - tip).distance;
    if (len < .5) return;
    final dir = (tail - tip) / len;
    final k = math.max(.6, len / 22);
    canvas.drawLine(tip, tail, Paint()
      ..strokeWidth = 1.9 * k
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFE6C48A));
    canvas.drawLine(tip, tip + dir * 3.5 * k, Paint()
      ..strokeWidth = 2.2 * k
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF8A8A8A));
    canvas.drawLine(tail - dir * 11 * k, tail, Paint()
      ..strokeWidth = 4.2 * k
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFD93025));
    canvas.drawLine(tail - dir * 6 * k, tail - dir * 1 * k, Paint()
      ..strokeWidth = 3.2 * k
      ..strokeCap = StrokeCap.round
      ..color = Colors.white);
  }

  static final List<(double, double, double)> _treeList = () {
    final r = math.Random(2);
    return [for (var i = 0; i < 14; i++) (8 + r.nextDouble() * 284, 186 + r.nextDouble() * 8, 14 + r.nextDouble() * 8)];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _view;
    canvas.save();
    canvas.scale(s);
    const c = Offset(_view / 2 + 8, _view / 2 - 10);
    const rect = Rect.fromLTWH(0, 0, _view, _view);
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(14)));
    // sky, hills, field
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF6FB6EA), Color(0xFFCDE8F5)], stops: [0, .6]).createShader(rect));
    canvas.drawCircle(const Offset(240, 46), 18, Paint()..shader = const RadialGradient(colors: [Color(0xFFFFF8D0), Color(0x00FFF8D0)]).createShader(Rect.fromCircle(center: Offset(240, 46), radius: 40)));
    final hills = Path()
      ..moveTo(0, 190)
      ..quadraticBezierTo(60, 150, 120, 182)
      ..quadraticBezierTo(190, 140, 300, 186)
      ..lineTo(300, 220)
      ..lineTo(0, 220)
      ..close();
    canvas.drawPath(hills, Paint()..color = const Color(0xFF8FBF8A));
    for (final (x, y, h) in _treeList) {
      canvas.drawPath(Path()..moveTo(x - 5, y)..lineTo(x + 5, y)..lineTo(x, y - h)..close(), Paint()..color = const Color(0xFF3F7F4A));
    }
    const grassTop = 205.0;
    final field = Rect.fromLTWH(0, grassTop, _view, _view - grassTop);
    canvas.drawRect(field, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5BA55C), Color(0xFF2E7A3E)]).createShader(field));
    // mown lanes converging to the target
    for (var i = -4; i <= 4; i++) {
      final x0 = 150 + i * 14.0, x1 = 150 + i * 70.0;
      if (i.isOdd) canvas.drawPath(Path()..moveTo(x0, grassTop)..lineTo(x0 + 14, grassTop)..lineTo(x1 + 70, _view)..lineTo(x1, _view)..close(), Paint()..color = const Color(0x14FFFFFF));
    }
    // the stand: two legs and a back strut, behind the straw boss
    final wood = Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF6B4423);
    canvas.drawLine(c.translate(-6, 62), Offset(c.dx - 60, 262), wood);
    canvas.drawLine(c.translate(10, 62), Offset(c.dx + 48, 262), wood);
    canvas.drawLine(c.translate(16, 50), Offset(c.dx + 6, 232), Paint()
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF4A2E15));
    canvas.drawOval(Rect.fromCenter(center: Offset(c.dx - 4, 262), width: 150, height: 12), Paint()..color = const Color(0x44000000));

    // the boss has real thickness: stack layers behind the face
    final face = _plane(c);
    for (var z = -16.0; z < 0; z += 2) {
      canvas.save();
      canvas.transform((Matrix4.fromFloat64List(face)..translateByDouble(0, 0, z, 1)).storage);
      canvas.drawCircle(Offset.zero, _targetR + 8, Paint()..color = Color.lerp(const Color(0xFF6E5530), const Color(0xFF9B7C48), (z + 16) / 16)!);
      canvas.restore();
    }
    canvas.save();
    canvas.transform(face);
    canvas.drawCircle(Offset.zero, _targetR + 8, Paint()..shader = const RadialGradient(center: Alignment(-.3, -.3), colors: [Color(0xFFDDBE82), Color(0xFFBB9A5E)]).createShader(Rect.fromCircle(center: Offset.zero, radius: _targetR + 8)));
    const cols = [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0xFF222222), Color(0xFF222222), Color(0xFF2F7FD8), Color(0xFF2F7FD8), Color(0xFFD93025), Color(0xFFD93025), Color(0xFFFFD21A), Color(0xFFFFD21A)];
    for (var i = 0; i < 10; i++) {
      canvas.drawCircle(Offset.zero, _targetR - i * (_targetR / 10), Paint()..color = cols[i]);
      canvas.drawCircle(Offset.zero, _targetR - i * (_targetR / 10), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .5
        ..color = Colors.black38);
    }
    // sheen across the face
    canvas.drawCircle(Offset.zero, _targetR, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0x33FFFFFF), Color(0x00FFFFFF), Color(0x33000000)]).createShader(Rect.fromCircle(center: Offset.zero, radius: _targetR)));
    // sight (on the same plane, so it lines up with where the arrow will land)
    final sp = g.sight;
    final sc = g.holding ? const Color(0xFF00B84A) : Colors.black87;
    final sp1 = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = sc;
    canvas.drawCircle(sp, 11, sp1);
    canvas.drawLine(sp - const Offset(17, 0), sp + const Offset(17, 0), sp1);
    canvas.drawLine(sp - const Offset(0, 17), sp + const Offset(0, 17), sp1);
    for (var i = 0; i < g.hits.length; i++) {
      canvas.drawCircle(g.hits[i], 1.8, Paint()..color = Colors.black87);
    }
    canvas.restore();
    // arrows: those in the target stick out towards the archer, the newest one may still be in the air
    for (var i = 0; i < g.hits.length; i++) {
      final inAir = i == g.hits.length - 1 && g.since < _flightTime;
      final z = inAir ? 380 * (1 - g.since / _flightTime) : 0.0;
      _arrow(canvas, face, g.hits[i], z);
    }

    // wind indicator, top left
    final w = g.wind;
    canvas.save();
    canvas.translate(34, 30);
    canvas.drawCircle(Offset.zero, 20, Paint()..color = Colors.black26);
    final tip = Offset(w.dx, w.dy) * .8;
    canvas.drawLine(Offset.zero - tip, tip, Paint()
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = Colors.white);
    final a = math.atan2(tip.dy, tip.dx);
    canvas.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(tip.dx - 7 * math.cos(a - .5), tip.dy - 7 * math.sin(a - .5))
          ..lineTo(tip.dx - 7 * math.cos(a + .5), tip.dy - 7 * math.sin(a + .5))
          ..close(),
        Paint()..color = Colors.white);
    canvas.restore();
    final tp = TextPainter(text: TextSpan(text: '${(w.distance / 4).toStringAsFixed(1)} m/s', style: const TextStyle(color: Colors.black54, fontSize: 11, fontWeight: FontWeight.w700)), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, const Offset(12, 56));
    // the bow's limb in the foreground, so you shoot from behind it
    final limb = Path()
      ..moveTo(-6, 300)
      ..cubicTo(10, 250, 26, 200, 18, 150)
      ..lineTo(30, 150)
      ..cubicTo(38, 205, 24, 258, 12, 300)
      ..close();
    canvas.drawPath(limb, Paint()..shader = const LinearGradient(colors: [Color(0xFF3A2312), Color(0xFF8A5A2B), Color(0xFF3A2312)]).createShader(limb.getBounds()));
    canvas.drawLine(const Offset(24, 150), Offset(g.holding ? 84 : 40, 224), Paint()
      ..strokeWidth = 1.4
      ..color = const Color(0xCCFFFFFF));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArcheryPainter old) => true;
}
