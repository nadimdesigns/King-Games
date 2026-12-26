import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../games/covers.dart';
import '../state.dart';

/// A glossy gold coin with a symbol in the middle.
class Coin extends StatelessWidget {
  const Coin({super.key, this.size = 28, this.symbol = ''});
  final double size;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(center: Alignment(-.4, -.5), radius: 1.1, colors: [Color(0xFFFFF7B8), Color(0xFFFFC21A), Color(0xFFC77700)]),
        border: Border.all(color: const Color(0xFFFFE680), width: size * .07),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 3))],
      ),
      child: Container(
        width: size * .66,
        height: size * .66,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFB36B00), width: size * .035)),
        child: symbol.isEmpty ? null : Text(symbol, style: TextStyle(fontSize: size * .42, fontWeight: FontWeight.w800, height: 1, color: const Color(0xFF9A5200))),
      ),
    );
  }
}

/// One game tile: gradient card, the artwork, and the title on a dark fade at the bottom.
class GameArt extends StatelessWidget {
  const GameArt({super.key, required this.game, this.radius = 14, this.titleSize = 10.5, this.short = false, this.heart = false});
  final Game game;
  final double radius;
  final double titleSize;

  /// Use [Game.shortName] (home grid) instead of the full name.
  final bool short;

  /// Show the favourite heart (filled when the player hearted this game).
  final bool heart;

  @override
  Widget build(BuildContext context) {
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
        if (heart)
          ValueListenableBuilder<Set<String>>(
            valueListenable: favorites,
            builder: (_, favs, _) => favs.contains(game.id)
                ? const Positioned(top: 6, right: 6, child: Icon(Icons.favorite_rounded, size: 16, color: Color(0xFFFF5C7A)))
                : const SizedBox.shrink(),
          ),
        IgnorePointer(
          child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), border: Border.all(color: const Color(0x40FFFFFF)))),
        ),
      ]),
    );
  }

  Widget _art(Game g) => Padding(padding: const EdgeInsets.only(bottom: 14), child: GameCover(g.id));
}
