import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'admin_models.dart';

/// What the in-app admin panel needs. [HttpAdminApi] talks to the backend's /admin/api; [DemoAdminApi] is an offline stand-in.
abstract class AdminApi {
  /// True for the offline demo (the screens say so).
  bool get isDemo;

  /// Signs in as staff. Throws [AdminError.unauthorized] for wrong credentials.
  Future<String> login(String username, String password);
  Future<void> logout();
  Future<AdminStats> stats();
  Future<PageResult<AdminUser>> users({String q = '', int page = 1, int size = 20});
  Future<AdminUserDetail> user(String id);

  /// Adds (positive) or removes (negative) coins. Returns the new balance.
  Future<double> adjust(String id, double amount, String note);
  Future<AdminUser> setBan(String id, bool banned, {String reason = ''});
  Future<PageResult<LedgerRow>> transactions({String type = '', String player = '', String game = '', int page = 1, int size = 20});
  Future<List<AdminGame>> games();
  Future<void> setGameEnabled(String id, bool enabled);
  Future<bool> maintenance();
  Future<void> setMaintenance(bool on);
  Future<PageResult<AuditRow>> audit({int page = 1, int size = 25});

  /// Every deposit the app reported, newest first. [q] matches player id, name, phone or deposit number.
  Future<DepositPage> deposits({String q = '', String method = '', int page = 1, int size = 20});

  /// Every player's own referral code with how many friends it brought and what it earned.
  Future<PageResult<ReferralCodeRow>> referralCodes({String q = '', int page = 1, int size = 20});

  /// Every friend who signed up with a code. [status]: '', joined, rewarded, blocked.
  Future<ReferralPage> referrals({String q = '', String status = '', int page = 1, int size = 20});
  Future<ReferralRules> referralRules();
  Future<ReferralRules> setReferralRules(ReferralRules rules);
}

/// Staff API of the backend (see backend_mock/admin.js). The staff token lives only in memory: it is never saved to disk.
class HttpAdminApi implements AdminApi {
  HttpAdminApi({required this.baseUrl, http.Client? client, this.timeout = const Duration(seconds: 15)}) : _client = client ?? http.Client();

  /// For example `https://api.example.com/admin/api`.
  final String baseUrl;
  final Duration timeout;
  final http.Client _client;
  String? _token;

  @override
  bool get isDemo => false;

