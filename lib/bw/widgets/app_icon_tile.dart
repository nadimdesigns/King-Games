import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../games/covers.dart';
import '../games/render3d.dart' show darken, lighten;
import '../state.dart';
import '../theme/palette.dart';
import 'premium.dart';

/// A game as a phone app icon: a square (1:1) rounded icon with the 3D picture filling it, and the game's name BELOW the
/// icon, outside of it, like the home screen of an iPhone.
class AppIconTile extends StatelessWidget {
  const AppIconTile({super.key, required this.game, this.short = true, this.heart = true, this.labelSize = 12.5});
  final Game game;
  final bool short;
  final bool heart;
  final double labelSize;

  String? get _badge => switch (game.id) {
        'marriage29' => 'NEW',
        'carrom' || 'cricket' || 'moto' => 'HOT',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      AspectRatio(aspectRatio: 1, child: _icon()),
      const SizedBox(height: 7),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          short ? game.label : game.name,
          maxLines: 1,
          style: TextStyle(color: p.text, fontSize: labelSize, fontWeight: FontWeight.w600, letterSpacing: .1, height: 1.15, shadows: [Shadow(color: Colors.black.withValues(alpha: p.dark ? .45 : .12), blurRadius: 4, offset: const Offset(0, 1))]),
        ),
      ),
    ]);
  }

  Widget _icon() => LayoutBuilder(builder: (context, c) {
        final shape = RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(c.maxWidth * .235));
        final c0 = game.colors.first, c1 = game.colors.last;
        return DecoratedBox(
          decoration: ShapeDecoration(shape: shape, shadows: [
            BoxShadow(color: c0.withValues(alpha: .5), blurRadius: 18, offset: const Offset(0, 8)),
            const BoxShadow(color: Color(0x55000000), blurRadius: 5, offset: Offset(0, 2)),
          ]),
          child: ClipPath(
            clipper: ShapeBorderClipper(shape: shape),
            child: Stack(fit: StackFit.expand, children: [
              RepaintBoundary(
                child: Stack(fit: StackFit.expand, children: [
                  DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [lighten(c0, .16), c0, darken(c1, .22)], stops: const [0, .5, 1]))),
                  DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -.1), radius: .75, colors: [lighten(c0, .6).withValues(alpha: .55), c0.withValues(alpha: 0)]))),
                  Padding(padding: EdgeInsets.all(c.maxWidth * .04), child: GameCover(game.id)),
                ]),
              ),
              const CustomPaint(painter: GlossPainter(strength: .32, reach: .46)),
              if (_badge != null) Positioned(top: 6, left: 6, child: CornerBadge(_badge!, colors: _badge == 'NEW' ? const [Color(0xFF22D3A0), Color(0xFF0B8A6A)] : const [Color(0xFFFF7A3D), Color(0xFFD62E1F)])),
              if (heart)
                ValueListenableBuilder<Set<String>>(
                  valueListenable: favorites,
                  builder: (_, favs, _) => favs.contains(game.id) ? const Positioned(top: 6, right: 6, child: Icon(Icons.favorite_rounded, size: 16, color: Color(0xFFFF5C7A))) : const SizedBox.shrink(),
                ),
              IgnorePointer(child: DecoratedBox(decoration: ShapeDecoration(shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(c.maxWidth * .235), side: const BorderSide(color: Color(0x4DFFFFFF), width: 1))))),
            ]),
          ),
        );
      });
}
