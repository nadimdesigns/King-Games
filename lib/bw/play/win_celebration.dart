import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../i18n.dart';
import '../sfx.dart';
import '../widgets/motion.dart';
import '../widgets/art.dart';
import 'play_scaffold.dart';

enum WinTier { nice, big, mega, jackpot }

/// How exciting a win is, from how many times the stake it paid.
WinTier winTierFor(int amount, int bet) {
  final r = bet <= 0 ? 0 : amount / bet;
  if (r >= 100) return WinTier.jackpot;
  if (r >= 20) return WinTier.mega;
  if (r >= 5) return WinTier.big;
  return WinTier.nice;
}

/// Pops the celebration: rotating rays, a confetti burst, a zooming title with a count-up and stars, plus sound and haptics.
/// Closes itself after a few seconds (longer for bigger wins) or on tap. Completes when it is gone.
Future<void> showWinCelebration(BuildContext context, {required int amount, required int bet, String? subtitle, bool quick = false}) {
  final tier = winTierFor(amount, bet);
  Sfx.play(tier == WinTier.nice ? 'win_small' : 'win_big');
  Sfx.buzz(heavy: tier != WinTier.nice);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'win',
    barrierColor: Colors.black.withValues(alpha: .62),
    transitionDuration: const Duration(milliseconds: 200),
    transitionBuilder: (context, anim, _, child) => FadeTransition(opacity: anim, child: child),
    pageBuilder: (context, _, _) => WinCelebration(amount: amount, tier: tier, subtitle: subtitle, quick: quick),
  );
}

class WinCelebration extends StatefulWidget {
  const WinCelebration({super.key, required this.amount, required this.tier, this.subtitle, this.quick = false});
  final int amount;
  final WinTier tier;
  final String? subtitle;
  final bool quick;

  @override
  State<WinCelebration> createState() => _WinCelebrationState();
}

class _WinCelebrationState extends State<WinCelebration> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..forward();
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat();
  late final AnimationController _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400))..forward();
  Timer? _close;

  int get _stars => widget.tier.index + 1;

  Duration get _hold {
    final base = switch (widget.tier) { WinTier.nice => 2200, WinTier.big => 3200, WinTier.mega => 4000, WinTier.jackpot => 4800 };
    return Duration(milliseconds: widget.quick ? math.min(base, 2000) : base);
  }

  @override
  void initState() {
    super.initState();
    _close = Timer(_hold, () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  void dispose() {
    _close?.cancel();
    _intro.dispose();
    _loop.dispose();
    _burst.dispose();
    super.dispose();
  }

  (String, String, String, String) _words(BuildContext c) => switch (widget.tier) {
        WinTier.nice => (c.tr('NICE WIN!', 'ভালো জিত!'), c.tr('Congratulations!', 'অভিনন্দন!'), c.tr('Keep it rolling!', 'চালিয়ে যান!'), ''),
        WinTier.big => (c.tr('BIG WIN!', 'বড় জিত!'), c.tr('Congratulations!', 'অভিনন্দন!'), c.tr("You're on fire!", 'আপনি আগুনে আছেন!'), ''),
        WinTier.mega => (c.tr('MEGA WIN!', 'মেগা জিত!'), c.tr('Amazing luck!', 'অসাধারণ ভাগ্য!'), c.tr('Legendary spin!', 'দুর্দান্ত স্পিন!'), ''),
        WinTier.jackpot => (c.tr('JACKPOT!', 'জ্যাকপট!'), c.tr('You are a KING!', 'আপনি একজন কিং!'), c.tr('Once in a lifetime!', 'জীবনে একবারই!'), ''),
      };

  @override
  Widget build(BuildContext context) {
    final (title, hello, cheer, _) = _words(context);
    final pop = CurvedAnimation(parent: _intro, curve: const Interval(0, .5, curve: Curves.elasticOut));
    final count = CurvedAnimation(parent: _intro, curve: const Interval(.15, .85, curve: Curves.easeOutCubic));
    final gold = widget.tier == WinTier.jackpot ? const [Color(0xFFFFFFFF), Color(0xFFFFE066), Color(0xFFFF8A00)] : const [Color(0xFFFFF4A8), Color(0xFFFFC21A), Color(0xFFE08A00)];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).maybePop(),
      child: Material(
        type: MaterialType.transparency,
        child: Stack(fit: StackFit.expand, children: [
          RepaintBoundary(child: CustomPaint(painter: _RaysPainter(_loop, widget.tier))),
          RepaintBoundary(child: CustomPaint(painter: _ConfettiPainter(_burst, widget.tier))),
          Center(
            child: ScaleTransition(
              scale: Tween(begin: .2, end: 1.0).animate(pop),
              child: FadeTransition(
                opacity: CurvedAnimation(parent: _intro, curve: const Interval(0, .2)),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 28),
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B3BE0), Color(0xFF071262)]),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: kGold, width: 3),
                    boxShadow: [BoxShadow(color: kGold.withValues(alpha: .55), blurRadius: 36, spreadRadius: 2)],
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (var i = 0; i < _stars; i++)
                        _PopStar(controller: _intro, index: i, big: i == (_stars - 1) / 2 && _stars.isOdd),
                    ]),
                    const SizedBox(height: 6),
                    Shine(
                      period: const Duration(milliseconds: 2000),
                      strength: .7,
                      child: ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: gold).createShader(r),
                        child: Text(title, key: const ValueKey('win_title'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 38, fontStyle: FontStyle.italic, fontWeight: FontWeight.w900, height: 1.05, shadows: [Shadow(color: Color(0xFF7A2A00), blurRadius: 0, offset: Offset(0, 3))])),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(hello, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
                    if (widget.subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(widget.subtitle!, textAlign: TextAlign.center, style: const TextStyle(color: kGold, fontSize: 14.5, fontWeight: FontWeight.w700)),
                    ],
                    const SizedBox(height: 12),
                    Floaty(
                      amplitude: 3,
                      period: const Duration(milliseconds: 1400),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 8, 20, 8),
                        decoration: BoxDecoration(color: const Color(0xFF000B3A), borderRadius: BorderRadius.circular(40), border: Border.all(color: const Color(0xFF3A74FF), width: 1.5)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Coin(size: 38),
                          const SizedBox(width: 10),
                          AnimatedBuilder(
                            animation: count,
                            builder: (context, _) => Text('+${groupInt((widget.amount * count.value).round())}', key: const ValueKey('win_amount'), style: const TextStyle(color: kGold, fontSize: 32, fontWeight: FontWeight.w900, fontFeatures: [FontFeature.tabularFigures()])),
                          ),
                        ]),
                      ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(cheer, style: TextStyle(color: Colors.white.withValues(alpha: .85), fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Text(context.tr('Tap to continue', 'চালিয়ে যেতে ট্যাপ করুন'), style: TextStyle(color: Colors.white.withValues(alpha: .45), fontSize: 11)),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PopStar extends StatelessWidget {
  const _PopStar({required this.controller, required this.index, required this.big});
  final AnimationController controller;
  final int index;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: controller, curve: Interval(.25 + index * .1, math.min(1, .55 + index * .1), curve: Curves.elasticOut));
    return ScaleTransition(
      scale: a,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Icon(Icons.star_rounded, size: big ? 46 : 36, color: kGold, shadows: const [Shadow(color: Color(0xFFFF8A00), blurRadius: 10)]),
      ),
    );
  }
}