  Uri _u(String path, [Map<String, String>? q]) => Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}$path').replace(queryParameters: q == null || q.isEmpty ? null : q);

  Future<Map<String, dynamic>> _send(String method, String path, {Map<String, String>? query, Object? body, bool auth = true}) async {
    final headers = {'Content-Type': 'application/json', 'Accept': 'application/json', if (auth && _token != null) 'Authorization': 'Bearer $_token'};
    final http.Response r;
    try {
      final f = switch (method) {
        'GET' => _client.get(_u(path, query), headers: headers),
        _ => _client.post(_u(path, query), headers: headers, body: body == null ? null : jsonEncode(body)),
      };
      r = await f.timeout(timeout);
    } on TimeoutException {
      throw const AdminException(AdminError.network, 'timeout');
    } on http.ClientException catch (e) {
      throw AdminException(AdminError.network, e.message);
    }
    Map<String, dynamic> parse() {
      try {
        final b = jsonDecode(utf8.decode(r.bodyBytes));
        if (b is Map<String, dynamic>) return b;
      } catch (_) {}
      return const {};
    }

    if (r.statusCode == 200 || r.statusCode == 201) return parse();
    final msg = '${parse()['error'] ?? ''}';
    switch (r.statusCode) {
      case 400:
      case 409:
        throw AdminException(AdminError.invalid, msg);
      case 401:
        throw const AdminException(AdminError.unauthorized);
      case 404:
        throw AdminException(AdminError.notFound, msg);
      case 429:
        throw const AdminException(AdminError.tooManyAttempts);
      default:
        throw AdminException(AdminError.unknown, 'HTTP ${r.statusCode}');
    }
  }

  PageResult<T> _page<T>(Map<String, dynamic> j, T Function(Map<String, dynamic>) f) => PageResult(items: [for (final e in (j['items'] as List? ?? const [])) f(e as Map<String, dynamic>)], total: (j['total'] as num?)?.toInt() ?? 0, page: (j['page'] as num?)?.toInt() ?? 1, size: (j['size'] as num?)?.toInt() ?? 20);

  @override
  Future<String> login(String username, String password) async {
    final j = await _send('POST', '/login', body: {'username': username, 'password': password}, auth: false);
    final t = '${j['token'] ?? ''}';
    if (t.isEmpty) throw const AdminException(AdminError.unknown, 'no token');
    _token = t;
    return '${j['user'] ?? username}';
  }

  @override
  Future<void> logout() async {
    final t = _token;
    _token = null;
    if (t == null) return;
    try {
      await _client.post(_u('/logout'), headers: {'Authorization': 'Bearer $t'}).timeout(timeout);
    } catch (_) {} // best effort: the token is already forgotten here
  }

  @override
  Future<AdminStats> stats() async => AdminStats.fromJson(await _send('GET', '/stats'));

  @override
  Future<PageResult<AdminUser>> users({String q = '', int page = 1, int size = 20}) async => _page(await _send('GET', '/users', query: {'q': q, 'page': '$page', 'size': '$size'}), AdminUser.fromJson);

  @override
  Future<AdminUserDetail> user(String id) async => AdminUserDetail.fromJson(await _send('GET', '/users/${Uri.encodeComponent(id)}'));

  @override
  Future<double> adjust(String id, double amount, String note) async => ((await _send('POST', '/users/${Uri.encodeComponent(id)}/adjust', body: {'amount': amount, 'note': note}))['balance'] as num).toDouble();

  @override
  Future<AdminUser> setBan(String id, bool banned, {String reason = ''}) async => AdminUser.fromJson(await _send('POST', '/users/${Uri.encodeComponent(id)}/ban', body: {'banned': banned, 'reason': reason}));

  @override
  Future<PageResult<LedgerRow>> transactions({String type = '', String player = '', String game = '', int page = 1, int size = 20}) async =>
      _page(await _send('GET', '/transactions', query: {'type': type, 'player': player, 'game': game, 'page': '$page', 'size': '$size'}), LedgerRow.fromJson);

  @override
  Future<List<AdminGame>> games() async => [for (final g in ((await _send('GET', '/games'))['games'] as List? ?? const [])) AdminGame.fromJson(g as Map<String, dynamic>)];

  @override
  Future<void> setGameEnabled(String id, bool enabled) async {
    await _send('POST', '/games/${Uri.encodeComponent(id)}', body: {'enabled': enabled});
  }

  @override
  Future<bool> maintenance() async => (await _send('GET', '/settings'))['maintenance'] == true;

  @override
  Future<void> setMaintenance(bool on) async {
    await _send('POST', '/settings', body: {'maintenance': on});
  }

  @override
  Future<PageResult<AuditRow>> audit({int page = 1, int size = 25}) async => _page(await _send('GET', '/audit', query: {'page': '$page', 'size': '$size'}), AuditRow.fromJson);

  @override
  Future<DepositPage> deposits({String q = '', String method = '', int page = 1, int size = 20}) async {
    final j = await _send('GET', '/deposits', query: {'q': q, 'method': method, 'page': '$page', 'size': '$size'});
    final r = _page(j, AdminDeposit.fromJson);
    return DepositPage(items: r.items, total: r.total, page: r.page, size: r.size, sum: (j['sum'] as num?)?.toDouble() ?? 0);
  }

  @override
  Future<PageResult<ReferralCodeRow>> referralCodes({String q = '', int page = 1, int size = 20}) async => _page(await _send('GET', '/referral-codes', query: {'q': q, 'page': '$page', 'size': '$size'}), ReferralCodeRow.fromJson);

  @override
  Future<ReferralPage> referrals({String q = '', String status = '', int page = 1, int size = 20}) async {
    final j = await _send('GET', '/referrals', query: {'q': q, 'status': status, 'page': '$page', 'size': '$size'});
    final r = _page(j, ReferralRow.fromJson);
    return ReferralPage(items: r.items, total: r.total, page: r.page, size: r.size, paid: (j['paid'] as num?)?.toDouble() ?? 0);
  }

  @override
  Future<ReferralRules> referralRules() async => ReferralRules.fromJson(await _send('GET', '/referral-settings'));

  @override
  Future<ReferralRules> setReferralRules(ReferralRules rules) async => ReferralRules.fromJson(await _send('POST', '/referral-settings', body: rules.toJson()));
}

