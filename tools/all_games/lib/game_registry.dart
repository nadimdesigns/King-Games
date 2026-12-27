import 'package:material_ui/material_ui.dart';

import 'package:olimpin_archery/olimpin_archery.dart';
import 'package:olimpin_billiard/olimpin_billiard.dart';
import 'package:olimpin_bounce/olimpin_bounce.dart';
import 'package:olimpin_cards/olimpin_cards.dart';
import 'package:olimpin_carrom/olimpin_carrom.dart';
import 'package:olimpin_chess/olimpin_chess.dart';
import 'package:olimpin_cricket/olimpin_cricket.dart';
import 'package:olimpin_marriage29/olimpin_marriage29.dart';
import 'package:olimpin_moto/olimpin_moto.dart';
import 'package:olimpin_penalty/olimpin_penalty.dart';

/// The ten games, in the order of the King Games lobby.
const List<String> kGameIds = ['carrom', 'chess', 'cricket', 'penalty', 'billiard', 'moto', 'cards', 'marriage29', 'archery', 'bounce'];

/// The playable screen of each game (every game is its own app; this is only for tests that run them all).
Widget playScreenFor(String id) => switch (id) {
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
      _ => throw ArgumentError('No game screen for $id'),
    };
