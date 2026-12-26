import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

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
      // soft out-of-focus colour blobs, like a phone wallpaper
      _blob(const Alignment(.95, -.75), .75, p.glow.withValues(alpha: p.dark ? .38 : .55)),
      _blob(const Alignment(-1.05, .05), .85, (p.dark ? const Color(0xFF38C8F5) : const Color(0xFFFFFFFF)).withValues(alpha: p.dark ? .26 : .45)),
      _blob(const Alignment(.55, 1.1), .9, (p.dark ? const Color(0xFF3B6BFF) : const Color(0xFF6C8CFF)).withValues(alpha: p.dark ? .42 : .4)),
      if (rays) CustomPaint(painter: _RaysPainter(p.dark ? const Color(0x14FFFFFF) : const Color(0x40FFFFFF))),
      child,
    ]);
  }
}

Widget _blob(Alignment c, double r, Color color) => DecoratedBox(
      decoration: BoxDecoration(gradient: RadialGradient(center: c, radius: r, colors: [color, color.withValues(alpha: 0)])),
    );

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
