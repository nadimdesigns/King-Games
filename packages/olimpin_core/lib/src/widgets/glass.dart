import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

/// "Liquid glass" surface in the iOS style: the page behind it is lightly blurred, a clear tint and a bright top highlight sit on
/// top, and the edge is a thin gradient line that is bright where the light hits and fades away on the far side.
///
/// Use it for every button and chip so they all share one look. [tint] colours the glass (white by default; gold for the
/// selected state); [strength] makes it more or less milky.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 20, this.padding = EdgeInsets.zero, this.tint = Colors.white, this.strength = 1, this.blur = 0, this.glow});
  final Widget child;
  final double radius;
  final EdgeInsets padding;
  final Color tint;
  final double strength;
  /// Blur of what is behind the glass. 0 by default: a blur layer costs a lot of GPU time on a phone (the lobby has ~20 glass pieces
  /// at once) and the page behind is a smooth gradient, where it cannot be seen anyway. Only dialogs and sheets set it.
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

/// The surface of a dialog or sheet. Dark mode: dark glass (deep navy, blurred behind, a thin lit rim), never the milky white glass.
/// Light mode: the white glass when [lightGlass] is set, else the plain theme surface with a border.
class GlassPanel extends StatelessWidget {
  const GlassPanel({super.key, required this.child, this.radius = 24, this.padding = EdgeInsets.zero, this.lightGlass = false});
  final Widget child;
  final double radius;
  final EdgeInsets padding;
  final bool lightGlass;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final br = BorderRadius.circular(radius);
    if (p.dark) {
      return DecoratedBox(
        decoration: BoxDecoration(borderRadius: br, boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 32, offset: Offset(0, 12))]),
        child: ClipRRect(
          borderRadius: br,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: br, gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xE8141E40), Color(0xF2070B1E)])),
              child: CustomPaint(foregroundPainter: _GlassEdge(radius), child: Padding(padding: padding, child: child)),
            ),
          ),
        ),
      );
    }
    if (lightGlass) return Glass(radius: radius, strength: 1.5, blur: 8, padding: padding, child: child);
    return DecoratedBox(
      decoration: BoxDecoration(color: p.surface, borderRadius: br, border: Border.all(color: p.border)),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// A dialog on a [GlassPanel]: [title], [content] and [actions] (right-aligned, wrapping when narrow).
class GlassDialog extends StatelessWidget {
  const GlassDialog({super.key, this.title, this.content, this.actions = const [], this.maxWidth = 340});
  final Widget? title, content;
  final List<Widget> actions;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: GlassPanel(
          radius: 26,
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title != null) ...[DefaultTextStyle.merge(style: const TextStyle(fontSize: 20), child: title!), const SizedBox(height: 12)],
            if (content != null) Flexible(child: content!),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 14),
              Align(alignment: Alignment.centerRight, child: Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, runSpacing: 4, children: actions)),
            ],
          ]),
        ),
      ),
    );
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
