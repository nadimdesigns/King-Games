import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/art.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/news_ticker.dart';
import '../widgets/premium.dart';
import '../widgets/tap.dart';
import '../updates/patch_service.dart';
import 'games_screen.dart';
import 'patch_label.dart';
import 'sheets.dart';

enum HomeCat { popular, favorites, board, sports, arcade }

const double _kPad = 10; // the design runs nearly edge to edge

/// The casino lobby: header, category tiles, game grid.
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
          case HomeCat.board:
            return g.tags.contains(GameTag.board);
          case HomeCat.sports:
            return g.tags.contains(GameTag.sports);
          case HomeCat.arcade:
            return g.tags.contains(GameTag.arcade);
        }
      }).toList();

  /// Pull down on Home: fetch the newest Shorebird patch now. It runs after the app is closed completely and opened again.
  Future<void> _checkForUpdate() async {
    final r = await patchService.checkAndDownload();
    if (!mounted) return;
    if (r.check == PatchCheck.downloaded) {
      await _showRestartDialog(r.next);
      return;
    }
    final String msg;
    switch (r.check) {
      case PatchCheck.upToDate:
        msg = r.current == null
            ? context.tr('You have the latest version.', 'আপনার কাছে সর্বশেষ ভার্সন আছে।')
            : context.tr('You have the latest version (patch ${r.current}).', 'আপনার কাছে সর্বশেষ ভার্সন আছে (প্যাচ ${r.current})।');
      case PatchCheck.unavailable:
        msg = context.tr('Updates only work in the installed release app.', 'আপডেট শুধু ইনস্টল করা রিলিজ অ্যাপে কাজ করে।');
      case PatchCheck.failed:
        msg = context.tr('Could not check for updates. Check your internet and try again.', 'আপডেট দেখা যায়নি। ইন্টারনেট দেখে আবার চেষ্টা করুন।');
      case PatchCheck.downloaded:
        return;
    }
    showToast(context, msg, duration: const Duration(seconds: 3));
  }

  /// A new patch is downloaded: offer to close the app so that opening it again runs the new version.
  Future<void> _showRestartDialog(int? patch) async {
    final p = context.bw;
    final close = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        key: const ValueKey('update_dialog'),
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: p.border)),
        title: Text(context.tr('Update ready', 'আপডেট প্রস্তুত'), style: TextStyle(color: p.text, fontWeight: FontWeight.w800)),
        content: Text(
          patch == null
              ? context.tr('A new update was downloaded. Close the app, then open it again to use the latest version.', 'নতুন আপডেট ডাউনলোড হয়েছে। সর্বশেষ ভার্সন পেতে অ্যাপ বন্ধ করে আবার খুলুন।')
              : context.tr('A new update (patch $patch) was downloaded. Close the app, then open it again to use the latest version.', 'নতুন আপডেট (প্যাচ $patch) ডাউনলোড হয়েছে। সর্বশেষ ভার্সন পেতে অ্যাপ বন্ধ করে আবার খুলুন।'),
          style: TextStyle(color: p.textDim, height: 1.45),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        actions: [
          TextButton(key: const ValueKey('update_later'), onPressed: () => Navigator.of(c).pop(false), child: Text(context.tr('Later', 'পরে'), style: TextStyle(color: p.textDim, fontWeight: FontWeight.w700))),
          SizedBox(
            width: 150,
            child: GradientButton(key: const ValueKey('update_close'), label: context.tr('Close app', 'অ্যাপ বন্ধ করুন'), height: 44, fontSize: 15, onTap: () => Navigator.of(c).pop(true)),
          ),
        ],
      ),
    );
    if (close == true) await closeApp();
  }

  void _allGames() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GamesScreen()));

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BwBackground(
        child: Column(children: [
          const NewsTicker(),
          Expanded(
            // The ticker already covers the status bar, so the page below starts at the top of its own area.
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: ValueListenableBuilder<Set<String>>(
          valueListenable: favorites,
          builder: (context, favs, _) {
            final games = _games(favs);
            return RefreshIndicator(
              key: const ValueKey('home_refresh'),
              color: const Color(0xFFE3A01A),
              backgroundColor: const Color(0xFF0A1226),
              onRefresh: _checkForUpdate,
              child: CustomScrollView(slivers: [
              SliverToBoxAdapter(child: const _Header()),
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
              SliverToBoxAdapter(child: _SectionTitle(cat: _cat, count: games.length)),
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
                  padding: const EdgeInsets.fromLTRB(_kPad, 8, _kPad, 0),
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
                            child: GameArt(game: g, short: true, heart: true, radius: 16, titleSize: 12.5, premium: true, shinePhase: (i * .17) % 1),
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
                    child: SizedBox(
                      height: 50,
                      child: Stack(children: [
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(25),
                              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF22366A), Color(0xFF0E1A3A)]),
                              boxShadow: [BoxShadow(color: p.gold.withValues(alpha: .25), blurRadius: 14, offset: const Offset(0, 4))],
                            ),
                          ),
                        ),
                        const Positioned.fill(child: CustomPaint(painter: GoldRim(radius: 25, width: 1.4))),
                        Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(25), child: const ShineSweep(phase: .5))),
                        Center(
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.apps_rounded, color: p.gold, size: 20),
                            const SizedBox(width: 8),
                            Text(context.tr('View all games', 'সব গেম দেখুন'), style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w800, letterSpacing: .3)),
                            const SizedBox(width: 6),
                            Icon(Icons.chevron_right_rounded, color: p.gold, size: 22),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.only(bottom: 24), child: Center(child: PatchLabel(color: p.textDim)))),
            ]),
            );
          },
        ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Hamburger, player pill, trophy. In light mode the header sits on a dark navy panel so the white and gold controls stay readable.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final top = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: p.dark ? null : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0A1226), Color(0xFF1B2D5A)]),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: SizedBox(
          height: 74, // was 84: the gap above the menu / player pill / trophy is 10 px smaller, the space below is unchanged
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Row(children: [
              BwTap(onTap: () => showSettingsSheet(context), child: const SizedBox(width: 36, height: 48, child: Center(child: _Burger()))),
              const SizedBox(width: 4),
              const SizedBox(width: 8),
              const Expanded(child: Align(alignment: Alignment.centerLeft, child: _PlayerPill())),
              const SizedBox(width: 8),
              Container(width: 1, height: 42, color: Colors.white.withValues(alpha: .18)),
              BwTap(
                key: const ValueKey('home_profile'),
                onTap: () => currentTab.value = 2,
                child: SizedBox(
                  width: 46,
                  height: 48,
                  child: Center(
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2C4486), Color(0xFF0E1A3A)]),
                        border: Border.all(color: const Color(0xFFE3B04B), width: 1.5),
                        boxShadow: [BoxShadow(color: const Color(0xFFFFC21A).withValues(alpha: .3), blurRadius: 8)],
                      ),
                      child: const Icon(Icons.person_rounded, color: Color(0xFFFFE08A), size: 21),
                    ),
                  ),
                ),
              ),
              BwTap(
                key: const ValueKey('home_scores'),
                onTap: () => currentTab.value = 1,
                child: const SizedBox(width: 44, height: 48, child: Icon(Icons.emoji_events_rounded, color: Color(0xFFFFC21A), size: 32)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The player's name in the header; tap it to open the Profile tab.
class _PlayerPill extends StatelessWidget {
  const _PlayerPill();
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: profile,
      builder: (context, _) => BwTap(
        key: const ValueKey('player_pill'),
        onTap: () => currentTab.value = 2,
        child: Container(
          height: 36,
          constraints: const BoxConstraints(maxWidth: 190),
          padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
          decoration: BoxDecoration(color: const Color(0xFF0A1226), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE3B04B), width: 1.4)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.sports_esports_rounded, color: Color(0xFFFFC21A), size: 20),
            const SizedBox(width: 6),
            Flexible(child: Text(profile.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600))),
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

(String, IconData, Color) _catLook(BuildContext context, HomeCat cat) => switch (cat) {
      HomeCat.popular => (context.tr('Popular', 'জনপ্রিয়'), Icons.local_fire_department_rounded, const Color(0xFFFF7A29)),
      HomeCat.favorites => (context.tr('Favorites', 'ফেভারিট'), Icons.favorite_rounded, const Color(0xFFFF4D79)),
      HomeCat.board => (context.tr('Board', 'বোর্ড'), Icons.grid_view_rounded, const Color(0xFF7C83FF)),
      HomeCat.sports => (context.tr('Sports', 'স্পোর্টস'), Icons.sports_soccer_rounded, const Color(0xFF34D07A)),
      HomeCat.arcade => (context.tr('Arcade', 'আর্কেড'), Icons.speed_rounded, const Color(0xFF2EC9F0)),
    };

/// "Popular  ----------  7 games": a gold title and a fading line.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.cat, required this.count});
  final HomeCat cat;
  final int count;
  @override
  Widget build(BuildContext context) {
    final (label, icon, accent) = _catLook(context, cat);
    return Padding(
      padding: const EdgeInsets.fromLTRB(_kPad + 4, 16, _kPad + 4, 2),
      child: Row(children: [
        Icon(icon, size: 18, color: accent),
        const SizedBox(width: 6),
        ShaderMask(blendMode: BlendMode.srcIn, shaderCallback: goldShader, child: Text(label.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1.2))),
        const SizedBox(width: 10),
        Expanded(child: Container(height: 1.4, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xCCFFC21A), Color(0x00FFC21A)])))),
        const SizedBox(width: 10),
        Text(context.tr('$count games', '$countটি গেম'), style: TextStyle(color: context.bw.textDim, fontSize: 11.5, fontWeight: FontWeight.w700)),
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
    final (label, icon, accent) = _catLook(context, cat);
    return BwTap(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: .86,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: selected ? const [Color(0xFF2C4486), Color(0xFF101D45)] : const [Color(0xFF1A2A58), Color(0xFF0A1330)]),
            boxShadow: [
              if (selected) BoxShadow(color: const Color(0xFFFFC21A).withValues(alpha: .55), blurRadius: 18) else BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 8, offset: const Offset(0, 3)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(fit: StackFit.expand, children: [
              if (selected) DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -.5), radius: .9, colors: [accent.withValues(alpha: .28), accent.withValues(alpha: 0)]))),
              CustomPaint(painter: GlossPainter(strength: selected ? .2 : .12, reach: .5)),
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Floaty(amplitude: selected ? 2.6 : 1.4, phase: cat.index * .21, tilt: selected ? .05 : .02, period: const Duration(milliseconds: 2600), child: IconMedallion(icon: icon, accent: accent, size: 44, selected: selected, art: 'cat_${cat.name}')),
                const SizedBox(height: 6),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: selected ? const Color(0xFFFFE08A) : Colors.white, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .2)),
              ]),
              if (selected) Positioned(left: 14, right: 14, bottom: 0, height: 3, child: DecoratedBox(decoration: BoxDecoration(borderRadius: const BorderRadius.vertical(top: Radius.circular(3)), gradient: const LinearGradient(colors: [Color(0x00FFC21A), Color(0xFFFFE08A), Color(0x00FFC21A)])))),
              IgnorePointer(child: CustomPaint(painter: GoldRim(radius: 18, width: selected ? 2 : 1.2, opacity: selected ? 1 : .55, inner: selected))),
            ]),
          ),
        ),
      ),
    );
  }
}
