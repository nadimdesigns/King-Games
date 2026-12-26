import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';
import 'package:olimpin_cricket/olimpin_cricket.dart';

void main() => runOlimpinGame(cricketSpec);

const cricketSpec = GameAppSpec(
  id: 'cricket',
  title: 'Indoor Cricket',
  titleBn: 'ইনডোর ক্রিকেট',
  tagline: 'Time your shots and chase the target in 12 balls. Free and offline.',
  taglineBn: 'টাইমিং মিলিয়ে ১২ বলে টার্গেট তাড়া করুন। ফ্রি ও অফলাইন।',
  heroId: 'i_cricket',
  accent: Color(0xFF38BDF8),
  builder: _play,
);

Widget _play(BuildContext context) => const CricketGameScreen();
