import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../games/illustrate.dart';
import '../games/render3d.dart' show darken, lighten;

/// Shared pieces of the "premium" card look: a gold rim, a glass gloss and a passing shine. All drawn in code.

const _goldRim = [Color(0xFFFFF0B0), Color(0xFFE9B23A), Color(0xFF8A5A0A), Color(0xFFFFD866), Color(0xFFB57A14)];

/// A gradient gold rim around a rounded rectangle, with a thin light line just inside it.
class GoldRim extends CustomPainter {
  const GoldRim({required this.radius, this.width = 1.6, this.opacity = 1, this.inner = true});
  final double radius, width, opacity;
  final bool inner;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius((Offset.zero & size).deflate(width / 2), Radius.circular(radius));
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [for (final c in _goldRim) c.withValues(alpha: opacity)]).createShader(Offset.zero & size),
    );
    if (inner) {
      canvas.drawRRect(
        r.deflate(width + .6),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8
          ..color = Color.fromRGBO(255, 255, 255, .16 * opacity),
      );
    }
  }

  @override
  bool shouldRepaint(GoldRim old) => old.radius != radius || old.width != width || old.opacity != opacity;
}

/// The curved glass highlight over the top of a card, like light on a glossy surface.
class GlossPainter extends CustomPainter {
  const GlossPainter({this.strength = .3, this.reach = .46});
  final double strength, reach;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * reach * .62)
      ..quadraticBezierTo(w * .5, h * reach * 1.25, 0, h * reach * .9)
      ..close();
    canvas.drawPath(
      p,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.fromRGBO(255, 255, 255, strength), Color.fromRGBO(255, 255, 255, strength * .12)]).createShader(Rect.fromLTWH(0, 0, w, h * reach * 1.2)),
    );
  }

  @override
  bool shouldRepaint(GlossPainter old) => old.strength != strength || old.reach != reach;
}

/// A faint diagonal weave that stops a flat gradient from looking plastic.
class WeavePainter extends CustomPainter {
  const WeavePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x0AFFFFFF)
      ..strokeWidth = 1;
    for (var x = -size.height; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(WeavePainter old) => false;
}

/// A light band that sweeps across its parent now and then. Give neighbours different [phase]s.
class ShineSweep extends StatefulWidget {
  const ShineSweep({super.key, this.phase = 0, this.period = const Duration(milliseconds: 6200)});
  final double phase;
  final Duration period;
  @override
  State<ShineSweep> createState() => _ShineSweepState();
}

class _ShineSweepState extends State<ShineSweep> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period, value: widget.phase % 1)..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(child: CustomPaint(painter: _ShinePainter(_c), size: Size.infinite));
}

class _ShinePainter extends CustomPainter {
  _ShinePainter(this.c) : super(repaint: c);
  final Animation<double> c;

  @override
  void paint(Canvas canvas, Size size) {
    const active = .2; // the sweep takes the first fifth of the cycle
    final t = c.value;
    if (t > active) return;
    final k = Curves.easeInOut.transform(t / active);
    final w = size.width, h = size.height;
    final x = -w * .5 + (w * 2) * k;
    canvas.save();
    canvas.translate(x, 0);
    canvas.skew(-.45, 0);
    final band = Rect.fromLTWH(0, 0, w * .38, h);
    canvas.drawRect(band, Paint()..shader = const LinearGradient(colors: [Color(0x00FFFFFF), Color(0x33FFFFFF), Color(0x00FFFFFF)]).createShader(band));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShinePainter old) => false;
}

/// A glossy medallion behind an icon: a coloured glow, a dark glass disc, a bright rim.
class IconMedallion extends StatelessWidget {
  const IconMedallion({super.key, required this.icon, required this.accent, this.size = 46, this.selected = false, this.art});
  final IconData icon;

  /// Id of a 3D illustration to show (popping out of the disc) instead of the flat icon.
  final String? art;
  final Color accent;
  final double size;
  final bool selected;

  Widget _flat(List<Color> hot) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: hot).createShader(r),
        child: Icon(icon, size: size * .56, color: Colors.white, shadows: const [Shadow(color: Color(0x99000000), blurRadius: 4, offset: Offset(0, 2))]),
      );

  @override
  Widget build(BuildContext context) {
    final hot = selected ? const [Color(0xFFFFF6C8), Color(0xFFFFB300)] : [Colors.white, lighten(accent, .35)];
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(center: const Alignment(-.3, -.4), colors: [accent.withValues(alpha: selected ? .75 : .55), darken(accent, .55).withValues(alpha: .85)]),
            boxShadow: [BoxShadow(color: accent.withValues(alpha: selected ? .65 : .4), blurRadius: selected ? 16 : 10)],
            border: Border.all(color: Colors.white.withValues(alpha: selected ? .55 : .3), width: 1),
          ),
        ),
        Positioned(top: size * .08, left: size * .2, right: size * .2, height: size * .3, child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(size), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x66FFFFFF), Color(0x00FFFFFF)])))),
        if (art != null)
          Positioned(
            left: -size * .12,
            right: -size * .12,
            top: -size * .2,
            bottom: -size * .04,
            child: IllustrationView(art!, fallback: _flat(hot)),
          )
        else
          _flat(hot),
      ]),
    );
  }
}

/// A small corner ribbon such as NEW or HOT.
class CornerBadge extends StatelessWidget {
  const CornerBadge(this.text, {super.key, this.colors = const [Color(0xFFFF5A5F), Color(0xFFC1121F)]});
  final String text;
  final List<Color> colors;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          gradient: LinearGradient(colors: colors),
          border: Border.all(color: Colors.white.withValues(alpha: .7), width: .8),
          boxShadow: [BoxShadow(color: colors.last.withValues(alpha: .6), blurRadius: 6)],
        ),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w900, letterSpacing: .6, height: 1.1)),
      );
}

/// Gold gradient for text.
Shader goldShader(Rect r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF3B8), Color(0xFFFFC21A), Color(0xFFE08A00)]).createShader(r);

double deg(double d) => d * math.pi / 180;
