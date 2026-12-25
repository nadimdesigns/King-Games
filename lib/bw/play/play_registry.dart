import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import 'fishing_game.dart';
import 'roulette_game.dart';
import 'slot_game.dart';
import 'super_ace_game.dart';
import 'video_poker.dart';

/// The playable (free, play-coin) game behind each catalogue entry.
Widget playScreenFor(Game g) {
  if (g.id == 'super_ace') return SuperAceScreen(game: g);
  if (g.id == 'roulette') return const RouletteGameScreen();
  if (g.id == 'poker') return const VideoPokerScreen();
  if (g.tags.contains(GameTag.fishing)) return FishingGameScreen(game: g);
  return SlotGameScreen(game: g);
}
