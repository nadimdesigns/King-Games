import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'super_ace_engine.dart';

/// Original artwork for the card slot, drawn in code: card faces, wild, scatter coin, title lettering and backdrops.

const kSaGold = Color(0xFFFFB04A);
const kSaMaroon = Color(0xFF0A3D30);

/// Colour theme "Emerald Night": every colour on the Ace Royale screen comes from this file or the few constants in super_ace_game.dart.

/// Name of this game inside the app (original title, not a licensed one).
const kSaName = 'Ace Royale';

const _suitGlyph = ['♣', '♦', '♥', '♠'];
const _suitColor = [Color(0xFF1F5FD0), Color(0xFFE8571E), Color(0xFFD7263D), Color(0xFF1A1A22)];

/// Cream title lettering with a dark outline.
class SaTitle extends StatelessWidget {
  const SaTitle(this.text, {super.key, this.size = 30, this.color = const Color(0xFFFFF3D6)});
  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    TextStyle st({Paint? fg, Color? c}) => TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w800, fontStyle: FontStyle.italic, fontSize: size, height: 1, letterSpacing: -size * .02, foreground: fg, color: c);
    return Stack(alignment: Alignment.center, children: [
      Text(text, style: st(fg: Paint()..style = PaintingStyle.stroke..strokeWidth = size * .2..strokeJoin = StrokeJoin.round..color = const Color(0xFF04140F))),
      Text(text, style: st(c: color)),
    ]);
  }
}

/// A playing card (or the wild / scatter piece) for symbol [sym].
class SaCardFace extends StatelessWidget {
  const SaCardFace({super.key, required this.sym, this.golden = false, this.glow = false});
  final int sym;
  final bool golden;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final h = box.maxHeight, w = box.maxWidth;
      if (sym == kScatter) return _ScatterCoin(size: math.min(w, h) * 1.02, glow: glow);
      final wild = sym == kWild;
      Widget content;
      List<Color> bg;
      Color border;
      if (wild) {
        bg = const [Color(0xFFE0457B), Color(0xFF8A1040)];
        border = const Color(0xFFFFD08A);
        content = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('🃏', style: TextStyle(fontSize: h * .46, height: 1.05)),
          Container(
            padding: EdgeInsets.symmetric(horizontal: w * .1, vertical: 1),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD08A), Color(0xFFFF8A3D)]), borderRadius: BorderRadius.circular(6)),
            child: Text('WILD', style: TextStyle(color: const Color(0xFF3A0A00), fontSize: h * .15, fontWeight: FontWeight.w900, height: 1.15)),
          ),
        ]);
      } else if (sym < 4) {
        bg = golden ? const [Color(0xFFFFF6BE), Color(0xFFFFB04A)] : const [Color(0xFFFFFFFF), Color(0xFFEAEFFC)];
        border = golden ? const Color(0xFFFFA030) : const Color(0xFFC3CCE8);
        content = Center(child: Text(_suitGlyph[sym], style: TextStyle(color: _suitColor[sym], fontSize: h * .62, height: 1)));
      } else {
        final r = sym - 4; // 0 J, 1 Q, 2 K, 3 A
        bg = golden ? const [Color(0xFFFFF6BE), Color(0xFFFFB04A)] : const [Color(0xFFFFFFFF), Color(0xFFEAEFFC)];
        border = golden ? const Color(0xFFFFA030) : const Color(0xFFC3CCE8);
        const letters = ['J', 'Q', 'K', 'A'];
        const colors = [Color(0xFF1F5FD0), Color(0xFFD7263D), Color(0xFFC9302C), Color(0xFF1A1A22)];
        const figure = ['♞', '♛', '♚', '♠'];
        content = Stack(children: [
          Positioned(
            left: w * .08,
            top: h * .04,
            child: Column(children: [
              Text(letters[r], style: TextStyle(color: colors[r], fontSize: h * .22, fontWeight: FontWeight.w900, height: 1)),
              Text(_suitGlyph[(r + 2) % 4], style: TextStyle(color: _suitColor[(r + 2) % 4], fontSize: h * .15, height: 1)),
            ]),
          ),
          Align(
            alignment: const Alignment(.35, .25),
            child: Text(figure[r], style: TextStyle(color: colors[r], fontSize: h * (r == 3 ? .5 : .56), height: 1)),
          ),
          if (r == 3) Positioned(left: 0, right: 0, bottom: h * .06, child: Text('ACE', textAlign: TextAlign.center, style: TextStyle(color: colors[r], fontSize: h * .1, fontWeight: FontWeight.w900, letterSpacing: 1))),
        ]);
      }
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: glow ? const [Color(0xFFFFFFFF), Color(0xFFFFF0B0)] : bg),
          borderRadius: BorderRadius.circular(h * .09),
          border: Border.all(color: glow ? const Color(0xFFFFD08A) : border, width: golden || glow || wild ? 2.4 : 1.2),
          boxShadow: [BoxShadow(color: glow ? const Color(0xFFFFD54A).withValues(alpha: .95) : (golden ? const Color(0xFFFFA030).withValues(alpha: .45) : Colors.black38), blurRadius: glow ? 16 : (golden ? 8 : 2), offset: glow ? Offset.zero : const Offset(0, 1.5))],
        ),
        child: content,
      );
    });
  }
}

