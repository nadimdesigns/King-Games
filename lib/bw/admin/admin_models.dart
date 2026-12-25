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
  const AdminStats({
    required this.users,
    required this.banned,
    required this.online,
    required this.totalBalance,
    required this.rounds,
    required this.staked,
    required this.paid,
    required this.ggr,
    required this.rtp,
    required this.byGame,
    required this.days,
    required this.maintenance,
    this.deposits = 0,
    this.depositTotal = 0,
    this.referrals = 0,
    this.referralsRewarded = 0,
    this.referralPaid = 0,
  });
  final int users, banned, online, rounds, deposits, referrals, referralsRewarded;
  final double totalBalance, staked, paid, ggr, depositTotal, referralPaid;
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
        deposits: _i(j['deposits']),
        depositTotal: _d(j['depositTotal']),
        referrals: _i(j['referrals']),
        referralsRewarded: _i(j['referralsRewarded']),
        referralPaid: _d(j['referralPaid']),
      );
}

class AdminUser {
  const AdminUser({required this.id, required this.name, required this.phone, required this.balance, required this.banned, this.banReason = '', this.createdAt, this.lastLogin, this.referralCode = ''});
  final String id, name, phone, banReason, referralCode;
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
        referralCode: '${j['referralCode'] ?? ''}',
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

/// One deposit the app reported. Money is in taka; nothing here comes from a payment gateway (the app's wallet is a demo).
class AdminDeposit {
  const AdminDeposit({required this.id, required this.at, required this.playerId, required this.playerName, required this.phone, required this.amount, required this.method, required this.status});
  final int id;
  final DateTime at;
  final String playerId, playerName, phone, method, status;
  final double amount;

  factory AdminDeposit.fromJson(Map<String, dynamic> j) => AdminDeposit(
        id: _i(j['id']),
        at: _t(j['ts']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        playerId: '${j['playerId']}',
        playerName: '${j['playerName'] ?? ''}',
        phone: '${j['phone'] ?? ''}',
        amount: _d(j['amount']),
        method: '${j['method'] ?? ''}',
        status: '${j['status'] ?? ''}',
      );
}

/// A page of deposits plus the total of ALL deposits matching the filter (not only this page).
class DepositPage extends PageResult<AdminDeposit> {
  const DepositPage({required super.items, required super.total, required super.page, required super.size, required this.sum});
  final double sum;
}

/// One player's own referral code and what it has brought in.
class ReferralCodeRow {
  const ReferralCodeRow({required this.playerId, required this.name, required this.phone, required this.code, required this.referredBy, required this.referred, required this.rewarded, required this.earned});
  final String playerId, name, phone, code, referredBy;
  final int referred, rewarded;
  final double earned;

  factory ReferralCodeRow.fromJson(Map<String, dynamic> j) => ReferralCodeRow(
        playerId: '${j['playerId']}',
        name: '${j['name'] ?? ''}',
        phone: '${j['phone'] ?? ''}',
        code: '${j['code'] ?? ''}',
        referredBy: '${j['referredBy'] ?? ''}',
        referred: _i(j['referred']),
        rewarded: _i(j['rewarded']),
        earned: _d(j['earned']),
      );
}

/// One friend who signed up with someone's code. [status]: joined (no qualifying deposit yet), rewarded, blocked (referrer banned).
class ReferralRow {
  const ReferralRow({required this.id, required this.at, required this.code, required this.referrerId, required this.referrerName, required this.refereeId, required this.refereeName, required this.status, required this.bonus, required this.reward, required this.depositAmount, this.rewardedAt});
  final int id;
  final DateTime at;
  final DateTime? rewardedAt;
  final String code, referrerId, referrerName, refereeId, refereeName, status;
  final double bonus, reward, depositAmount;

  factory ReferralRow.fromJson(Map<String, dynamic> j) => ReferralRow(
        id: _i(j['id']),
        at: _t(j['ts']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        code: '${j['code']}',
        referrerId: '${j['referrerId']}',
        referrerName: '${j['referrerName'] ?? ''}',
        refereeId: '${j['refereeId']}',
        refereeName: '${j['refereeName'] ?? ''}',
        status: '${j['status']}',
        bonus: _d(j['bonus']),
        reward: _d(j['reward']),
        depositAmount: _d(j['depositAmount']),
        rewardedAt: _t(j['rewardedAt']),
      );
}

/// A page of referrals plus the total reward paid for ALL referrals matching the filter.
class ReferralPage extends PageResult<ReferralRow> {
  const ReferralPage({required super.items, required super.total, required super.page, required super.size, required this.paid});
  final double paid;
}

/// What the program pays. Amounts are play coins; [minDeposit] is in taka.
class ReferralRules {
  const ReferralRules({required this.enabled, required this.referrerReward, required this.refereeBonus, required this.minDeposit});
  final bool enabled;
  final double referrerReward, refereeBonus, minDeposit;

  factory ReferralRules.fromJson(Map<String, dynamic> j) => ReferralRules(enabled: j['enabled'] != false, referrerReward: _d(j['referrerReward']), refereeBonus: _d(j['refereeBonus']), minDeposit: _d(j['minDeposit']));
  Map<String, Object> toJson() => {'enabled': enabled, 'referrerReward': referrerReward, 'refereeBonus': refereeBonus, 'minDeposit': minDeposit};
}
