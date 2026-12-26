import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';
import 'package:olimpin_cards/olimpin_cards.dart';

void main() => runOlimpinGame(cardsSpec);

const cardsSpec = GameAppSpec(
  id: 'cards',
  title: 'Crazy Eights',
  titleBn: 'ক্রেজি এইটস',
  tagline: 'Match the suit or number and empty your hand first. Free and offline.',
  taglineBn: 'একই সুট বা নম্বর মিলিয়ে আগে হাত খালি করুন। ফ্রি ও অফলাইন।',
  heroId: 'i_cards',
  accent: Color(0xFF8B5CF6),
  builder: _play,
);

Widget _play(BuildContext context) => const CardsGameScreen();