class _ScatterCoin extends StatelessWidget {
  const _ScatterCoin({required this.size, required this.glow});
  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          Container(
            width: size * .86,
            height: size * .86,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(center: Alignment(-.3, -.4), colors: [Color(0xFFFFF4A8), Color(0xFFFFB04A), Color(0xFFD97A00)]),
              border: Border.all(color: const Color(0xFFFFF3B0), width: 2),
              boxShadow: [BoxShadow(color: const Color(0xFFFFA030).withValues(alpha: glow ? 1 : .6), blurRadius: glow ? 20 : 10)],
            ),
            alignment: Alignment.center,
            child: Container(
              width: size * .62,
              height: size * .62,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFB45A00), width: 2.4)),
              child: Text('S', style: TextStyle(color: const Color(0xFF8A3A00), fontSize: size * .44, fontWeight: FontWeight.w900, height: 1, shadows: const [Shadow(color: Colors.white54, offset: Offset(0, 1.5))])),
            ),
          ),
          Positioned(
            bottom: size * .02,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: size * .08, vertical: 0),
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFD7263D), Color(0xFF8A0A18)]), borderRadius: BorderRadius.circular(4), border: Border.all(color: const Color(0xFFFFD08A), width: 1)),
              child: Text('SCATTER', style: TextStyle(color: Colors.white, fontSize: size * .13, fontWeight: FontWeight.w900, height: 1.25)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Dark purple damask used behind the game and the title plaque.
class SaDamaskPainter extends CustomPainter {
  const SaDamaskPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0C1F19), Color(0xFF06150F)]).createShader(Offset.zero & size));
    final p = Paint()..color = const Color(0xFF164236).withValues(alpha: .7)..style = PaintingStyle.stroke..strokeWidth = 1.4;
    const step = 34.0;
    for (var y = 0.0; y < size.height + step; y += step) {
      for (var x = ((y / step).round().isEven ? 0.0 : step / 2); x < size.width + step; x += step) {
        final path = Path()
          ..moveTo(x, y - step * .42)
          ..lineTo(x + step * .3, y)
          ..lineTo(x, y + step * .42)
          ..lineTo(x - step * .3, y)
          ..close();
        canvas.drawPath(path, p);
        canvas.drawCircle(Offset(x, y), 2, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant SaDamaskPainter old) => false;
}

/// Teal card-table felt with a faint watermark.
class SaFelt extends StatelessWidget {
  const SaFelt({super.key, this.free = false, this.watermark = kSaName});
  final bool free;
  final String watermark;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      decoration: BoxDecoration(
        gradient: RadialGradient(center: const Alignment(0, -.2), radius: 1.1, colors: free ? const [Color(0xFF2A5FA0), Color(0xFF0B1F3F)] : const [Color(0xFF0E6B4E), Color(0xFF06291F)]),
      ),
      child: Center(child: Opacity(opacity: .08, child: Text(watermark, style: const TextStyle(color: Colors.white, fontSize: 52, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic)))),
    );
  }
}

/// A burst of little gold stars flying out of [origins]; [t] runs 0..1.
class SaSparkPainter extends CustomPainter {
  SaSparkPainter(this.t, this.origins) : super(repaint: t) {
    final r = math.Random(origins.length * 31 + 7);
    for (var i = 0; i < origins.length * 9; i++) {
      _a.add(r.nextDouble() * 2 * math.pi);
      _v.add(30 + r.nextDouble() * 80);
      _s.add(2.5 + r.nextDouble() * 4);
    }
  }
  final Animation<double> t;
  final List<Offset> origins;
  final List<double> _a = [], _v = [], _s = [];

  @override
  void paint(Canvas canvas, Size size) {
    if (t.value <= 0 || t.value >= 1) return;
    final fade = 1 - t.value;
    final paint = Paint();
    for (var i = 0; i < _a.length; i++) {
      final o = origins[i ~/ 9];
      final d = _v[i] * Curves.easeOut.transform(t.value);
      final c = o + Offset(math.cos(_a[i]) * d, math.sin(_a[i]) * d + 26 * t.value * t.value);
      final s = _s[i] * (1 - t.value * .5);
      paint.color = (i.isEven ? const Color(0xFFFFD08A) : Colors.white).withValues(alpha: fade);
      final path = Path()
        ..moveTo(c.dx, c.dy - s)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + s, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - s, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant SaSparkPainter old) => old.origins != origins;
}

/// Soft vertical light beams that sweep over each reel while a fresh board drops in.
class SaBeamPainter extends CustomPainter {
  SaBeamPainter(this.t, this.stagger) : super(repaint: t);
  final Animation<double> t;
  final double stagger; // fraction of the animation between reels

  @override
  void paint(Canvas canvas, Size size) {
    if (t.value <= 0 || t.value >= 1) return;
    final cw = size.width / kCols;
    for (var c = 0; c < kCols; c++) {
      final p = ((t.value - c * stagger) / .45).clamp(0.0, 1.0);
      if (p <= 0 || p >= 1) continue;
      final a = math.sin(p * math.pi);
      final rect = Rect.fromLTWH(c * cw + cw * .08, 0, cw * .84, size.height);
      canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0xFFFFE9A0).withValues(alpha: .55 * a), const Color(0xFF9BFF9B).withValues(alpha: .18 * a)]).createShader(rect));
    }
  }

  @override
  bool shouldRepaint(covariant SaBeamPainter old) => false;
}
