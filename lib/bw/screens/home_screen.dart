import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../format.dart';
import '../play/play_wallet.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/art.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/motion.dart';
import '../widgets/tap.dart';
import 'games_screen.dart';
import 'sheets.dart';

enum HomeCat { popular, favorites, slots, live, fishing }

const double _kPad = 10; // the design runs nearly edge to edge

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
        child: ValueListenableBuilder<Set<String>>(
          valueListenable: favorites,
          builder: (context, favs, _) {
            final games = _games(favs);
            return CustomScrollView(slivers: [
              SliverToBoxAdapter(child: _Header(onDeposit: () => showAmountSheet(context, TxType.deposit))),
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(_kPad, 4, _kPad, 0), child: Reveal(child: _HeroBanner(onPlay: _allGames)))),
              const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(_kPad, 12, _kPad, 0), child: Reveal(index: 1, child: JackpotPanel()))),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(_kPad, 12, _kPad, 0),
                  child: Row(children: [
                    for (final c in HomeCat.values) ...[
                      if (c != HomeCat.values.first) const SizedBox(width: 7),
                      Expanded(child: Reveal(index: 2 + c.index, step: 60, child: _CatTile(cat: c, selected: c == _cat, onTap: () => setState(() => _cat = c)))),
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
                  padding: const EdgeInsets.fromLTRB(_kPad, 12, _kPad, 0),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 220 / 226),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) {
                        final g = games[i];
                        return Reveal(
                          key: ValueKey('${_cat.name}_${g.id}'),
                          index: i % 3 + i ~/ 3,
                          step: 80,
                          child: BwTap(
                            key: ValueKey('game_${g.id}'),
                            onTap: () => openGame(context, g),
                            onLongPress: () {
                              toggleFavorite(g.id);
                              showToast(context, favorites.value.contains(g.id) ? context.tr('Added to Favorites', 'ফেভারিটে যোগ হয়েছে') : context.tr('Removed from Favorites', 'ফেভারিট থেকে সরানো হয়েছে'));
                            },
                            child: GameArt(game: g, short: true, heart: true, radius: 16, titleSize: 12.5),
                          ),
                        );
                      },
                      childCount: games.length,
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(_kPad, 16, _kPad, 24),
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
    );
  }
}

/// Hamburger, logo, wallet pill, bell. In light mode the header sits on a dark navy panel so the logo artwork (made for a dark page) blends in.
class _Header extends StatelessWidget {
  const _Header({required this.onDeposit});
  final VoidCallback onDeposit;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final top = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: p.dark ? null : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF000F45), Color(0xFF0A2287)]),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: SizedBox(
          height: 84,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              BwTap(onTap: () => showSettingsSheet(context), child: const SizedBox(width: 36, height: 48, child: Center(child: _Burger()))),
              const SizedBox(width: 4),
              Expanded(child: Align(alignment: Alignment.centerLeft, child: const BwLogo(width: 80, float: true))),
              ListenableBuilder(listenable: auth, builder: (context, _) => auth.signedIn ? BalancePill(onPlus: onDeposit) : const _DemoPill()),
              const SizedBox(width: 8),
              Container(width: 1, height: 42, color: Colors.white.withValues(alpha: .18)),
              BwTap(
                onTap: () => showToast(context, context.tr('No new notifications', 'নতুন কোনো নোটিফিকেশন নেই')),
                child: SizedBox(
                  width: 44,
                  height: 48,
                  child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                    const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 34),
                    Positioned(
                      top: 3,
                      right: 2,
                      child: Container(
                        width: 17,
                        height: 17,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(color: Color(0xFFE5251B), shape: BoxShape.circle),
                        child: const Text('3', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, height: 1)),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// What a guest sees where a player's wallet would be: the free play coins and a DEMO tag.
class _DemoPill extends StatelessWidget {
  const _DemoPill();
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: playWallet,
      builder: (context, _) => BwTap(
        key: const ValueKey('demo_pill'),
        onTap: () => showToast(context, context.tr('Demo mode: play coins are free and have no real value. Sign in to open your account.', 'ডেমো মোড: প্লে কয়েন ফ্রি, আসল মূল্য নেই। নিজের অ্যাকাউন্টে ঢুকতে সাইন ইন করুন।')),
        child: Container(
          height: 36,
          padding: const EdgeInsets.fromLTRB(6, 0, 10, 0),
          decoration: BoxDecoration(color: const Color(0xFF000B3A), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFF3A74FF), width: 1.4)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Coin(size: 24),
            const SizedBox(width: 6),
            Text(groupInt(playWallet.coins), style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600)),
            const SizedBox(width: 8),
            Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFFFC21A), borderRadius: BorderRadius.circular(6)), child: const Text('DEMO', style: TextStyle(color: Color(0xFF1A1200), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .4))),
          ]),
        ),
      ),
    );
  }
}

