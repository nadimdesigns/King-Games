import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

/// "Liquid glass" surface in the iOS style: the page behind it is lightly blurred, a clear tint and a bright top highlight sit on
/// top, and the edge is a thin gradient line that is bright where the light hits and fades away on the far side.
///
/// Use it for every button and chip so they all share one look. [tint] colours the glass (white by default; gold for the
/// selected state); [strength] makes it more or less milky.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 20, this.padding = EdgeInsets.zero, this.tint = Colors.white, this.strength = 1, this.blur = 5, this.glow});
  final Widget child;
  final double radius;
  final EdgeInsets padding;
  final Color tint;
  final double strength;
  final double blur;

  /// Optional coloured halo around the glass (for a selected or primary state).
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(radius);
    final body = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint.withValues(alpha: .20 * strength), tint.withValues(alpha: .08 * strength)]),
      ),
      child: CustomPaint(
        foregroundPainter: _GlassEdge(radius),
        child: Padding(padding: padding, child: child),
      ),
    );
    // blur: 0 gives the glass look without blurring what is behind it (for things drawn over a game that repaints every frame)
    Widget g = ClipRRect(borderRadius: br, child: blur > 0 ? BackdropFilter(filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur), child: body) : body);
    if (glow != null) {
      g = DecoratedBox(decoration: BoxDecoration(borderRadius: br, boxShadow: [BoxShadow(color: glow!.withValues(alpha: .5), blurRadius: 14, spreadRadius: -3)]), child: g);
    }
    return g;
  }
}

class _GlassEdge extends CustomPainter {
  const _GlassEdge(this.radius);
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = RRect.fromRectAndRadius(rect.deflate(.5), Radius.circular(radius));
    // the specular band across the top
    canvas.save();
    canvas.clipRRect(r);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height * .35),
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x1CFFFFFF), Color(0x00FFFFFF)]).createShader(Rect.fromLTWH(0, 0, size.width, size.height * .35)),
    );
    canvas.restore();
    // the edge: bright top-left, dim in the middle, a faint glint bottom-right
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0x99FFFFFF), Color(0x26FFFFFF), Color(0x40FFFFFF)], stops: [0, .55, 1]).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlassEdge old) => old.radius != radius;
}
