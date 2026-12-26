import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import '../theme/palette.dart';
import '../widgets/logo.dart';
import '../widgets/motion.dart';

/// Launch screen: the logo zooms in with rays and sparkles behind it while a gold bar fills, then [onDone] fires.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.onDone,
    this.duration = const Duration(milliseconds: 2800),
  });
  final VoidCallback onDone;
  final Duration duration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _main =
      AnimationController(vsync: this, duration: widget.duration)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) widget.onDone();
        })
        ..forward();
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat();

  @override
  void initState() {
    super.initState();
    Sfx.play('intro', volume: .8);
  }

  @override
  void dispose() {
    _main.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final logo = math.min(size.width * .74, 340.0);
    final zoom = CurvedAnimation(
      parent: _main,
      curve: const Interval(0, .42, curve: Curves.elasticOut),
    );
    final fade = CurvedAnimation(
      parent: _main,
      curve: const Interval(0, .18, curve: Curves.easeOut),
    );
    final text = CurvedAnimation(
      parent: _main,
      curve: const Interval(.38, .62, curve: Curves.easeOut),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: kSystemNavColor,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF0A1226),
        body: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF1B2D5A),
                    Color(0xFF0A1226),
                    Color(0xFF060B18),
                  ],
                ),
              ),
            ),
            RepaintBoundary(child: CustomPaint(painter: _SplashPainter(_loop))),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: Listenable.merge([zoom, fade]),
                    builder: (context, child) => Opacity(
                      opacity: fade.value.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: .35 + .65 * zoom.value,
                        child: child,
                      ),
                    ),
                    child: Glow(
                      radius: logo * .22,
                      color: const Color(0xFFFF9A1A),
                      child: Shine(
                        period: const Duration(milliseconds: 2400),
                        delay: .05,
                        strength: .45,
                        child: BwLogo(width: logo, float: true),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FadeTransition(
                    opacity: text,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, .6),
                        end: Offset.zero,
                      ).animate(text),
                      child: Text(
                        'PLAY · COMPETE · ENJOY',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: .92),
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 3,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 56,
              right: 56,
              bottom: 64 + MediaQuery.paddingOf(context).bottom,
              child: FadeTransition(
                opacity: text,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation: _main,
                      builder: (context, _) => ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Stack(
                          children: [
                            Container(
                              height: 6,
                              color: Colors.white.withValues(alpha: .14),
                            ),
                            FractionallySizedBox(
                              widthFactor: Curves.easeInOut.transform(
                                _main.value,
                              ),
                              child: Container(
                                height: 6,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Color(0xFFFFE066),
                                      Color(0xFFFF9F1A),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      context.tr('Loading…', 'লোড হচ্ছে…'),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .6),
                        fontSize: 11.5,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Slowly turning gold rays and twinkling stars.
class _SplashPainter extends CustomPainter {
  _SplashPainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * .46);
    final turn = t.value * 2 * math.pi;
    final r = size.longestSide;
    final ray = Paint()
      ..shader = RadialGradient(
        colors: [const Color(0x30FFC21A), const Color(0x00FFC21A)],
      ).createShader(Rect.fromCircle(center: c, radius: r * .75));
    const n = 16;
    for (var i = 0; i < n; i += 2) {
      final a = turn + i * 2 * math.pi / n;
      const w = math.pi / n * .9;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + r * math.cos(a - w), c.dy + r * math.sin(a - w))
          ..lineTo(c.dx + r * math.cos(a + w), c.dy + r * math.sin(a + w))
          ..close(),
        ray,
      );
    }
    final rng = math.Random(9);
    final star = Paint();
    for (var i = 0; i < 26; i++) {
      final p = Offset(
        rng.nextDouble() * size.width,
        rng.nextDouble() * size.height,
      );
      final ph = rng.nextDouble() * 2 * math.pi;
      final tw = .5 + .5 * math.sin(t.value * 2 * math.pi * (3 + i % 4) + ph);
      star.color = Colors.white.withValues(alpha: .15 + .6 * tw);
      final s = 1 + 2.2 * tw * (i % 3 == 0 ? 1.4 : 1);
      canvas.drawCircle(p, s, star);
      if (i % 4 == 0) {
        final l = Paint()
          ..color = Colors.white.withValues(alpha: .35 * tw)
          ..strokeWidth = 1;
        canvas.drawLine(p - Offset(s * 3, 0), p + Offset(s * 3, 0), l);
        canvas.drawLine(p - Offset(0, s * 3), p + Offset(0, s * 3), l);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SplashPainter old) => false;
}
