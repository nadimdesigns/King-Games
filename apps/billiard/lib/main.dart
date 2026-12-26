import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';
import 'package:olimpin_billiard/olimpin_billiard.dart';

void main() => runOlimpinGame(billiardSpec);

const billiardSpec = GameAppSpec(
  id: 'billiard',
  title: 'Billiard',
  titleBn: 'বিলিয়ার্ড',
  tagline: 'Pot all 9 balls in 15 shots. Free and offline.',
  taglineBn: '১৫ শটে ৯টি বল পকেটে ফেলুন। ফ্রি ও অফলাইন।',
  heroId: 'i_billiard',
  accent: Color(0xFF10B981),
  builder: _play,
);

Widget _play(BuildContext context) => const BilliardGameScreen();
