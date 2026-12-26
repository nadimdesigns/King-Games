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
import '../widgets/tap.dart';
import '../updates/patch_service.dart';
import 'games_screen.dart';
import 'guest_bar.dart';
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
              backgroundColor: const Color(0xFF1A0D10),
              onRefresh: _checkForUpdate,
              child: CustomScrollView(slivers: [
              SliverToBoxAdapter(child: _Header(onDeposit: () => showAmountSheet(context, TxType.deposit))),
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
              SliverToBoxAdapter(
                child: ListenableBuilder(
                  listenable: auth,
                  builder: (context, _) => auth.signedIn ? Padding(padding: const EdgeInsets.only(bottom: 110), child: Center(child: PatchLabel(color: p.textDim))) : const SizedBox(height: 0),
                ),
              ),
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
        gradient: p.dark ? null : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A0E11), Color(0xFF5A1F22)]),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: SizedBox(
          height: 74, // was 84: the gap above the menu / coin pill / bell is 10 px smaller, the space below is unchanged
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Row(children: [
              BwTap(onTap: () => showSettingsSheet(context), child: const SizedBox(width: 36, height: 48, child: Center(child: _Burger()))),
              const SizedBox(width: 4),
              const SizedBox(width: 8),
              Expanded(child: Align(alignment: Alignment.centerLeft, child: ListenableBuilder(listenable: auth, builder: (context, _) => auth.signedIn ? BalancePill(onPlus: onDeposit) : const _DemoPill()))),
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

/// What a guest sees where a player's wallet would be: a FREE PLAY tag (all the games are free).
class _DemoPill extends StatelessWidget {
  const _DemoPill();
  @override
  Widget build(BuildContext context) {
    return BwTap(
      key: const ValueKey('demo_pill'),
      onTap: () => showToast(context, context.tr('Every game is free to play. Sign in to save your account.', 'সব গেম ফ্রি খেলা যায়। অ্যাকাউন্ট সেভ করতে সাইন ইন করুন।')),
      child: Container(
        height: 36,
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
        decoration: BoxDecoration(color: const Color(0xFF1A0B0D), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE3B04B), width: 1.4)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.sports_esports_rounded, color: Color(0xFFFFC21A), size: 20),
          const SizedBox(width: 6),
          Text(context.tr('Free play', 'ফ্রি প্লে'), style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600)),
        ]),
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

class _CatTile extends StatelessWidget {
  const _CatTile({required this.cat, required this.selected, required this.onTap});
  final HomeCat cat;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final (label, icon) = switch (cat) {
      HomeCat.popular => (context.tr('Popular', 'জনপ্রিয়'), Icons.local_fire_department_rounded),
      HomeCat.favorites => (context.tr('Favorites', 'ফেভারিট'), Icons.favorite_rounded),
      HomeCat.board => (context.tr('Board', 'বোর্ড'), Icons.grid_view_rounded),
      HomeCat.sports => (context.tr('Sports', 'স্পোর্টস'), Icons.sports_soccer_rounded),
      HomeCat.arcade => (context.tr('Arcade', 'আর্কেড'), Icons.speed_rounded),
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
              child: Floaty(amplitude: selected ? 3.2 : 2, phase: cat.index * .21, tilt: selected ? .06 : .03, period: const Duration(milliseconds: 2600), child: Icon(icon, color: selected ? const Color(0xFFFFC21A) : Colors.white, size: 34)),
            ),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}
