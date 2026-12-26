import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';

import '../data/games.dart';
import '../state.dart';
import '../widgets/app_icon_tile.dart';
import '../games/game_registry.dart';

/// Opens [g] above the bottom bar: first its splash window (as in the single-game apps), then the game.
void openGame(BuildContext context, Game g) {
  Navigator.of(context, rootNavigator: true).push(gameLaunchRoute(
    heroId: 'i_${g.id}',
    title: g.name,
    titleBn: g.nameBn,
    accent: g.colors.first,
    builder: (_) => playScreenFor(g),
  ));
}

enum GamesFilter { all, board, sports, arcade }

/// All games: filter chips, a search box and the two grids ("All" + "Fishing Games"). Pushed on top of Home, so the bottom bar stays.
class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key});
  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  GamesFilter _filter = GamesFilter.all;
  bool _searching = false;
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _match(Game g) => switch (_filter) {
        GamesFilter.all => true,
        GamesFilter.board => g.tags.contains(GameTag.board),
        GamesFilter.sports => g.tags.contains(GameTag.sports),
        GamesFilter.arcade => g.tags.contains(GameTag.arcade),
      };

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final q = _query.text.trim().toLowerCase();
    final searching = _searching && q.isNotEmpty;

    final main = searching ? kGames.where((g) => g.name.toLowerCase().contains(q)).toList() : kGames.where(_match).toList();
    final empty = main.isEmpty;

    final chips = <(GamesFilter, String)>[
      (GamesFilter.all, context.tr('All', 'সব')),
      (GamesFilter.board, context.tr('Board & Cards', 'বোর্ড ও কার্ড')),
      (GamesFilter.sports, context.tr('Sports', 'স্পোর্টস')),
      (GamesFilter.arcade, context.tr('Arcade', 'আর্কেড')),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BwBackground(
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            _searching
                ? SizedBox(
                    height: 56,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(children: [
                        BwTap(onTap: () => setState(() { _searching = false; _query.clear(); }), child: SizedBox(width: 40, height: 48, child: Icon(Icons.arrow_back_rounded, color: p.text, size: 26))),
                        Expanded(
                          child: TextField(
                            controller: _query,
                            autofocus: true,
                            onChanged: (_) => setState(() {}),
                            style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w500),
                            decoration: InputDecoration(
                              hintText: context.tr('Search games', 'গেম খুঁজুন'),
                              hintStyle: TextStyle(color: p.textDim),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        if (_query.text.isNotEmpty) BwTap(onTap: () => setState(_query.clear), child: SizedBox(width: 40, height: 48, child: Icon(Icons.close_rounded, color: p.textDim))),
                      ]),
                    ),
                  )
                : BwPageHeader(
                    title: context.tr('Games', 'গেমস'),
                    onBack: () => Navigator.of(context).maybePop(),
                    trailing: BwTap(onTap: () => setState(() => _searching = true), child: SizedBox(width: 40, height: 40, child: Icon(Icons.search_rounded, color: p.text, size: 22))),
                  ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                key: const ValueKey('filter_chips'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                itemCount: chips.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final (f, label) = chips[i];
                  return _FilterChip(label: label, selected: f == _filter, onTap: () => setState(() => _filter = f));
                },
              ),
            ),
            Expanded(
              child: empty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          searching ? context.tr('No games found', 'কোনো গেম পাওয়া যায়নি') : context.tr('Coming soon', 'শীঘ্রই আসছে'),
                          style: TextStyle(color: p.textDim, fontSize: 15, fontWeight: FontWeight.w500),
                        ),
                      ),
                    )
                  : CustomScrollView(slivers: [
                      const SliverToBoxAdapter(child: SizedBox(height: 10)),
                      _grid(main),
                      const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _grid(List<Game> games) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 16, crossAxisSpacing: 14, childAspectRatio: .78),
        delegate: SliverChildBuilderDelegate(
          (context, i) {
            final g = games[i];
            return BwTap(
              key: ValueKey('game_${g.id}'),
              onTap: () => openGame(context, g),
              onLongPress: () {
                toggleFavorite(g.id);
                showToast(context, favorites.value.contains(g.id) ? context.tr('Added to Favorites', 'ফেভারিটে যোগ হয়েছে') : context.tr('Removed from Favorites', 'ফেভারিট থেকে সরানো হয়েছে'));
              },
              scale: .9,
              child: AppIconTile(game: g, short: false, labelSize: 12),
            );
          },
          childCount: games.length,
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return BwTap(
      onTap: onTap,
      child: Glass(
        radius: 20,
        tint: selected ? const Color(0xFFFFC21A) : Colors.white,
        strength: selected ? 2.0 : .8,
        glow: selected ? const Color(0xFFFFC21A) : null,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Center(child: Text(label, style: TextStyle(color: selected ? const Color(0xFF2A1B00) : p.text, fontSize: 14, fontWeight: FontWeight.w700))),
      ),
    );
  }
}
