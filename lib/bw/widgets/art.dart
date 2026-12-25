import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../state.dart';

/// Artwork drawn in code (no image files), so the app ships without any copyrighted game art.
/// To use real covers, set `Game.asset` (see data/games.dart) and add the files under assets/.

const _goldGrad = [Color(0xFFFFF4A8), Color(0xFFFFC21A), Color(0xFFE08A00)];

Path _crownPath(Rect r) {
  Offset p(double x, double y) => Offset(r.left + r.width * x, r.top + r.height * y);
  final pts = [p(.06, .90), p(.06, .30), p(.30, .52), p(.50, .12), p(.70, .52), p(.94, .30), p(.94, .90)];
  final path = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (final o in pts.skip(1)) {
    path.lineTo(o.dx, o.dy);
  }
  return path..close();
}

void paintCrown(Canvas c, Rect r) {
  final path = _crownPath(r);
  c.drawPath(path.shift(Offset(0, r.height * .04)), Paint()..color = const Color(0x55000000));
  c.drawPath(path, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _goldGrad).createShader(r));
  c.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = r.width * .025..strokeJoin = StrokeJoin.round..color = const Color(0xFF9A5200));
  // base band
  final band = Rect.fromLTWH(r.left + r.width * .06, r.top + r.height * .70, r.width * .88, r.height * .20);
  c.drawRRect(RRect.fromRectAndRadius(band, Radius.circular(r.height * .05)), Paint()..color = const Color(0xFFD98200));
  // tip balls + gems
  for (final x in [.06, .50, .94]) {
    final y = x == .50 ? .10 : .28;
    c.drawCircle(Offset(r.left + r.width * x, r.top + r.height * y), r.width * .055, Paint()..shader = const RadialGradient(colors: [Color(0xFFFFFFFF), Color(0xFFFFC21A)]).createShader(Rect.fromCircle(center: Offset(r.left + r.width * x, r.top + r.height * y), radius: r.width * .055)));
  }
  final gems = [const Color(0xFFEF2D56), const Color(0xFF2DA8FF), const Color(0xFFEF2D56)];
  for (var i = 0; i < 3; i++) {
    final center = Offset(r.left + r.width * (.25 + i * .25), band.center.dy);
    c.drawCircle(center, r.width * .045, Paint()..color = gems[i]);
    c.drawCircle(center.translate(-r.width * .012, -r.width * .012), r.width * .014, Paint()..color = const Color(0xAAFFFFFF));
  }
}

class CrownPainter extends CustomPainter {
  const CrownPainter();
  @override
  void paint(Canvas canvas, Size size) => paintCrown(canvas, Offset.zero & size);
  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// The BetWin999 phoenix emblem. Design space is 200 x 170.
class PhoenixPainter extends CustomPainter {
  const PhoenixPainter({this.glow = true});
  final bool glow;

