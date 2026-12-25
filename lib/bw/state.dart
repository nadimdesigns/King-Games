import 'package:material_ui/material_ui.dart';

import 'provider/auth_service.dart';
import 'provider/provider_hub.dart';

/// App-wide state as plain notifiers (no state-management package, like the rest of this repo).
/// Everything here is in-memory demo state: there is no backend, no account system and no real money.

/// Light / dark. Starts on the phone's own setting.
final ValueNotifier<ThemeMode> bwThemeMode = ValueNotifier(ThemeMode.system);

/// Which bottom-bar tab is showing: 0 Home, 1 Promotion, 2 Wallet, 3 Rewards, 4 Profile.
final ValueNotifier<int> currentTab = ValueNotifier(0);

class AuthState extends ChangeNotifier {
  AuthState() {
    // The backend rejecting our token (expired, revoked, logged in elsewhere) ends the session here.
    GameProviderHub.onUnauthorized = () => signOut(expired: true);
  }

  bool _in = false;
  String name = 'BD WEBNEX';
  String id = 'BW123456';

  /// The player's own referral code. The backend sends it at sign-in; the offline demo uses the player id.
  String _code = '';
  String get referralCode => _code.isEmpty ? id : _code;

  /// Session token for the backend. Null in the offline demo.
  String? token;

  /// True after the server ended the session; the login screen tells the player.
  bool sessionExpired = false;

  bool get signedIn => _in;

  /// Offline demo sign-in: no server, nothing is checked.
  void signIn({String? displayName}) {
    if (displayName != null && displayName.trim().isNotEmpty) name = displayName.trim().toUpperCase();
    _enter();
  }

  /// Sign in with what the server returned. Keeps the token in memory and (unless [persist] is false) in secure storage.
  Future<void> signInWith(AuthSession s, {bool persist = true}) async {
    if (s.name.trim().isNotEmpty) name = s.name.trim().toUpperCase();
    if (s.id.isNotEmpty) id = s.id;
    _code = s.referralCode;
    token = s.token.isEmpty ? null : s.token;
    GameProviderHub.sessionToken = token;
    _enter();
    if (token != null) {
      if (persist) await GameProviderHub.tokenStore.write(token!);
      GameProviderHub.refreshBalance(); // best effort, not awaited
    }
  }

  void _enter() {
    _in = true;
    sessionExpired = false;
    currentTab.value = 0;
    notifyListeners();
  }

  /// At app start: if a token was saved, ask the server whether it is still good and sign in without a password.
  /// A network failure keeps the token for next time; a rejected token is deleted.
  Future<void> restore() async {
    if (_in || !GameProviderHub.requiresServerLogin) return;
    final t = await GameProviderHub.tokenStore.read();
    if (t == null || t.isEmpty) return;
    try {
      await signInWith(await GameProviderHub.authService.restore(t), persist: false);
    } on AuthException catch (e) {
      if (e.error == AuthError.unauthorized) await GameProviderHub.tokenStore.clear();
    } catch (_) {}
  }

  void signOut({bool expired = false}) {
    final t = token;
    token = null;
    GameProviderHub.sessionToken = null;
    GameProviderHub.balance.value = null;
    if (t != null) {
      GameProviderHub.tokenStore.clear();
      if (!expired) GameProviderHub.authService.logout(t).catchError((Object _) {}); // best effort; the token is gone locally either way
    }
    currentTab.value = 0;
    _code = '';
    if (!_in) return;
    _in = false;
    sessionExpired = expired;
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
