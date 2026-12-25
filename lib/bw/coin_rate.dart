import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'i18n.dart';

/// How many play coins are shown as ৳1.
///
/// DISPLAY ONLY. Play coins are free, have no cash value and cannot be converted to or from taka; nothing in the app or the
/// backend uses this number to move money. Change it here to change every place the rate is shown.
const int kCoinsPerTaka = 10;

/// 1000 coins -> 100.0 (taka)
double coinsToTaka(num coins) => coins / kCoinsPerTaka;

/// 1000 -> "≈ ৳100", 5 -> "≈ ৳0.50"
String coinsInTaka(num coins) {
  final t = coinsToTaka(coins);
  return '≈ ${bdt(t, decimals: t == t.roundToDouble() ? 0 : 2)}';
}

/// "10 coins ≈ ৳1" in the current language.
String coinRate(BuildContext context) => context.tr('$kCoinsPerTaka coins ≈ ৳1', '$kCoinsPerTaka কয়েন ≈ ৳১');

/// The sentence that goes with the rate wherever it is shown.
String coinRateNote(BuildContext context) => context.tr(
      '${coinRate(context)} · shown for reference only. Coins have no cash value and cannot be withdrawn.',
      '${coinRate(context)} · শুধু দেখানোর জন্য। কয়েনের কোনো নগদ মূল্য নেই, উত্তোলন করা যায় না।',
    );
