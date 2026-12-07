import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/art.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';
import '../widgets/tap.dart';

/// There is no game provider behind this demo, so "launching" a game just says so.
void openGame(BuildContext context, Game g) {
  showDialog<void>(
    context: context,
    builder: (ctx) {
      final p = ctx.bw;
      return AlertDialog(
        contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 120, height: 120, child: GameArt(game: g, radius: 20, titleSize: 12)),
          const SizedBox(height: 16),
          Text(g.name, style: TextStyle(color: p.text, fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            ctx.tr('This is a demo build. No game provider is connected yet.', 'এটি একটি ডেমো বিল্ড। এখনো কোনো গেম প্রোভাইডার যুক্ত নেই।'),
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textDim, fontSize: 13),
          ),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text('OK', style: TextStyle(color: p.dark ? p.gold : p.secondaryBorder, fontWeight: FontWeight.w700)))],
      );
    },
  );
}

enum GamesFilter { all, casino, sports, slots }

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
        GamesFilter.casino => g.tags.contains(GameTag.casino),
        GamesFilter.slots => g.tags.contains(GameTag.slots),
        GamesFilter.sports => false, // no sportsbook in the demo catalogue
      };

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final q = _query.text.trim().toLowerCase();
    final searching = _searching && q.isNotEmpty;

    List<Game> main, fishing;
    if (searching) {
      main = kGames.where((g) => g.name.toLowerCase().contains(q)).toList();
      fishing = const [];
    } else {
      main = [for (final id in kGamesGridOrder) gameById(id)].where(_match).toList();
      fishing = _filter == GamesFilter.all ? [for (final id in kFishingOrder) gameById(id)] : const [];
    }
    final empty = main.isEmpty && fishing.isEmpty;

    final chips = <(GamesFilter, String)>[
      (GamesFilter.all, context.tr('All', 'সব')),
      (GamesFilter.casino, context.tr('Casino', 'ক্যাসিনো')),
      (GamesFilter.sports, context.tr('Sports', 'স্পোর্টস')),
      (GamesFilter.slots, context.tr('Slots', 'স্লটস')),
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
                    trailing: BwTap(onTap: () => setState(() => _searching = true), child: SizedBox(height: 48, child: Icon(Icons.search_rounded, color: p.text, size: 28))),
                  ),
            SizedBox(
              height: 44,
              child: ListView.separated(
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
                      if (fishing.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
                            child: Text(context.tr('Fishing Games', 'ফিশিং গেমস'), style: TextStyle(color: p.text, fontSize: 17, fontWeight: FontWeight.w700)),
                          ),
                        ),
                        _grid(fishing),
                      ],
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
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.3),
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
              child: DecoratedBox(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), boxShadow: [BoxShadow(color: context.bw.shadow, blurRadius: 14, offset: const Offset(0, 6))]),
                child: GameArt(game: g, radius: 18, titleSize: 13, heart: true),
              ),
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          gradient: selected ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p.chipActive) : null,
          color: selected ? null : p.chipIdle,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? Colors.white.withValues(alpha: .35) : p.border),
        ),
        child: Text(label, style: TextStyle(color: selected ? Colors.white : p.chipIdleText, fontSize: 14, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
