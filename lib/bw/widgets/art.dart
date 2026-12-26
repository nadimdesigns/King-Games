import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../games/covers.dart';
import '../games/render3d.dart' show darken, lighten;
import '../state.dart';
import 'premium.dart';

/// One game tile: gradient card, the artwork, and the title on a dark fade at the bottom.
class GameArt extends StatelessWidget {
  const GameArt({super.key, required this.game, this.radius = 14, this.titleSize = 10.5, this.short = false, this.heart = false, this.showTitle = true, this.premium = false, this.shinePhase = 0});
  final Game game;
  final double radius;
  final double titleSize;

  /// Use [Game.shortName] (home grid) instead of the full name.
  final bool short;

  /// Show the favourite heart (filled when the player hearted this game).
  final bool heart;

  /// Draw the title on the dark fade at the bottom (off for small thumbnails).
  final bool showTitle;

  /// The rich version for the lobby: gold rim, gloss, glow, passing shine and badges.
  final bool premium;
  final double shinePhase;

  @override
  Widget build(BuildContext context) {
    if (premium) return _premium(context);
    final label = short ? game.label : game.name;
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
        if (showTitle)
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
        if (heart) _heart(),
        IgnorePointer(
          child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), border: Border.all(color: const Color(0x40FFFFFF)))),
        ),
      ]),
    );
  }

  Widget _heart() => ValueListenableBuilder<Set<String>>(
        valueListenable: favorites,
        builder: (_, favs, _) => favs.contains(game.id) ? const Positioned(top: 6, right: 6, child: Icon(Icons.favorite_rounded, size: 16, color: Color(0xFFFF5C7A))) : const SizedBox.shrink(),
      );

  String? get _badge => switch (game.id) {
        'marriage29' => 'NEW',
        'carrom' || 'cricket' || 'moto' => 'HOT',
        _ => null,
      };

  /// The lobby tile: deep colour, light from the top left, a gold rim, a glow in the game's colour and a shine that passes by.
  Widget _premium(BuildContext context) {
    final label = short ? game.label : game.name;
    final c0 = game.colors.first, c1 = game.colors.last;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(color: c0.withValues(alpha: .42), blurRadius: 16, offset: const Offset(0, 6)),
          const BoxShadow(color: Color(0x88000000), blurRadius: 6, offset: Offset(0, 3)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(fit: StackFit.expand, children: [
          RepaintBoundary(
            child: Stack(fit: StackFit.expand, children: [
              DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [lighten(c0, .1), c0, darken(c1, .25)], stops: const [0, .45, 1]))),
              const CustomPaint(painter: WeavePainter()),
              // light behind the picture
              DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -.2), radius: .8, colors: [lighten(c0, .55).withValues(alpha: .55), c0.withValues(alpha: 0)]))),
              // dark corners
              const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(radius: 1.05, colors: [Color(0x00000000), Color(0x55000000)], stops: [.55, 1]))),
              Padding(
                padding: EdgeInsets.only(bottom: showTitle ? 18 : 0),
                child: Stack(fit: StackFit.expand, children: [
                  // soft shadow of the picture
                  Transform.translate(
                    offset: const Offset(0, 5),
                    child: ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 4, sigmaY: 4), child: ColorFiltered(colorFilter: const ColorFilter.mode(Color(0x77000000), BlendMode.srcIn), child: GameCover(game.id))),
                  ),
                  GameCover(game.id),
                ]),
              ),
              CustomPaint(painter: GlossPainter(strength: .34, reach: showTitle ? .5 : .42)),
              if (showTitle)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xB3050A18), Color(0xE6050A18)], stops: [0, .45, 1])),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(4, titleSize * 1.2, 4, titleSize * .5),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(label, maxLines: 1, style: TextStyle(color: Colors.white, fontSize: titleSize, fontWeight: FontWeight.w800, letterSpacing: .3, height: 1.15, shadows: const [Shadow(color: Colors.black87, blurRadius: 4)])),
                        ),
                        const SizedBox(height: 3),
                        Container(height: 2, width: 22, decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), gradient: const LinearGradient(colors: [Color(0x00FFC21A), Color(0xFFFFC21A), Color(0x00FFC21A)]))),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
          ShineSweep(phase: shinePhase),
          if (_badge != null) Positioned(top: 6, left: 6, child: CornerBadge(_badge!, colors: _badge == 'NEW' ? const [Color(0xFF22D3A0), Color(0xFF0B8A6A)] : const [Color(0xFFFF7A3D), Color(0xFFD62E1F)])),
          if (heart) _heart(),
          IgnorePointer(child: CustomPaint(painter: GoldRim(radius: radius, width: 1.6, opacity: .95))),
        ]),
      ),
    );
  }

  Widget _art(Game g) => Padding(padding: EdgeInsets.only(bottom: showTitle ? 14 : 0), child: GameCover(g.id));
}