  void _feather(Canvas c, Offset pivot, double deg, double len, double wid, List<Color> colors) {
    c.save();
    c.translate(pivot.dx, pivot.dy);
    c.rotate(deg * math.pi / 180);
    final p = Path()
      ..moveTo(0, 0)
      ..cubicTo(wid, -len * .20, wid * 1.1, -len * .75, 0, -len)
      ..cubicTo(-wid * .7, -len * .75, -wid * .6, -len * .20, 0, 0)
      ..close();
    c.drawPath(p, Paint()..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: colors).createShader(Rect.fromLTRB(-wid, -len, wid, 0)));
    c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = .9..color = const Color(0x66801000));
    c.restore();
  }

  void _wing(Canvas c, {required bool mirror}) {
    c.save();
    if (mirror) {
      c.translate(200, 0);
      c.scale(-1, 1);
    }
    const pivot = Offset(110, 98);
    const back = [Color(0xFFB3101C), Color(0xFFFF5A1F), Color(0xFFFFA11A)];
    const front = [Color(0xFFFF4A1F), Color(0xFFFFA11A), Color(0xFFFFE14D)];
    const backAngles = [16.0, 34.0, 52.0, 70.0, 88.0, 106.0];
    const backLen = [80.0, 84.0, 80.0, 72.0, 62.0, 52.0];
    for (var i = 0; i < backAngles.length; i++) {
      _feather(c, pivot, backAngles[i], backLen[i], 12, back);
    }
    const frontAngles = [26.0, 46.0, 66.0, 86.0];
    const frontLen = [58.0, 58.0, 52.0, 44.0];
    for (var i = 0; i < frontAngles.length; i++) {
      _feather(c, pivot, frontAngles[i], frontLen[i], 10, front);
    }
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 200, size.height / 170);
    if (glow) {
      final r = Rect.fromCircle(center: const Offset(100, 92), radius: 84);
      canvas.drawCircle(const Offset(100, 92), 84, Paint()..shader = const RadialGradient(colors: [Color(0x99FFB020), Color(0x00FFB020)]).createShader(r));
    }
    // tail feathers
    const tail = [Color(0xFFB3101C), Color(0xFFFF5A1F), Color(0xFFFFC21A)];
    _feather(canvas, const Offset(100, 120), 152, 44, 9, tail);
    _feather(canvas, const Offset(100, 120), 208, 44, 9, tail);
    _feather(canvas, const Offset(100, 120), 180, 54, 10, tail);
    _wing(canvas, mirror: false);
    _wing(canvas, mirror: true);
    // body
    final body = Rect.fromCenter(center: const Offset(100, 96), width: 44, height: 64);
    canvas.drawOval(body, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFC21A), Color(0xFFFF5A1F), Color(0xFFC21A1A)]).createShader(body));
    canvas.drawOval(body, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = const Color(0x66801000));
    // head
    final head = Rect.fromCenter(center: const Offset(100, 62), width: 32, height: 30);
    canvas.drawOval(head, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE14D), Color(0xFFFF8A1F)]).createShader(head));
    canvas.drawOval(head, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = const Color(0x66801000));
    final beak = Path()..moveTo(94, 66)..lineTo(106, 66)..lineTo(100, 79)..close();
    canvas.drawPath(beak, Paint()..color = const Color(0xFFFFF2A8));
    canvas.drawPath(beak, Paint()..style = PaintingStyle.stroke..strokeWidth = .8..color = const Color(0xFFB45309));
    for (final dx in [-6.0, 6.0]) {
      canvas.drawCircle(Offset(100 + dx, 59), 2.6, Paint()..color = const Color(0xFF2A0A0A));
      canvas.drawCircle(Offset(100 + dx + .8, 58.2), .8, Paint()..color = Colors.white);
    }
    // crown
    paintCrown(canvas, const Rect.fromLTWH(84, 30, 32, 24));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PhoenixPainter old) => old.glow != glow;
}

class RoulettePainter extends CustomPainter {
  const RoulettePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..shader = const SweepGradient(colors: [..._goldGrad, Color(0xFFFFF4A8)]).createShader(Rect.fromCircle(center: c, radius: r)));
    final inner = r * .86;
    const n = 16;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: inner), i * 2 * math.pi / n, 2 * math.pi / n, true, Paint()..color = i.isEven ? const Color(0xFFD7263D) : const Color(0xFF14141C));
    }
    canvas.drawCircle(c, inner * .58, Paint()..color = const Color(0xFF0E5A2E));
    canvas.drawCircle(c, inner * .58, Paint()..style = PaintingStyle.stroke..strokeWidth = r * .05..color = const Color(0xFFFFC21A));
    canvas.drawCircle(c, inner * .22, Paint()..shader = const RadialGradient(colors: [Color(0xFFFFF4A8), Color(0xFFE08A00)]).createShader(Rect.fromCircle(center: c, radius: inner * .22)));
    canvas.drawCircle(c.translate(inner * .72, -inner * .28), r * .06, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// A glossy gold coin with a symbol in the middle.
class Coin extends StatelessWidget {
  const Coin({super.key, this.size = 28, this.symbol = ''});
  final double size;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(center: Alignment(-.4, -.5), radius: 1.1, colors: [Color(0xFFFFF7B8), Color(0xFFFFC21A), Color(0xFFC77700)]),
        border: Border.all(color: const Color(0xFFFFE680), width: size * .07),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 3))],
      ),
      child: Container(
        width: size * .66,
        height: size * .66,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFB36B00), width: size * .035)),
        child: symbol.isEmpty ? null : Text(symbol, style: TextStyle(fontSize: size * .42, fontWeight: FontWeight.w800, height: 1, color: const Color(0xFF9A5200))),
      ),
    );
  }
}

/// One game tile: gradient card, the artwork, and the title on a dark fade at the bottom.
class GameArt extends StatelessWidget {
  const GameArt({super.key, required this.game, this.radius = 14, this.titleSize = 10.5, this.short = false, this.heart = false});
  final Game game;
  final double radius;
  final double titleSize;

  /// Use [Game.shortName] (home grid) instead of the full name.
  final bool short;

  /// Show the favourite heart (filled when the player hearted this game).
  final bool heart;

