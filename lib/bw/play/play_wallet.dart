import 'package:material_ui/material_ui.dart';

/// Play-money coins for the free-to-play games. Completely separate from the demo ৳ wallet: these coins have no value and can be refilled for free.
class PlayWallet extends ChangeNotifier {
  static const start = 10000;
  int coins = start;

  /// Takes [amount] coins if the player has them.
  bool spend(int amount) {
    if (amount <= 0 || amount > coins) return false;
    coins -= amount;
    notifyListeners();
    return true;
  }

  void win(int amount) {
    if (amount <= 0) return;
    coins += amount;
    notifyListeners();
  }

  void refill() {
    coins = start;
    notifyListeners();
  }
}

final PlayWallet playWallet = PlayWallet();