/// Offline stand-in with made-up players, so the panel can be looked at and tried without a backend. Follows the same rules as the server.
class DemoAdminApi implements AdminApi {
  DemoAdminApi() {
    final now = DateTime.now();
    final names = ['Rahim Uddin', 'Karim Hossain', 'Nusrat Jahan', 'Sabbir Ahmed', 'Tania Akter', 'Imran Khan'];
    for (var i = 0; i < names.length; i++) {
      final id = 'player-${i + 1}';
      _users.add(_DemoUser(id, names[i], '0171${(1000000 + i * 111111)}', now.subtract(Duration(days: 20 - i * 3)), banned: i == 4));
      _users.last.banReason = i == 4 ? 'chargeback abuse' : '';
      _users.last.lastLogin = i == 4 ? null : now.subtract(Duration(hours: i * 5 + 1));
      _row(id, 'bonus', 1000, 1000, note: 'signup play coins', at: _users.last.createdAt);
    }
    var seed = 7;
    int next() => seed = (seed * 1103515245 + 12345) & 0x7fffffff;
    for (var k = 0; k < 60; k++) {
      final u = _users[next() % 4];
      final g = _games[next() % _games.length].id;
      final bet = [10, 20, 50][next() % 3].toDouble();
      final at = now.subtract(Duration(hours: next() % 150, minutes: next() % 60));
      u.balance -= bet;
      _row(u.id, 'bet', bet, u.balance, game: g, at: at);
      if (next() % 100 < 42) {
        final win = bet * [1.5, 2, 3, 5][next() % 4];
        u.balance += win;
        _row(u.id, 'win', win, u.balance, game: g, at: at.add(const Duration(seconds: 6)));
      }
    }
    _seedMoney(now);
    _ledger.sort((a, b) => a.at.compareTo(b.at));
    _log('login', '', who: 'demo');
  }

  /// Made-up deposits and referrals: p1 brought p2 and p3 (both deposited, so p1 was paid), p2 brought p4 (no deposit yet),
  /// banned p5 brought p6 (deposited, but a banned referrer is not paid).
  void _seedMoney(DateTime now) {
    final deposits = <(String, double, String, int)>[
      ('player-1', 2000, 'bkash', 18),
      ('player-2', 1000, 'bkash', 15),
      ('player-3', 500, 'rocket', 11),
      ('player-1', 1500, 'nagad', 9),
      ('player-6', 300, 'bank', 7),
      ('player-2', 500, 'nagad', 4),
      ('player-3', 700, 'bkash', 2),
    ];
    for (final d in deposits..sort((a, b) => b.$4.compareTo(a.$4))) {
      final u = _find(d.$1);
      _deposits.add(AdminDeposit(id: _deposits.length + 1, at: now.subtract(Duration(days: d.$4)), playerId: u.id, playerName: u.name, phone: u.phone, amount: d.$2, method: d.$3, status: 'completed'));
    }
    var n = 0;
    void join(String referrer, String friend, String status, double firstDeposit, int daysAgo) {
      final a = _find(referrer), f = _find(friend);
      final reward = status == 'rewarded' ? _rules.referrerReward : 0.0;
      final at = now.subtract(Duration(days: daysAgo));
      _referrals.add(ReferralRow(id: ++n, at: at, code: a.code, referrerId: a.id, referrerName: a.name, refereeId: f.id, refereeName: f.name, status: status, bonus: _rules.refereeBonus, reward: reward, depositAmount: firstDeposit, rewardedAt: firstDeposit > 0 ? at.add(const Duration(hours: 5)) : null));
      f.balance += _rules.refereeBonus;
      _row(f.id, 'bonus', _rules.refereeBonus, f.balance, note: 'referral bonus (code ${a.code})', at: at);
      if (reward > 0) {
        a.balance += reward;
        _row(a.id, 'bonus', reward, a.balance, note: 'referral reward: ${f.id} deposited', at: at.add(const Duration(hours: 5)));
      }
    }

    // oldest first, like the server's list (which is shown newest first)
    join('player-1', 'player-2', 'rewarded', 1000, 16);
    join('player-1', 'player-3', 'rewarded', 500, 12);
    join('player-5', 'player-6', 'blocked', 300, 8);
    join('player-2', 'player-4', 'joined', 0, 5);
  }

