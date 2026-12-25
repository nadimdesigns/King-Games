// Data the in-app admin panel exchanges with the backend's /admin/api. Same shapes as the web panel uses.

enum AdminError { unauthorized, invalid, notFound, tooManyAttempts, network, unknown }

class AdminException implements Exception {
  const AdminException(this.error, [this.message = '']);
  final AdminError error;

  /// Server wording for [AdminError.invalid] (for example "balance cannot go below zero").
  final String message;
  @override
  String toString() => 'AdminException(${error.name}${message.isEmpty ? '' : ': $message'})';
}

double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
int _i(Object? v) => (v as num?)?.toInt() ?? 0;
DateTime? _t(Object? v) => v is num ? DateTime.fromMillisecondsSinceEpoch(v.toInt()) : null;

class PageResult<T> {
  const PageResult({required this.items, required this.total, required this.page, required this.size});
  final List<T> items;
  final int total, page, size;
  bool get hasMore => page * size < total;
}

class DayStat {
  const DayStat(this.day, this.staked, this.paid);
  final String day;
  final double staked, paid;
}

class GameStat {
  const GameStat({required this.id, required this.name, required this.rounds, required this.staked, required this.paid});
  final String id, name;
  final int rounds;
  final double staked, paid;
}

class AdminStats {
  const AdminStats({required this.users, required this.banned, required this.online, required this.totalBalance, required this.rounds, required this.staked, required this.paid, required this.ggr, required this.rtp, required this.byGame, required this.days, required this.maintenance});
  final int users, banned, online, rounds;
  final double totalBalance, staked, paid, ggr;
  final double? rtp;
  final List<GameStat> byGame;
  final List<DayStat> days;
  final bool maintenance;

  factory AdminStats.fromJson(Map<String, dynamic> j) => AdminStats(
        users: _i(j['users']),
        banned: _i(j['banned']),
        online: _i(j['online']),
        totalBalance: _d(j['totalBalance']),
        rounds: _i(j['rounds']),
        staked: _d(j['staked']),
        paid: _d(j['paid']),
        ggr: _d(j['ggr']),
        rtp: j['rtp'] == null ? null : _d(j['rtp']),
        byGame: [for (final g in (j['byGame'] as List? ?? const [])) GameStat(id: '${g['id']}', name: '${g['name'] ?? g['id']}', rounds: _i(g['rounds']), staked: _d(g['staked']), paid: _d(g['paid']))],
        days: [for (final d in (j['days'] as List? ?? const [])) DayStat('${d['day']}', _d(d['staked']), _d(d['paid']))],
        maintenance: j['maintenance'] == true,
      );
}

class AdminUser {
  const AdminUser({required this.id, required this.name, required this.phone, required this.balance, required this.banned, this.banReason = '', this.createdAt, this.lastLogin});
  final String id, name, phone, banReason;
  final double balance;
  final bool banned;
  final DateTime? createdAt, lastLogin;

  factory AdminUser.fromJson(Map<String, dynamic> j) => AdminUser(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        phone: '${j['phone'] ?? ''}',
        balance: _d(j['balance']),
        banned: j['banned'] == true,
        banReason: '${j['banReason'] ?? ''}',
        createdAt: _t(j['createdAt']),
        lastLogin: _t(j['lastLogin']),
      );
}

/// One ledger row. [signed] is what it did to the balance.
class LedgerRow {
  const LedgerRow({required this.id, required this.at, required this.playerId, required this.type, required this.amount, required this.balanceAfter, this.gameId = '', this.note = '', this.by = ''});
  final int id;
  final DateTime at;
  final String playerId, type, gameId, note, by;
  final double amount, balanceAfter;

  static const _sign = {'bet': -1, 'win': 1, 'rollback': 1, 'adjust': 1, 'bonus': 1};
  double get signed => (_sign[type] ?? 0) * amount;

  factory LedgerRow.fromJson(Map<String, dynamic> j) => LedgerRow(
        id: _i(j['id']),
        at: _t(j['ts']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        playerId: '${j['playerId']}',
        type: '${j['type']}',
        amount: _d(j['amount']),
        balanceAfter: _d(j['balanceAfter']),
        gameId: '${j['gameId'] ?? ''}',
        note: '${j['note'] ?? ''}',
        by: '${j['by'] ?? ''}',
      );
}

class AdminUserDetail {
  const AdminUserDetail({required this.user, required this.staked, required this.paid, required this.recent});
  final AdminUser user;
  final double staked, paid;
  final List<LedgerRow> recent;

  factory AdminUserDetail.fromJson(Map<String, dynamic> j) => AdminUserDetail(
        user: AdminUser.fromJson(j),
        staked: _d(j['staked']),
        paid: _d(j['paid']),
        recent: [for (final r in (j['recent'] as List? ?? const [])) LedgerRow.fromJson(r as Map<String, dynamic>)],
      );
}

class AdminGame {
  const AdminGame({required this.id, required this.name, required this.category, required this.provider, required this.enabled});
  final String id, name, category, provider;
  final bool enabled;
  factory AdminGame.fromJson(Map<String, dynamic> j) => AdminGame(id: '${j['id']}', name: '${j['name'] ?? j['id']}', category: '${j['category'] ?? ''}', provider: '${j['provider'] ?? ''}', enabled: j['enabled'] != false);
}

class AuditRow {
  const AuditRow({required this.at, required this.admin, required this.action, required this.detail});
  final DateTime at;
  final String admin, action, detail;
  factory AuditRow.fromJson(Map<String, dynamic> j) => AuditRow(at: _t(j['ts']) ?? DateTime.fromMillisecondsSinceEpoch(0), admin: '${j['admin']}', action: '${j['action']}', detail: '${j['detail'] ?? ''}');
}
