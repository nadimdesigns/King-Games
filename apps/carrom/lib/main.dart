import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';
import 'package:olimpin_carrom/olimpin_carrom.dart';

void main() => runOlimpinGame(carromSpec);

const carromSpec = GameAppSpec(
  id: 'carrom',
  title: 'Carrom',
  titleBn: 'ক্যারম',
  tagline: 'Flick the striker and pocket the coins. Free and offline.',
  taglineBn: 'স্ট্রাইকার ছুঁড়ে গুটি পকেটে ফেলুন। ফ্রি ও অফলাইন।',
  heroId: 'i_carrom',
  accent: Color(0xFFF59E0B),
  builder: _play,
);

Widget _play(BuildContext context) => const CarromGameScreen();