  final List<_DemoUser> _users = [];
  final List<LedgerRow> _ledger = [];
  final List<AuditRow> _audit = [];
  final List<AdminGame> _games = const [
    AdminGame(id: 'demo_slot', name: 'Demo Slot', category: 'slots', provider: 'demo', enabled: true),
    AdminGame(id: 'demo_fishing', name: 'Demo Fishing', category: 'fishing', provider: 'demo', enabled: true),
    AdminGame(id: 'demo_cards', name: 'Demo Cards', category: 'table', provider: 'demo', enabled: true),
  ].toList();
  final List<AdminDeposit> _deposits = [];
  final List<ReferralRow> _referrals = [];
  ReferralRules _rules = const ReferralRules(enabled: true, referrerReward: 100, refereeBonus: 50, minDeposit: 100);
  bool _maint = false;
  bool _in = false;

  @override
  bool get isDemo => true;

  void _row(String id, String type, double amount, double after, {String game = '', String note = '', String by = '', DateTime? at}) =>
      _ledger.add(LedgerRow(id: _ledger.length + 1, at: at ?? DateTime.now(), playerId: id, type: type, amount: amount, balanceAfter: after, gameId: game, note: note, by: by));
  void _log(String action, String detail, {String who = 'admin'}) => _audit.add(AuditRow(at: DateTime.now(), admin: who, action: action, detail: detail));
  void _need() {
    if (!_in) throw const AdminException(AdminError.unauthorized);
  }

  _DemoUser _find(String id) => _users.firstWhere((u) => u.id == id, orElse: () => throw const AdminException(AdminError.notFound, 'unknown user'));
  AdminUser _view(_DemoUser u) => AdminUser(id: u.id, name: u.name, phone: u.phone, balance: u.balance, banned: u.banned, banReason: u.banReason, createdAt: u.createdAt, lastLogin: u.lastLogin, referralCode: u.code);
  PageResult<T> _paged<T>(List<T> all, int page, int size) => PageResult(items: all.skip((page - 1) * size).take(size).toList(), total: all.length, page: page, size: size);

  @override
  Future<String> login(String username, String password) async {
    if (username != 'admin' || password != 'admin123') throw const AdminException(AdminError.unauthorized);
    _in = true;
    return 'admin';
  }

  @override
  Future<void> logout() async => _in = false;

  @override
  Future<AdminStats> stats() async {
    _need();
    var staked = 0.0, wins = 0.0, rounds = 0;
    final byGame = <String, List<double>>{};
    final today = DateTime.now();
    final days = {for (var i = 6; i >= 0; i--) _day(today.subtract(Duration(days: i))): [0.0, 0.0]};
    for (final r in _ledger) {
      if (r.type != 'bet' && r.type != 'win' && r.type != 'rollback') continue;
      final g = byGame.putIfAbsent(r.gameId, () => [0, 0, 0]);
      final d = days[_day(r.at)];
      if (r.type == 'bet') {
        staked += r.amount;
        rounds++;
        g[0]++;
        g[1] += r.amount;
        d?[0] += r.amount;
      } else {
        if (r.type == 'win') wins += r.amount;
        g[2] += r.amount;
        d?[1] += r.amount;
      }
    }
    final totalBalance = _users.fold<double>(0, (a, u) => a + u.balance);
    return AdminStats(
      users: _users.length,
      banned: _users.where((u) => u.banned).length,
      online: 2,
      totalBalance: totalBalance,
      rounds: rounds,
      staked: staked,
      paid: wins,
      ggr: staked - wins,
      rtp: staked > 0 ? wins / staked * 100 : null,
      byGame: [for (final e in byGame.entries) GameStat(id: e.key, name: _games.firstWhere((g) => g.id == e.key).name, rounds: e.value[0].toInt(), staked: e.value[1], paid: e.value[2])],
      days: [for (final e in days.entries) DayStat(e.key, e.value[0], e.value[1])],
      maintenance: _maint,
      deposits: _deposits.length,
      depositTotal: _deposits.fold<double>(0, (a, d) => a + d.amount),
      referrals: _referrals.length,
      referralsRewarded: _referrals.where((r) => r.status == 'rewarded').length,
      referralPaid: _referrals.fold<double>(0, (a, r) => a + r.reward),
    );
  }

