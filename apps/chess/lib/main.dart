import 'package:material_ui/material_ui.dart';
import 'package:olimpin_chess/olimpin_chess.dart';
import 'package:olimpin_core/olimpin_core.dart';

void main() => runOlimpinGame(chessSpec);

const chessSpec = GameAppSpec(
      id: 'chess',
      title: 'Chess',
      titleBn: 'দাবা',
      tagline: 'Classic chess against the computer. Free, offline, no sign-in.',
      taglineBn: 'কম্পিউটারের বিপক্ষে ক্লাসিক দাবা। ফ্রি, অফলাইন, লগইন ছাড়া।',
      heroId: 'i_chess',
      accent: Color(0xFF6366F1),
      builder: _play,
    );

Widget _play(BuildContext context) => const ChessGameScreen();
