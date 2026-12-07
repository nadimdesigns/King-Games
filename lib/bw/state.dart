import 'package:material_ui/material_ui.dart';

/// App-wide state as plain notifiers (no state-management package, like the rest of this repo).
/// Everything here is in-memory demo state: there is no backend, no account system and no real money.

/// Light / dark. Starts on the phone's own setting.
final ValueNotifier<ThemeMode> bwThemeMode = ValueNotifier(ThemeMode.system);

/// Which bottom-bar tab is showing: 0 Home, 1 Promotion, 2 Wallet, 3 Rewards, 4 Profile.
final ValueNotifier<int> currentTab = ValueNotifier(0);

class AuthState extends ChangeNotifier {
  bool _in = false;
  String name = 'BD WEBNEX';
  String id = 'BW123456';
  bool get signedIn => _in;

  void signIn({String? displayName}) {
    if (displayName != null && displayName.trim().isNotEmpty) name = displayName.trim().toUpperCase();
    _in = true;
    currentTab.value = 0;
    notifyListeners();
  }

  void signOut() {
    _in = false;
    notifyListeners();
  }
}

final AuthState auth = AuthState();

enum TxType { deposit, withdraw, bonus }

class Tx {
  const Tx(this.type, this.amount, this.at);
  final TxType type;
  final double amount;
  final DateTime at;
}

class WalletStore extends ChangeNotifier {
  WalletStore() {
    reset();
  }

  late double balance, totalDeposit, totalBonus;
  final List<Tx> txs = [];

  /// Back to the sample data from the design (used at start-up and by tests).
  void reset() {
    balance = 5000;
    totalDeposit = 2750;
    totalBonus = 500;
    txs
      ..clear()
      ..addAll([
        Tx(TxType.deposit, 1000, DateTime(2026, 11, 22, 21, 15)),
        Tx(TxType.withdraw, 500, DateTime(2026, 11, 21, 19, 40)),
        Tx(TxType.bonus, 500, DateTime(2026, 11, 20, 10, 20)),
        Tx(TxType.deposit, 1000, DateTime(2026, 11, 19, 20, 30)),
        Tx(TxType.deposit, 750, DateTime(2026, 11, 18, 18, 10)),
        Tx(TxType.withdraw, 300, DateTime(2026, 11, 17, 14, 45)),
      ]);
    notifyListeners();
  }

  static const minDeposit = 100.0, maxDeposit = 50000.0, minWithdraw = 200.0;

  void deposit(double a) {
    balance += a;
    totalDeposit += a;
    txs.insert(0, Tx(TxType.deposit, a, DateTime.now()));
    notifyListeners();
  }

  /// Returns false (and changes nothing) when the amount is not allowed.
  bool withdraw(double a) {
    if (a < minWithdraw || a > balance) return false;
    balance -= a;
    txs.insert(0, Tx(TxType.withdraw, a, DateTime.now()));
    notifyListeners();
    return true;
  }

  void addBonus(double a) {
    balance += a;
    totalBonus += a;
    txs.insert(0, Tx(TxType.bonus, a, DateTime.now()));
    notifyListeners();
  }
}

final WalletStore wallet = WalletStore();

/// Ids of the games the player hearted (long-press a tile).
final ValueNotifier<Set<String>> favorites = ValueNotifier(<String>{});

void toggleFavorite(String id) {
  final next = {...favorites.value};
  next.contains(id) ? next.remove(id) : next.add(id);
  favorites.value = next;
}
