import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import 'archery_game.dart';
import 'package:olimpin_billiard/olimpin_billiard.dart';
import 'bounce_game.dart';
import 'cards_game.dart';
import 'package:olimpin_carrom/olimpin_carrom.dart';
import 'package:olimpin_chess/olimpin_chess.dart';
import 'cricket_game.dart';
import 'marriage29_game.dart';
import 'moto3d_screen.dart';
import 'package:olimpin_penalty/olimpin_penalty.dart';

/// The playable screen behind each catalogue entry.
Widget playScreenFor(Game g) => switch (g.id) {
      'carrom' => const CarromGameScreen(),
      'chess' => const ChessGameScreen(),
      'cricket' => const CricketGameScreen(),
      'penalty' => const PenaltyGameScreen(),
      'billiard' => const BilliardGameScreen(),
      'moto' => const MotoEntry(),
      'cards' => const CardsGameScreen(),
      'marriage29' => const Marriage29GameScreen(),
      'archery' => const ArcheryGameScreen(),
      'bounce' => const BounceGameScreen(),
      _ => throw ArgumentError('No game screen for ${g.id}'),
    };
