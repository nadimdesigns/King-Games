import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';
import 'package:olimpin_archery/olimpin_archery.dart';

void main() => runOlimpinGame(archerySpec);

const archerySpec = GameAppSpec(
  id: 'archery',
  title: 'Archery',
  titleBn: 'তীরন্দাজি',
  tagline: 'Hold to steady your aim, release to shoot. Beat the wind. Free and offline.',
  taglineBn: 'ধরে রাখুন, ছাড়লে তীর ছোটে। বাতাসকে হারান। ফ্রি ও অফলাইন।',
  heroId: 'i_archery',
  accent: Color(0xFFFACC15),
  builder: _play,
);

Widget _play(BuildContext context) => const ArcheryGameScreen();