  @override
  Widget build(BuildContext context) {
    final label = short ? game.label : game.name;
    if (game.asset != null) {
      // Illustrated cover with the title already in the picture.
      return Semantics(
        label: game.name,
        image: true,
        child: Stack(fit: StackFit.expand, children: [
          Image.asset(game.asset!, fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
          if (heart)
            ValueListenableBuilder<Set<String>>(
              valueListenable: favorites,
              builder: (_, favs, _) => favs.contains(game.id)
                  ? const Positioned(top: 6, right: 6, child: Icon(Icons.favorite_rounded, size: 16, color: Color(0xFFFF5C7A)))
                  : const SizedBox.shrink(),
            ),
        ]),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(fit: StackFit.expand, children: [
        DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: game.colors)),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(0, -.25), radius: .85, colors: [Color(0x55FFFFFF), Color(0x00FFFFFF)])),
        ),
        _art(game),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: DecoratedBox(
            decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xCC000000)])),
            child: Padding(
              padding: EdgeInsets.fromLTRB(4, titleSize * 1.1, 4, titleSize * .45),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, maxLines: 1, style: TextStyle(color: Colors.white, fontSize: titleSize, fontWeight: FontWeight.w600, height: 1.2, shadows: const [Shadow(color: Colors.black54, blurRadius: 3)])),
              ),
            ),
          ),
        ),
        if (heart)
          ValueListenableBuilder<Set<String>>(
            valueListenable: favorites,
            builder: (_, favs, _) => favs.contains(game.id)
                ? const Positioned(top: 6, right: 6, child: Icon(Icons.favorite_rounded, size: 16, color: Color(0xFFFF5C7A)))
                : const SizedBox.shrink(),
          ),
        IgnorePointer(
          child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), border: Border.all(color: const Color(0x40FFFFFF)))),
        ),
      ]),
    );
  }

  Widget _art(Game g) {
    return LayoutBuilder(builder: (context, c) {
      final s = math.min(c.maxWidth, c.maxHeight);
      final box = s * .62;
      Widget child;
      switch (g.kind) {
        case GameArtKind.crown:
          child = SizedBox(width: box, height: box * .8, child: const CustomPaint(painter: CrownPainter()));
        case GameArtKind.roulette:
          child = SizedBox(width: box, height: box, child: const CustomPaint(painter: RoulettePainter()));
        case GameArtKind.slots:
          child = SlotReels(width: box * 1.15);
        case GameArtKind.cards:
          child = _Cards(size: box);
        case GameArtKind.emoji:
          child = Text(g.emoji ?? '🎰', style: TextStyle(fontSize: box * .85, height: 1.05, shadows: const [Shadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 3))]));
      }
      return Align(alignment: const Alignment(0, -.35), child: child);
    });
  }
}

/// Three "7" reels in a gold frame.
class SlotReels extends StatelessWidget {
  const SlotReels({super.key, required this.width});
  final double width;
  @override
  Widget build(BuildContext context) {
    final cell = width / 3.3;
    return Container(
      padding: EdgeInsets.all(cell * .12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _goldGrad),
        borderRadius: BorderRadius.circular(cell * .25),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 3))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 3; i++)
          Container(
            width: cell,
            height: cell * 1.25,
            margin: EdgeInsets.symmetric(horizontal: cell * .04),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(cell * .14)),
            child: Text('7', style: TextStyle(fontSize: cell * .95, height: 1, fontWeight: FontWeight.w900, color: const Color(0xFFE11D2E))),
          ),
      ]),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards({required this.size});
  final double size;
  @override
  Widget build(BuildContext context) {
    Widget card(double angle, String rank, String suit, Color color, double dx) {
      return Transform.translate(
        offset: Offset(dx, 0),
        child: Transform.rotate(
          angle: angle * math.pi / 180,
          child: Container(
            width: size * .5,
            height: size * .72,
            padding: EdgeInsets.all(size * .04),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(size * .06), boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 5)]),
            child: Align(
              alignment: Alignment.topLeft,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(rank, style: TextStyle(fontSize: size * .22, height: 1, fontWeight: FontWeight.w800, color: color)),
                Text(suit, style: TextStyle(fontSize: size * .2, height: 1, color: color)),
              ]),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: size * 1.2,
      height: size * .8,
      child: Stack(alignment: Alignment.center, children: [
        card(-16, 'A', '♠', const Color(0xFF14141C), -size * .26),
        card(0, 'K', '♥', const Color(0xFFE11D2E), 0),
        card(16, 'A', '♦', const Color(0xFFE11D2E), size * .26),
      ]),
    );
  }
}
