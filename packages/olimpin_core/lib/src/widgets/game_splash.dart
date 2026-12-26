import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../games/illustrate.dart';
import '../i18n.dart';
import '../theme/palette.dart';
import '../widgets/background.dart';
import '../widgets/glass.dart';

/// Opens a game the way the single-game apps open: a splash "window" with the game's picture, its name and a loading bar, then the
/// game itself fades in. [builder] makes the playable screen.
Route<void> gameLaunchRoute({
  required String heroId,
  required String title,
  required String titleBn,
  required Color accent,
  required WidgetBuilder builder,
  Duration duration = const Duration(milliseconds: 1400),
}) {
  return PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, _) => GameSplash(
      heroId: heroId,
      title: title,
      titleBn: titleBn,
      accent: accent,
      duration: duration,
      onDone: (ctx) => Navigator.of(ctx).pushReplacement(_openRoute(builder)),
    ),
    transitionsBuilder: (context, anim, _, child) => FadeTransition(opacity: anim, child: child),
  );
}

Route<void> _openRoute(WidgetBuilder builder) => PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, _, _) => builder(context),
      transitionsBuilder: (context, anim, _, child) {
        final c = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(opacity: c, child: ScaleTransition(scale: Tween(begin: 1.05, end: 1.0).animate(c), child: child));
      },
    );

class GameSplash extends StatefulWidget {
  const GameSplash({super.key, required this.heroId, required this.title, required this.titleBn, required this.accent, required this.onDone, this.duration = const Duration(milliseconds: 1400)});
  final String heroId, title, titleBn;
  final Color accent;
  final Duration duration;

  /// Called once, when the bar is full. Gets the splash's own context (to replace its route).
  final void Function(BuildContext context) onDone;

  @override
  State<GameSplash> createState() => _GameSplashState();
}

class _GameSplashState extends State<GameSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _bar = AnimationController(vsync: this, duration: widget.duration);
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _bar.forward();
    _t = Timer(widget.duration + const Duration(milliseconds: 120), () {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) widget.onDone(context);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final w = MediaQuery.sizeOf(context).width;
    final card = (w * .8).clamp(240.0, 340.0);
    final box = card * .62;
    return Scaffold(
      body: BwBackground(
        child: Center(
          child: Glass(
            key: const ValueKey('game_splash'),
            radius: 34,
            strength: 1.5,
            blur: 8,
            padding: const EdgeInsets.fromLTRB(26, 30, 26, 26),
            child: SizedBox(
              width: card - 52,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  width: box,
                  height: box,
                  child: Glass(
                    radius: box * .235,
                    glow: widget.accent,
                    child: Stack(fit: StackFit.expand, children: [
                      DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(box * .235), gradient: RadialGradient(colors: [widget.accent.withValues(alpha: .45), widget.accent.withValues(alpha: 0)]))),
                      Padding(padding: EdgeInsets.all(box * .06), child: IllustrationView(widget.heroId, fallback: const SizedBox.shrink())),
                    ]),
                  ),
                ),
                const SizedBox(height: 22),
                Text(context.tr(widget.title, widget.titleBn), textAlign: TextAlign.center, style: TextStyle(color: p.text, fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 18),
                AnimatedBuilder(
                  animation: _bar,
                  builder: (context, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 6,
                      child: Stack(children: [
                        DecoratedBox(decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14)), child: const SizedBox.expand()),
                        FractionallySizedBox(
                          widthFactor: Curves.easeInOut.transform(_bar.value),
                          child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: p.primary)), child: const SizedBox.expand()),
                        ),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(context.tr('Loading…', 'লোড হচ্ছে…'), style: TextStyle(color: p.textDim, fontSize: 12)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
