import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import 'art.dart';

/// Page background: the theme's vertical gradient, a soft spot of light at the top and (optionally) light rays.
class BwBackground extends StatelessWidget {
  const BwBackground({super.key, required this.child, this.rays = false});
  final Widget child;
  final bool rays;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Stack(fit: StackFit.expand, children: [
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p.bg))),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: const Alignment(0, -1.05), radius: 1.0, colors: [p.glow.withValues(alpha: p.dark ? .45 : .75), p.glow.withValues(alpha: 0)]),
        ),
      ),
      if (rays) CustomPaint(painter: _RaysPainter(p.dark ? const Color(0x14FFFFFF) : const Color(0x40FFFFFF))),
      child,
    ]);
  }
}

class _RaysPainter extends CustomPainter {
  const _RaysPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, -size.height * .05);
    final len = size.height * 1.4;
    const n = 9;
    final paint = Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color, color.withValues(alpha: 0)]).createShader(Offset.zero & size);
    for (var i = 0; i < n; i += 2) {
      final a = math.pi * (.12 + .76 * i / (n - 1));
      const w = .075;
      canvas.drawPath(
        Path()
          ..moveTo(origin.dx, origin.dy)
          ..lineTo(origin.dx + len * math.cos(a - w), origin.dy + len * math.sin(a - w))
          ..lineTo(origin.dx + len * math.cos(a + w), origin.dy + len * math.sin(a + w))
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RaysPainter old) => old.color != color;
}

/// Gold coins that drift up and down behind the Login screen.
class FloatingCoins extends StatefulWidget {
  const FloatingCoins({super.key});
  @override
  State<FloatingCoins> createState() => _FloatingCoinsState();
}

class _FloatingCoinsState extends State<FloatingCoins> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  // x, y (fractions of the screen), size, phase
  static const _coins = [
    (.08, .06, 46.0, 0.0),
    (.80, .04, 58.0, .35),
    (.62, .12, 26.0, .7),
    (-.04, .50, 36.0, .2),
    (.90, .46, 30.0, .55),
    (.06, .86, 40.0, .85),
    (.84, .88, 44.0, .1),
  ];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, box) {
        return AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Stack(children: [
            for (final (x, y, s, ph) in _coins)
              Positioned(
                left: box.maxWidth * x,
                top: box.maxHeight * y + math.sin((_c.value + ph) * 2 * math.pi) * 8,
                child: Transform.rotate(angle: math.sin((_c.value + ph) * 2 * math.pi) * .25 + ph, child: Coin(size: s)),
              ),
          ]),
        );
      }),
    );
  }
}
