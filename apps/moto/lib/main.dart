import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';
import 'package:olimpin_moto/olimpin_moto.dart';

void main() => runOlimpinGame(motoSpec);

const motoSpec = GameAppSpec(
  id: 'moto',
  title: 'Moto GP Rush',
  titleBn: 'মোটো জিপি রাশ',
  tagline: 'Ride a first-person 3D bike through traffic. Tilt to steer. Free and offline.',
  taglineBn: 'ট্রাফিকের মধ্যে ফার্স্ট-পারসন ৩ডি বাইক চালান। ফোন কাত করে চালান। ফ্রি ও অফলাইন।',
  heroId: 'i_moto',
  accent: Color(0xFFEF4444),
  builder: _play,
);

Widget _play(BuildContext context) => const MotoEntry();
