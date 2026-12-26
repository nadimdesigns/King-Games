import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';
import 'package:olimpin_penalty/olimpin_penalty.dart';

void main() => runOlimpinGame(penaltySpec);

const penaltySpec = GameAppSpec(
  id: 'penalty',
  title: 'Penalty Kicks',
  titleBn: 'পেনাল্টি কিক',
  tagline: 'Take penalty kicks and beat the keeper. Free and offline.',
  taglineBn: 'পেনাল্টি কিক নিয়ে গোলকিপারকে হারান। ফ্রি ও অফলাইন।',
  heroId: 'i_penalty',
  accent: Color(0xFF22C55E),
  builder: _play,
);

Widget _play(BuildContext context) => const PenaltyGameScreen();