class _Burger extends StatelessWidget {
  const _Burger();
  @override
  Widget build(BuildContext context) {
    Widget bar() => Container(
          width: 28,
          height: 4,
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF04D), Color(0xFFFFB800)]),
            borderRadius: BorderRadius.circular(2),
            boxShadow: const [BoxShadow(color: Color(0x66FFC800), blurRadius: 4)],
          ),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [bar(), const SizedBox(height: 6), bar(), const SizedBox(height: 6), bar()]);
  }
}

/// The hero artwork (title, phoenix, 777 reel) is one picture; only the "Play Now" button is live.
class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.onPlay});
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 900 / 294,
      child: LayoutBuilder(builder: (context, box) {
        final s = box.maxWidth / 900;
        return Stack(children: [
          Positioned.fill(child: Shine(delay: .1, child: Image.asset('assets/bw/banner.png', fit: BoxFit.fill, filterQuality: FilterQuality.medium, semanticLabel: 'Play Big, Win Bigger'))),
          Positioned(
            left: 96 * s,
            top: 176 * s,
            width: 310 * s,
            height: 96 * s,
            child: Semantics(
              button: true,
              label: context.tr('Play Now', 'খেলুন'),
              child: BwTap(onTap: onPlay, child: const SizedBox.expand()),
            ),
          ),
        ]);
      }),
    );
  }
}

/// Ornate JACKPOT picture with three live counters laid over it. The numbers are simulated and creep upwards.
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
    return AspectRatio(
      aspectRatio: 900 / 224,
      child: LayoutBuilder(builder: (context, box) {
        final s = box.maxWidth / 900;
        // Boxes in the 900 x 224 picture, slightly larger than the printed ones so they fully cover the printed numbers.
        Widget tier(String label, double value, Rect r, Color labelColor, List<Color> colors, double numSize) => Positioned(
              left: r.left * s,
              top: r.top * s,
              width: r.width * s,
              height: r.height * s,
              child: _Tier(label: label, value: value, labelColor: labelColor, colors: colors, numSize: numSize),
            );
        return Stack(children: [
          Positioned.fill(child: Shine(delay: .55, child: Image.asset('assets/bw/jackpot.png', fit: BoxFit.fill, filterQuality: FilterQuality.medium, semanticLabel: 'Jackpot'))),
          tier('MINI', _mini, const Rect.fromLTWH(61, 105, 232, 104), const Color(0xFFD7F53A), const [Color(0xFF14B02B), Color(0xFF06681A)], 17),
          tier('GRAND', _grand, const Rect.fromLTWH(314, 103, 284, 108), const Color(0xFFFFC21A), const [Color(0xFFE82424), Color(0xFF8A0808)], 19),
          tier('MAJOR', _major, const Rect.fromLTWH(621, 105, 232, 104), const Color(0xFFFFD25A), const [Color(0xFF1F63F0), Color(0xFF0A2A9E)], 17),
        ]);
      }),
    );
  }
}

class _Tier extends StatelessWidget {
  const _Tier({required this.label, required this.value, required this.labelColor, required this.colors, required this.numSize});
  final String label;
  final double value;
  final Color labelColor;
  final List<Color> colors;
  final double numSize;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: .55), width: 1.2),
        boxShadow: [BoxShadow(color: colors.first.withValues(alpha: .6), blurRadius: 8)],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: TextStyle(color: labelColor, fontSize: numSize * .82, fontWeight: FontWeight.w800, height: 1.15)),
            Text(money(value), style: TextStyle(color: Colors.white, fontSize: numSize, fontWeight: FontWeight.w600, height: 1.15, fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
        ),
      ),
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
    final (label, asset) = switch (cat) {
      HomeCat.popular => (context.tr('Popular', 'জনপ্রিয়'), 'popular'),
      HomeCat.favorites => (context.tr('Favorites', 'ফেভারিট'), 'favorites'),
      HomeCat.slots => (context.tr('Slots', 'স্লটস'), 'slots'),
      HomeCat.live => (context.tr('Live', 'লাইভ'), 'live'),
      HomeCat.fishing => (context.tr('Fishing', 'ফিশিং'), 'fishing'),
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
            border: Border.all(color: selected ? p.gold : p.tileBorder, width: selected ? 2 : 1.2),
            boxShadow: [BoxShadow(color: selected ? p.gold.withValues(alpha: .6) : p.tileBorder.withValues(alpha: p.dark ? .35 : .15), blurRadius: selected ? 14 : 8)],
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              height: 40,
              child: Floaty(amplitude: selected ? 3.2 : 2, phase: cat.index * .21, tilt: selected ? .06 : .03, period: const Duration(milliseconds: 2600), child: Image.asset('assets/bw/cat_$asset.png', fit: BoxFit.contain, excludeFromSemantics: true)),
            ),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}
