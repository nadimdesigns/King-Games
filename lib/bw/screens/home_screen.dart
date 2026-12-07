import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../format.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/art.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/tap.dart';
import 'games_screen.dart';
import 'sheets.dart';

enum HomeCat { popular, favorites, slots, live, fishing }

/// The casino lobby: header, hero banner, jackpot, category tiles, game grid.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeCat _cat = HomeCat.popular;

  List<Game> _games(Set<String> favs) => kGames.where((g) {
        switch (_cat) {
          case HomeCat.popular:
            return g.tags.contains(GameTag.popular);
          case HomeCat.favorites:
            return favs.contains(g.id);
          case HomeCat.slots:
            return g.tags.contains(GameTag.slots);
          case HomeCat.live:
            return g.tags.contains(GameTag.live);
          case HomeCat.fishing:
            return g.tags.contains(GameTag.fishing);
        }
      }).toList();

  void _allGames() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GamesScreen()));

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BwBackground(
        child: SafeArea(
          bottom: false,
          child: ValueListenableBuilder<Set<String>>(
            valueListenable: favorites,
            builder: (context, favs, _) {
              final games = _games(favs);
              return CustomScrollView(slivers: [
                SliverToBoxAdapter(child: _Header(onDeposit: () => showAmountSheet(context, TxType.deposit))),
                SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 22, 16, 0), child: _HeroBanner(onPlay: _allGames))),
                const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 0), child: JackpotPanel())),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    child: Row(children: [
                      for (final c in HomeCat.values) ...[
                        if (c != HomeCat.values.first) const SizedBox(width: 8),
                        Expanded(child: _CatTile(cat: c, selected: c == _cat, onTap: () => setState(() => _cat = c))),
                      ],
                    ]),
                  ),
                ),
                if (games.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(32, 36, 32, 24),
                      child: Text(
                        context.tr('No favourites yet. Long-press any game to add it here.', 'এখনো কোনো ফেভারিট নেই। যেকোনো গেমে চেপে ধরে যোগ করুন।'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.textDim, fontSize: 13.5, height: 1.5),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .86),
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final g = games[i];
                          return BwTap(
                            onTap: () => openGame(context, g),
                            onLongPress: () {
                              toggleFavorite(g.id);
                              showToast(context, favorites.value.contains(g.id) ? context.tr('Added to Favorites', 'ফেভারিটে যোগ হয়েছে') : context.tr('Removed from Favorites', 'ফেভারিট থেকে সরানো হয়েছে'));
                            },
                            child: GameArt(game: g, short: true, heart: true, radius: 14, titleSize: 10),
                          );
                        },
                        childCount: games.length,
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                    child: BwTap(
                      onTap: _allGames,
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: p.secondaryFill, borderRadius: BorderRadius.circular(23), border: Border.all(color: p.dark ? p.border : p.secondaryBorder.withValues(alpha: .5))),
                        child: Text(context.tr('View all games', 'সব গেম দেখুন'), style: TextStyle(color: p.dark ? Colors.white : p.secondaryText, fontSize: 14, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onDeposit});
  final VoidCallback onDeposit;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return SizedBox(
      height: 74,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          BwTap(onTap: () => showSettingsSheet(context), child: SizedBox(width: 40, height: 48, child: Icon(Icons.menu_rounded, color: p.gold, size: 32))),
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: const BwLogo(width: 68, compact: true))),
          BalancePill(onPlus: onDeposit),
          const SizedBox(width: 6),
          BwTap(
            onTap: () => showToast(context, context.tr('No new notifications', 'নতুন কোনো নোটিফিকেশন নেই')),
            child: SizedBox(
              width: 40,
              height: 48,
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                const Icon(Icons.notifications_rounded, color: Color(0xFFFFB020), size: 30),
                Positioned(
                  top: 5,
                  right: 2,
                  child: Container(
                    width: 17,
                    height: 17,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: const Color(0xFFE5251B), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.2)),
                    child: const Text('3', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, height: 1)),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.onPlay});
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Container(
      height: 128,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: p.banner),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.bannerBorder.withValues(alpha: p.dark ? .9 : .85), width: 2),
        boxShadow: [BoxShadow(color: p.dark ? const Color(0x778E5BFF) : p.shadow, blurRadius: p.dark ? 20 : 16, offset: const Offset(0, 6))],
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(.55, -.2), radius: .9, colors: [Color(0x66FFFFFF), Color(0x00FFFFFF)]))),
          ),
        ),
        Positioned(right: 4, top: -18, width: 150, height: 128, child: const CustomPaint(painter: PhoenixPainter())),
        const Positioned(right: 18, bottom: 8, child: SlotReels(width: 92)),
        Positioned(
          left: 16,
          top: 14,
          bottom: 14,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(
              'Play Big\nWin Bigger',
              style: TextStyle(
                color: Colors.white,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w900,
                fontSize: 24,
                height: 1.05,
                shadows: [Shadow(color: const Color(0xFF0A2A9E).withValues(alpha: .9), offset: const Offset(0, 2.5), blurRadius: 0), const Shadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 4))],
              ),
            ),
            BwTap(
              onTap: onPlay,
              child: Container(
                height: 32,
                padding: const EdgeInsets.only(left: 14, right: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE96A), Color(0xFFFFB400)]),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 3))],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(context.tr('Play Now', 'খেলুন'), style: const TextStyle(color: Color(0xFF3A2200), fontSize: 13.5, fontWeight: FontWeight.w800)),
                  const Icon(Icons.play_arrow_rounded, size: 20, color: Color(0xFF3A2200)),
                ]),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// JACKPOT ribbon with three counters that creep upwards, like a live progressive jackpot. The numbers are simulated.
