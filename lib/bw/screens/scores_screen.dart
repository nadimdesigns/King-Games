import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../games/play_kit.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/art.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';
import '../widgets/tap.dart';
import 'games_screen.dart';

/// Your best score in every game. Tap a row to play it again and beat the record.
class ScoresScreen extends StatelessWidget {
  const ScoresScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BwBackground(
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([BestScores.notifier, profile]),
            builder: (context, _) {
              final best = BestScores.notifier.value;
              final records = kGames.where((g) => (best[g.id] ?? 0) > 0).length;
              return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
                BwPageHeader(title: context.tr('My Scores', 'আমার স্কোর'), onBack: () => currentTab.value = 0),
                const SizedBox(height: 4),
                Row(children: [
                  Expanded(child: _Stat(key: const ValueKey('stat_played'), icon: Icons.sports_esports_rounded, value: '${profile.played}', label: context.tr('Games played', 'খেলা হয়েছে'))),
                  const SizedBox(width: 12),
                  Expanded(child: _Stat(key: const ValueKey('stat_records'), icon: Icons.emoji_events_rounded, value: '$records / ${kGames.length}', label: context.tr('Games with a record', 'রেকর্ড আছে'))),
                ]),
                const SizedBox(height: 18),
                for (final g in kGames) ...[
                  BwTap(
                    key: ValueKey('score_${g.id}'),
                    onTap: () => openGame(context, g),
                    scale: .985,
                    child: BwCard(
                      padding: const EdgeInsets.all(10),
                      child: Row(children: [
                        SizedBox(width: 64, height: 64, child: GameArt(game: g, radius: 14, titleSize: 0, short: true, showTitle: false)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(context.tr(g.name, g.nameBn), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontSize: 15.5, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text((best[g.id] ?? 0) > 0 ? context.tr('Best score', 'সেরা স্কোর') : context.tr('Not played yet', 'এখনো খেলা হয়নি'), style: TextStyle(color: p.textDim, fontSize: 12.5)),
                          ]),
                        ),
                        Text('${best[g.id] ?? 0}', key: ValueKey('best_${g.id}'), style: TextStyle(color: p.goldText, fontSize: 22, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 6),
                        Icon(Icons.play_circle_fill_rounded, color: p.dark ? p.gold : p.text, size: 30),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ]);
            },
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({super.key, required this.icon, required this.value, required this.label});
  final IconData icon;
  final String value, label;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return BwCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      child: Column(children: [
        Icon(icon, color: p.goldText, size: 26),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(color: p.text, fontSize: 22, fontWeight: FontWeight.w800))),
        Text(label, textAlign: TextAlign.center, style: TextStyle(color: p.textDim, fontSize: 12, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