  String _day(DateTime d) => d.toIso8601String().substring(0, 10);

  @override
  Future<PageResult<AdminUser>> users({String q = '', int page = 1, int size = 20}) async {
    _need();
    final t = q.trim().toLowerCase();
    final all = [for (final u in _users) if (t.isEmpty || u.name.toLowerCase().contains(t) || u.phone.contains(t) || u.id.contains(t)) _view(u)];
    return _paged(all, page, size);
  }

  @override
  Future<AdminUserDetail> user(String id) async {
    _need();
    final u = _find(id);
    final rows = _ledger.where((r) => r.playerId == id).toList();
    var staked = 0.0, paid = 0.0;
    for (final r in rows) {
      if (r.type == 'bet') staked += r.amount;
      if (r.type == 'win') paid += r.amount;
      if (r.type == 'rollback') staked -= r.amount;
    }
    return AdminUserDetail(user: _view(u), staked: staked, paid: paid, recent: rows.reversed.take(30).toList());
  }

  @override
  Future<double> adjust(String id, double amount, String note) async {
    _need();
    final u = _find(id);
    if (!amount.isFinite || amount == 0 || amount.abs() > 1000000) throw const AdminException(AdminError.invalid, 'amount must be a non-zero number up to 1,000,000');
    if (note.trim().length < 3 || note.trim().length > 200) throw const AdminException(AdminError.invalid, 'a note of 3 to 200 characters is required');
    final next = ((u.balance + amount) * 100).round() / 100;
    if (next < 0) throw const AdminException(AdminError.invalid, 'balance cannot go below zero');
    u.balance = next;
    _row(id, 'adjust', amount, next, note: note.trim(), by: 'admin');
    _log('adjust_balance', '$id ${amount > 0 ? '+' : ''}$amount (${note.trim()})');
    return next;
  }

  @override
  Future<AdminUser> setBan(String id, bool banned, {String reason = ''}) async {
    _need();
    final u = _find(id);
    u.banned = banned;
    u.banReason = banned ? reason : '';
    _log(banned ? 'ban_user' : 'unban_user', '$id${u.banReason.isEmpty ? '' : ' (${u.banReason})'}');
    return _view(u);
  }

  @override
  Future<PageResult<LedgerRow>> transactions({String type = '', String player = '', String game = '', int page = 1, int size = 20}) async {
    _need();
    final all = [for (final r in _ledger.reversed) if ((type.isEmpty || r.type == type) && (player.isEmpty || r.playerId == player) && (game.isEmpty || r.gameId == game)) r];
    return _paged(all, page, size);
  }

  @override
  Future<List<AdminGame>> games() async {
    _need();
    return List.of(_games);
  }

  @override
  Future<void> setGameEnabled(String id, bool enabled) async {
    _need();
    final i = _games.indexWhere((g) => g.id == id);
    if (i < 0) throw const AdminException(AdminError.notFound, 'unknown game');
    final g = _games[i];
    _games[i] = AdminGame(id: g.id, name: g.name, category: g.category, provider: g.provider, enabled: enabled);
    _log(enabled ? 'enable_game' : 'disable_game', id);
  }