class JackpotPanel extends StatefulWidget {
  const JackpotPanel({super.key});
  @override
  State<JackpotPanel> createState() => _JackpotPanelState();
}

class _JackpotPanelState extends State<JackpotPanel> {
  double _mini = 326.16, _grand = 57817.45, _major = 6734.28;
  final _rng = math.Random();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (!mounted) return;
      setState(() {
        _mini += .01 + _rng.nextDouble() * .12;
        _grand += .5 + _rng.nextDouble() * 2.5;
        _major += .05 + _rng.nextDouble() * .6;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p.dark ? const [Color(0xFF1F35D8), Color(0xFF2A1396)] : const [Color(0xFF1E7BFF), Color(0xFF0B3FC4)]),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFFFB400), width: 2),
        boxShadow: [BoxShadow(color: const Color(0xFFFFB400).withValues(alpha: p.dark ? .35 : .25), blurRadius: 16, offset: const Offset(0, 5))],
      ),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.star_rounded, color: Color(0xFFFFC21A), size: 20),
          const SizedBox(width: 6),
          Stack(children: [
            Text('JACKPOT', style: _jp(foreground: Paint()..style = PaintingStyle.stroke..strokeWidth = 5..strokeJoin = StrokeJoin.round..color = const Color(0xFF7A2A00))),
            ShaderMask(
              shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF7B0), Color(0xFFFFC21A), Color(0xFFFF8A00)]).createShader(r),
              blendMode: BlendMode.srcIn,
              child: Text('JACKPOT', style: _jp(color: Colors.white)),
            ),
          ]),
          const SizedBox(width: 6),
          const Icon(Icons.star_rounded, color: Color(0xFFFFC21A), size: 20),
        ]),
        const SizedBox(height: 4),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(flex: 10, child: _Tier(label: 'MINI', value: _mini, colors: const [Color(0xFF2EDB5C), Color(0xFF0E8A33)])),
          const SizedBox(width: 8),
          Expanded(flex: 13, child: _Tier(label: 'GRAND', value: _grand, big: true, colors: const [Color(0xFFFF4A3D), Color(0xFFB3141B)])),
          const SizedBox(width: 8),
          Expanded(flex: 10, child: _Tier(label: 'MAJOR', value: _major, colors: const [Color(0xFF3D8BFF), Color(0xFF1243D0)])),
        ]),
      ]),
    );
  }

  TextStyle _jp({Paint? foreground, Color? color}) => TextStyle(fontStyle: FontStyle.italic, fontWeight: FontWeight.w900, fontSize: 30, height: 1.1, letterSpacing: .5, foreground: foreground, color: color);
}

class _Tier extends StatelessWidget {
  const _Tier({required this.label, required this.value, required this.colors, this.big = false});
  final String label;
  final double value;
  final List<Color> colors;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: big ? 8 : 6, horizontal: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFD25A), width: 1.4),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 3))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: TextStyle(color: Colors.white, fontSize: big ? 12 : 10.5, fontWeight: FontWeight.w800, letterSpacing: .6, height: 1.1)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(money(value), style: TextStyle(color: Colors.white, fontSize: big ? 17 : 14, fontWeight: FontWeight.w800, height: 1.15, fontFeatures: const [FontFeature.tabularFigures()])),
        ),
      ]),
    );
  }
}

class _CatTile extends StatelessWidget {
  const _CatTile({required this.cat, required this.selected, required this.onTap});
  final HomeCat cat;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final (label, icon) = switch (cat) {
      HomeCat.popular => (context.tr('Popular', 'জনপ্রিয়'), const Icon(Icons.local_fire_department_rounded, color: Color(0xFFFF6A00), size: 30)),
      HomeCat.favorites => (context.tr('Favorites', 'ফেভারিট'), const Icon(Icons.star_rounded, color: Color(0xFFFFC21A), size: 30)),
      HomeCat.slots => (context.tr('Slots', 'স্লটস'), const Text('777', style: TextStyle(color: Color(0xFFFF3B30), fontSize: 17, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, height: 1.3, shadows: [Shadow(color: Color(0xFFFFC21A), blurRadius: 5), Shadow(color: Color(0x99000000), offset: Offset(0, 1.5))]))),
      HomeCat.live => (context.tr('Live', 'লাইভ'), const _LiveBadge()),
      HomeCat.fishing => (context.tr('Fishing', 'ফিশিং'), const Text('🦈', style: TextStyle(fontSize: 26, height: 1.25))),
    };
    return BwTap(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: .98,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p.tile),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? p.gold : p.tileBorder, width: selected ? 2 : 1),
            boxShadow: [BoxShadow(color: selected ? p.gold.withValues(alpha: .55) : p.shadow, blurRadius: selected ? 12 : 8, offset: const Offset(0, 3))],
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(height: 32, child: Center(child: icon)),
            const SizedBox(height: 3),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.dark ? Colors.white : p.text, fontSize: 10.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();
  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.sensors_rounded, color: Color(0xFFFF2D2D), size: 15),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
        decoration: BoxDecoration(color: const Color(0xFFE5251B), borderRadius: BorderRadius.circular(5)),
        child: const Text('LIVE', style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800, height: 1.15)),
      ),
    ]);
  }
}