class _RaysPainter extends CustomPainter {
  _RaysPainter(this.t, this.tier) : super(repaint: t);
  final Animation<double> t;
  final WinTier tier;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * .48);
    final r = size.longestSide;
    final paint = Paint()..shader = RadialGradient(colors: [const Color(0x66FFD54A), const Color(0x00FFD54A)]).createShader(Rect.fromCircle(center: c, radius: r * .7));
    final n = 12 + tier.index * 4;
    final turn = t.value * 2 * math.pi;
    for (var i = 0; i < n; i += 2) {
      final a = turn + i * 2 * math.pi / n;
      final w = math.pi / n * .95;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + r * math.cos(a - w), c.dy + r * math.sin(a - w))
          ..lineTo(c.dx + r * math.cos(a + w), c.dy + r * math.sin(a + w))
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RaysPainter old) => false;
}

class _Bit {
  _Bit(math.Random r) {
    angle = -math.pi / 2 + (r.nextDouble() - .5) * math.pi * 1.5;
    speed = 260 + r.nextDouble() * 620;
    spin = (r.nextDouble() - .5) * 14;
    size = 6 + r.nextDouble() * 8;
    color = _palette[r.nextInt(_palette.length)];
    coin = r.nextInt(5) == 0;
    sway = r.nextDouble() * 2 * math.pi;
  }
  late final double angle, speed, spin, size, sway;
  late final Color color;
  late final bool coin;
  static const _palette = [Color(0xFFFFC21A), Color(0xFFFF4D6D), Color(0xFF39E27B), Color(0xFF4DA3FF), Color(0xFFB650F7), Color(0xFFFFFFFF), Color(0xFFFF8A00)];
}

/// A one-shot burst from behind the card: bits fly out, then drift down under gravity and fade.
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, WinTier tier)
      : bits = List.generate(34 + tier.index * 22, (i) => _Bit(math.Random(i * 7 + 3))),
        super(repaint: t);
  final Animation<double> t;
  final List<_Bit> bits;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * .5);
    final secs = t.value * 3.4;
    final paint = Paint();
    for (final b in bits) {
      final drag = 1 - math.exp(-secs * 2.2); // quick start, then it slows down
      final x = origin.dx + math.cos(b.angle) * b.speed * drag * .75 + math.sin(secs * 3 + b.sway) * 10 * secs;
      final y = origin.dy + math.sin(b.angle) * b.speed * drag * .75 + 330 * secs * secs * .5;
      final alpha = (1 - ((t.value - .7) / .3).clamp(0.0, 1.0));
      paint.color = b.color.withValues(alpha: alpha);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(b.spin * secs);
      if (b.coin) {
        canvas.scale(math.cos(secs * 8 + b.sway).abs().clamp(.15, 1.0), 1);
        canvas.drawCircle(Offset.zero, b.size * .8, paint..color = const Color(0xFFFFC21A).withValues(alpha: alpha));
      } else {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: b.size, height: b.size * .5), const Radius.circular(1.5)), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => false;
}
