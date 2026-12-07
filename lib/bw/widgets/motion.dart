import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Gentle endless bobbing (and a hint of tilt). Give neighbours different [phase]s so they don't move in lock-step.
class Floaty extends StatefulWidget {
  const Floaty({
    super.key,
    required this.child,
    this.amplitude = 4,
    this.period = const Duration(milliseconds: 3200),
    this.phase = 0,
    this.tilt = 0,
  });
  final Widget child;
  final double amplitude;
  final Duration period;
  final double phase;

  /// Peak rotation in radians.
  final double tilt;

  @override
  State<Floaty> createState() => _FloatyState();
}

class _FloatyState extends State<Floaty> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.period,
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final a = 2 * math.pi * (_c.value + widget.phase);
        final w = Transform.translate(
          offset: Offset(0, math.sin(a) * widget.amplitude),
          child: child,
        );
        return widget.tilt == 0
            ? w
            : Transform.rotate(
                angle: math.sin(a + 1.3) * widget.tilt,
                child: w,
              );
      },
    );
  }
}

/// Fade + rise + slight zoom when first built. [index] staggers a row/grid of items.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.child,
    this.index = 0,
    this.step = 70,
    this.dy = 22,
  });
  final Widget child;
  final int index;
  final int step; // ms between items
  final double dy;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  static const _dur = 480;
  late final int _delay = (widget.index.clamp(0, 12)) * widget.step;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _delay + _dur),
  )..forward();
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Interval(_delay / (_delay + _dur), 1, curve: Curves.easeOutCubic),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(
          offset: Offset(0, (1 - _t.value) * widget.dy),
          child: Transform.scale(scale: .94 + .06 * _t.value, child: child),
        ),
      ),
    );
  }
}

/// A soft diagonal glint that sweeps across [child] every [period] (painted only over the child's opaque pixels).
class Shine extends StatefulWidget {
  const Shine({
    super.key,
    required this.child,
    this.period = const Duration(milliseconds: 4200),
    this.delay = 0,
    this.strength = .38,
  });
  final Widget child;
  final Duration period;
  final double delay; // 0..1 offset into the cycle
  final double strength;

  @override
  State<Shine> createState() => _ShineState();
}

class _ShineState extends State<Shine> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.period,
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final v = (_c.value + widget.delay) % 1.0;
        final sweep = Curves.easeInOut.transform(
          (v / .38).clamp(0.0, 1.0),
        ); // sweeps during the first 38% of the cycle, then rests
        final x = -1.6 + 3.2 * sweep;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment(x - .5, -.6),
            end: Alignment(x + .5, .6),
            colors: [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: widget.strength),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(r),
          child: child,
        );
      },
    );
  }
}

/// Soft pulsing glow behind [child].
class Glow extends StatefulWidget {
  const Glow({
    super.key,
    required this.child,
    this.color = const Color(0xFFFFB400),
    this.radius = 40,
    this.period = const Duration(milliseconds: 2600),
  });
  final Widget child;
  final Color color;
  final double radius;
  final Duration period;

  @override
  State<Glow> createState() => _GlowState();
}

class _GlowState extends State<Glow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.period,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: .15 + .25 * _c.value),
              blurRadius: widget.radius * (.7 + .5 * _c.value),
              spreadRadius: widget.radius * .1,
            ),
          ],
        ),
        child: child,
      ),
    );
  }
}
