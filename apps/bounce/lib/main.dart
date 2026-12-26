import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';
import 'package:olimpin_bounce/olimpin_bounce.dart';

void main() => runOlimpinGame(bounceSpec);

const bounceSpec = GameAppSpec(
  id: 'bounce',
  title: 'Bounce Ball',
  titleBn: 'বাউন্স বল',
  tagline: 'Steer the ball, keep bouncing up and don\'t fall. Free and offline.',
  taglineBn: 'বল চালান, উপরে লাফাতে থাকুন, পড়বেন না। ফ্রি ও অফলাইন।',
  heroId: 'i_bounce',
  accent: Color(0xFFFB7185),
  builder: _play,
);

Widget _play(BuildContext context) => const BounceGameScreen();
