import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'play_kit.dart';

const _view = 300.0;
const _targetR = 90.0; // ten rings of 9 units
const _arrows = 10;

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
              _flash > 0 && lastPoints >= 0 ? (lastPoints == 10 ? context.tr('BULLSEYE! 10', 'বুলসআই! ১০') : (lastPoints == 0 ? context.tr('Missed', 'মিস') : '+$lastPoints')) : '',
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
                  child: CustomPaint(painter: _ArcheryPainter(this), size: Size.infinite),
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

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _view;
    canvas.save();
    canvas.scale(s);
    final c = const Offset(_view / 2, _view / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, _view, _view), const Radius.circular(14)), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8EC9F0), Color(0xFFCDE8C4)]).createShader(const Rect.fromLTWH(0, 0, _view, _view)));
    canvas.drawRect(const Rect.fromLTWH(0, 250, _view, 50), Paint()..color = const Color(0xFF4C9A52));
    // straw boss + rings
    canvas.drawCircle(c, _targetR + 8, Paint()..color = const Color(0xFFC9A66B));
    const cols = [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0xFF222222), Color(0xFF222222), Color(0xFF2F7FD8), Color(0xFF2F7FD8), Color(0xFFD93025), Color(0xFFD93025), Color(0xFFFFD21A), Color(0xFFFFD21A)];
    for (var i = 0; i < 10; i++) {
      canvas.drawCircle(c, _targetR - i * (_targetR / 10), Paint()..color = cols[i]);
      canvas.drawCircle(c, _targetR - i * (_targetR / 10), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .5
        ..color = Colors.black38);
    }
    // arrows that have landed
    for (final h in g.hits) {
      final p = c + h;
      canvas.drawLine(p, p + const Offset(14, -22), Paint()
        ..strokeWidth = 1.6
        ..color = const Color(0xFF5A3A1E));
      canvas.drawLine(p + const Offset(14, -22), p + const Offset(18, -29), Paint()
        ..strokeWidth = 3
        ..color = const Color(0xFFD93025));
      canvas.drawCircle(p, 1.6, Paint()..color = Colors.black87);
    }
    // sight
    final sp = c + g.sight;
    final sc = g.holding ? const Color(0xFF00B84A) : Colors.black87;
    final sp1 = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = sc;
    canvas.drawCircle(sp, 11, sp1);
    canvas.drawLine(sp - const Offset(17, 0), sp + const Offset(17, 0), sp1);
    canvas.drawLine(sp - const Offset(0, 17), sp + const Offset(0, 17), sp1);
    // wind flag, top left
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
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArcheryPainter old) => true;
}