  @override
  Future<bool> maintenance() async {
    _need();
    return _maint;
  }

  @override
  Future<void> setMaintenance(bool on) async {
    _need();
    _maint = on;
    _log(on ? 'maintenance_on' : 'maintenance_off', '');
  }

  @override
  Future<PageResult<AuditRow>> audit({int page = 1, int size = 25}) async {
    _need();
    return _paged(_audit.reversed.toList(), page, size);
  }

  @override
  Future<DepositPage> deposits({String q = '', String method = '', int page = 1, int size = 20}) async {
    _need();
    final t = q.trim().toLowerCase();
    final all = [
      for (final d in _deposits.reversed)
        if ((method.isEmpty || d.method == method) && (t.isEmpty || d.playerId.contains(t) || d.playerName.toLowerCase().contains(t) || d.phone.contains(t) || '${d.id}' == t)) d,
    ];
    final r = _paged(all, page, size);
    return DepositPage(items: r.items, total: r.total, page: r.page, size: r.size, sum: all.fold<double>(0, (a, d) => a + d.amount));
  }

  @override
  Future<PageResult<ReferralCodeRow>> referralCodes({String q = '', int page = 1, int size = 20}) async {
    _need();
    final t = q.trim().toLowerCase();
    final rows = [
      for (final u in _users)
        if (t.isEmpty || u.code.toLowerCase().contains(t) || u.name.toLowerCase().contains(t) || u.phone.contains(t) || u.id.contains(t))
          () {
            final mine = _referrals.where((r) => r.referrerId == u.id).toList();
            final by = _referrals.where((r) => r.refereeId == u.id);
            return ReferralCodeRow(playerId: u.id, name: u.name, phone: u.phone, code: u.code, referredBy: by.isEmpty ? '' : by.first.referrerId, referred: mine.length, rewarded: mine.where((r) => r.status == 'rewarded').length, earned: mine.fold<double>(0, (a, r) => a + r.reward));
          }(),
    ]..sort((a, b) => b.referred.compareTo(a.referred));
    return _paged(rows, page, size);
  }

  @override
  Future<ReferralPage> referrals({String q = '', String status = '', int page = 1, int size = 20}) async {
    _need();
    final t = q.trim().toLowerCase();
    final all = [
      for (final r in _referrals.reversed)
        if ((status.isEmpty || r.status == status) && (t.isEmpty || r.code.toLowerCase().contains(t) || [r.referrerId, r.referrerName, r.refereeId, r.refereeName].any((x) => x.toLowerCase().contains(t)))) r,
    ];
    final r = _paged(all, page, size);
    return ReferralPage(items: r.items, total: r.total, page: r.page, size: r.size, paid: all.fold<double>(0, (a, x) => a + x.reward));
  }

  @override
  Future<ReferralRules> referralRules() async {
    _need();
    return _rules;
  }

  @override
  Future<ReferralRules> setReferralRules(ReferralRules rules) async {
    _need();
    bool ok(double v, double max) => v.isFinite && v >= 0 && v <= max;
    if (!ok(rules.referrerReward, 10000) || !ok(rules.refereeBonus, 10000) || !ok(rules.minDeposit, 50000)) {
      throw const AdminException(AdminError.invalid, 'enabled, referrerReward, refereeBonus (0 to 10000) and minDeposit (0 to 50000) are required');
    }
    _rules = rules;
    _log('referral_settings', '${rules.enabled ? 'on' : 'off'}, referrer ${rules.referrerReward}, friend ${rules.refereeBonus}, min deposit ${rules.minDeposit}');
    return _rules;
  }
}

class _DemoUser {
  _DemoUser(this.id, this.name, this.phone, this.createdAt, {this.banned = false}) : code = _codes[int.parse(id.split('-').last) - 1];
  static const _codes = ['BWK7M2QX', 'BWR4T9NA', 'BWZ3H8PD', 'BWC6V5YE', 'BWF2J7SB', 'BWM9X4LG'];
  final String id, name, phone, code;
  final DateTime createdAt;
  double balance = 1000;
  bool banned;
  String banReason = '';
  DateTime? lastLogin;
}
