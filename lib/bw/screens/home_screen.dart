import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../games/illustrate.dart' show IllustrationView;
import '../i18n.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/app_icon_tile.dart';
import '../widgets/glass.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/promo_banners.dart';
import '../widgets/premium.dart';
import '../widgets/tap.dart';
import '../updates/patch_service.dart';
import 'games_screen.dart';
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

  /// The icons, sized so that three rows fill the space they are given exactly (smaller phones get smaller icons).
  Widget _iconGrid(List<Game> games, BwPalette p) {
    if (games.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 0),
          child: Text(
            context.tr('No favourites yet. Long-press any game to add it here.', 'এখনো কোনো ফেভারিট নেই। যেকোনো গেমে চেপে ধরে যোগ করুন।'),
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textDim, fontSize: 13.5, height: 1.5),
          ),
        ),
      );
    }
    return LayoutBuilder(builder: (context, box) {
      const gap = 14.0, vgap = 10.0, label = 24.0;
      final rows = math.max(3, (games.length / 3).ceil());
      final fitW = (box.maxWidth - 2 * (_kPad + 10) - 2 * gap) / 3;
      final fitH = (box.maxHeight - (rows - 1) * vgap - 6) / rows - label;
      final cw = math.min(fitW, fitH);
      final side = (box.maxWidth - 3 * cw - 2 * gap) / 2;
      // a tall phone has spare height: spread it between the rows (a little) and above the first row (the rest)
      final spare = math.max(0.0, box.maxHeight - 6 - rows * (cw + label) - (rows - 1) * vgap);
      final rowGap = vgap + math.min(spare / (rows - 1) * .6, 30);
      final top = 6 + math.max(0.0, spare - (rowGap - vgap) * (rows - 1)) / 2;
      return GridView.builder(
        physics: rows > 3 ? const ClampingScrollPhysics() : const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(side, top, side, 0),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: rowGap, crossAxisSpacing: gap, childAspectRatio: cw / (cw + label)),
        itemCount: games.length,
        itemBuilder: (context, i) {
          final g = games[i];
          return Reveal(
            key: ValueKey('${_cat.name}_${g.id}'),
            index: i % 3 + i ~/ 3,
            step: 80,
            child: BwTap(
              key: ValueKey('game_${g.id}'),
              scale: .9,
              onTap: () => openGame(context, g),
              onLongPress: () {
                toggleFavorite(g.id);
                showToast(context, favorites.value.contains(g.id) ? context.tr('Added to Favorites', 'ফেভারিটে যোগ হয়েছে') : context.tr('Removed from Favorites', 'ফেভারিট থেকে সরানো হয়েছে'));
              },
              child: AppIconTile(game: g),
            ),
          );
        },
      );
    });
  }

  void _allGames() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GamesScreen()));

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final statusBar = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BwBackground(
        child: Column(children: [
          Expanded(
            // The header below carries the status-bar space itself, so the page starts at the top of its own area.
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: ValueListenableBuilder<Set<String>>(
          valueListenable: favorites,
          builder: (context, favs, _) {
            final games = _games(favs);
            // The page is exactly as tall as the screen: header, categories, three rows of icons and the button are sized to fill it,
            // so there is nothing to scroll. (Pulling down still works: that is how the app checks for an update.)
            return LayoutBuilder(builder: (context, box) {
              final bottom = math.max(MediaQuery.viewPaddingOf(context).bottom, 10.0);
              return RefreshIndicator(
                key: const ValueKey('home_refresh'),
                color: const Color(0xFFE3A01A),
                backgroundColor: const Color(0xFF0A1226),
                onRefresh: _checkForUpdate,
                child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: box.maxHeight,
                      child: Column(children: [
                        Padding(padding: EdgeInsets.only(top: statusBar), child: const _Header()),
                        const Padding(padding: EdgeInsets.symmetric(horizontal: _kPad), child: PromoBanners()),
                        SizedBox(
                          height: 52,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(_kPad, 6, _kPad, 6),
                            child: Row(children: [
                              for (final c in HomeCat.values)
                                Padding(
                                  padding: EdgeInsets.only(right: c == HomeCat.values.last ? 0 : 8),
                                  child: Reveal(index: 2 + c.index, step: 60, child: _CatPill(cat: c, selected: c == _cat, onTap: () => setState(() => _cat = c))),
                                ),
                            ]),
                          ),
                        ),
                        _SectionTitle(cat: _cat, count: games.length),
                        Expanded(child: _iconGrid(games, p)),
                        Padding(
                          padding: EdgeInsets.fromLTRB(_kPad, 6, _kPad, bottom + 8),
                          child: BwTap(
                            onTap: _allGames,
                            child: Glass(
                              radius: 26,
                              strength: 1.1,
                              child: SizedBox(
                                height: 52,
                                child: Center(
                                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                                    Icon(Icons.apps_rounded, color: p.dark ? const Color(0xFFFFD25A) : p.goldText, size: 20),
                                    const SizedBox(width: 8),
                                    Text(context.tr('View all games', 'সব গেম দেখুন'), style: TextStyle(color: p.text, fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: .2)),
                                    const SizedBox(width: 6),
                                    Icon(Icons.chevron_right_rounded, color: p.text.withValues(alpha: .8), size: 22),
                                  ]),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ]),
              );
            });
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
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: SizedBox(
        height: 74,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Row(children: [
            BwTap(onTap: () => showSettingsSheet(context), child: const Glass(radius: 21, child: SizedBox(width: 42, height: 42, child: Center(child: _Burger())))),
            const SizedBox(width: 10),
            const Expanded(child: Align(alignment: Alignment.centerLeft, child: _PlayerPill())),
            const SizedBox(width: 8),
            BwTap(
              key: const ValueKey('home_profile'),
              onTap: () => currentTab.value = 2,
              child: Glass(radius: 21, child: SizedBox(width: 42, height: 42, child: Icon(Icons.person_rounded, color: p.text, size: 23))),
            ),
            const SizedBox(width: 8),
            BwTap(
              key: const ValueKey('home_scores'),
              onTap: () => currentTab.value = 1,
              child: const Glass(radius: 21, tint: Color(0xFFFFD25A), strength: 1.1, child: SizedBox(width: 42, height: 42, child: Icon(Icons.emoji_events_rounded, color: Color(0xFFFFE27A), size: 24))),
            ),
          ]),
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 190),
          child: Glass(
            radius: 21,
            padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
            child: SizedBox(
              height: 42,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.sports_esports_rounded, color: Color(0xFFFFD25A), size: 20),
                const SizedBox(width: 7),
                Flexible(child: Text(profile.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: context.bw.text, fontSize: 14, fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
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
          width: 20,
          height: 3,
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFFFFF), Color(0xFFFFE27A)]),
            borderRadius: BorderRadius.circular(2),
            boxShadow: const [BoxShadow(color: Color(0x66FFC800), blurRadius: 4)],
          ),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [bar(), const SizedBox(height: 4.5), bar(), const SizedBox(height: 4.5), bar()]);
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

/// A category as a glass pill: a small 3D picture and the name. The chosen one is gold.
class _CatPill extends StatelessWidget {
  const _CatPill({required this.cat, required this.selected, required this.onTap});
  final HomeCat cat;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, icon, accent) = _catLook(context, cat);
    return Builder(
      builder: (context) => BwTap(
        onTap: () {
          onTap();
          Scrollable.ensureVisible(context, alignment: .5, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        },
        child: Glass(
          radius: 22,
          tint: selected ? const Color(0xFFFFC21A) : Colors.white,
          strength: selected ? 2.0 : .8,
          glow: selected ? const Color(0xFFFFC21A) : null,
          padding: const EdgeInsets.fromLTRB(7, 0, 14, 0),
          child: SizedBox(
            height: 40,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                width: 30,
                height: 30,
                child: Floaty(amplitude: selected ? 1.8 : 1, phase: cat.index * .21, tilt: selected ? .05 : .02, period: const Duration(milliseconds: 2600), child: IllustrationView('cat_${cat.name}', fallback: Icon(icon, size: 20, color: accent))),
              ),
              const SizedBox(width: 6),
              Text(label, maxLines: 1, style: TextStyle(color: selected ? const Color(0xFF2A1B00) : context.bw.text, fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: .2)),
            ]),
          ),
        ),
      ),
    );
  }
}
