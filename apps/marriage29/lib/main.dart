import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';
import 'package:olimpin_marriage29/olimpin_marriage29.dart';

void main() => runOlimpinGame(marriage29Spec);

const marriage29Spec = GameAppSpec(
  id: 'marriage29',
  title: 'Marriage 29',
  titleBn: 'ম্যারেজ ২৯',
  tagline: 'The classic 29 card game against the computer. Free and offline.',
  taglineBn: 'কম্পিউটারের বিপক্ষে ক্লাসিক ২৯ কার্ড খেলা। ফ্রি ও অফলাইন।',
  heroId: 'i_marriage29',
  accent: Color(0xFFEC4899),
  builder: _play,
);

Widget _play(BuildContext context) => const Marriage29GameScreen();
