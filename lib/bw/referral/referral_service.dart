import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// The referral side of the player's backend: "my code and my friends", and telling the backend about deposits so it can pay referrers.
/// Rewards are play coins paid by the backend; nothing here moves real money.

enum ReferralError { unauthorized, network, unknown }

class ReferralException implements Exception {
  const ReferralException(this.error, [this.message = '']);
  final ReferralError error;
  final String message;
  @override
  String toString() => 'ReferralException(${error.name}${message.isEmpty ? '' : ': $message'})';
}

/// One friend who joined with the player's code. The name is already shortened by the backend ("Rahim U."); phone numbers never come down.
class ReferredFriend {
  const ReferredFriend({required this.name, required this.joinedAt, required this.status, required this.reward});
  final String name;
  final DateTime joinedAt;

  /// `joined` (no qualifying deposit yet), `rewarded`, or `blocked`.
  final String status;
  final double reward;

  factory ReferredFriend.fromJson(Map<String, dynamic> j) => ReferredFriend(
        name: '${j['name'] ?? ''}',
        joinedAt: DateTime.fromMillisecondsSinceEpoch((j['joinedAt'] as num?)?.toInt() ?? 0),
        status: '${j['status'] ?? 'joined'}',
        reward: (j['reward'] as num?)?.toDouble() ?? 0,
      );
}

class ReferralInfo {
  const ReferralInfo({required this.enabled, required this.code, required this.referrerReward, required this.refereeBonus, required this.minDeposit, required this.joined, required this.deposited, required this.earned, required this.invited});
  final bool enabled;
  final String code;

  /// Coins the referrer gets when a friend makes a first deposit of at least [minDeposit] taka.
  final double referrerReward, refereeBonus, minDeposit;
  final int joined, deposited;
  final double earned;
  final List<ReferredFriend> invited;

  factory ReferralInfo.fromJson(Map<String, dynamic> j) => ReferralInfo(
        enabled: j['enabled'] != false,
        code: '${j['code'] ?? ''}',
        referrerReward: (j['referrerReward'] as num?)?.toDouble() ?? 0,
        refereeBonus: (j['refereeBonus'] as num?)?.toDouble() ?? 0,
        minDeposit: (j['minDeposit'] as num?)?.toDouble() ?? 0,
        joined: (j['joined'] as num?)?.toInt() ?? 0,
        deposited: (j['deposited'] as num?)?.toInt() ?? 0,
        earned: (j['earned'] as num?)?.toDouble() ?? 0,
        invited: [for (final f in (j['invited'] as List? ?? const [])) ReferredFriend.fromJson(f as Map<String, dynamic>)],
      );
}

abstract class ReferralService {
  /// True for the offline demo: the friends shown are examples and nothing is paid.
  bool get isDemo;

  Future<ReferralInfo> load();

  /// Tells the backend about a deposit so it shows in the admin panel and can qualify a referral. Best effort: never throws.
  Future<void> reportDeposit(double amount, {String method = 'demo', String? clientRef});
}

/// Contract (JSON, Bearer token):
///   GET  {base}/referral  -> {"enabled","code","referrerReward","refereeBonus","minDeposit","joined","deposited","earned","invited":[{"name","joinedAt","status","reward"}]}
///   POST {base}/deposits  <- {"amount","method","clientRef"} -> 201 {"deposit":{...},"referralRewarded":bool}   400 invalid
class HttpReferralService implements ReferralService {
  HttpReferralService({required this.baseUrl, required this.tokenProvider, this.onUnauthorized, http.Client? client, this.timeout = const Duration(seconds: 15)}) : _client = client ?? http.Client();
  final String baseUrl;
  final String? Function() tokenProvider;
  final void Function()? onUnauthorized;
  final Duration timeout;
  final http.Client _client;

  @override
  bool get isDemo => false;

  Uri _u(String path) => Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}$path');

  Map<String, String> get _headers => {'Content-Type': 'application/json', 'Accept': 'application/json', if (tokenProvider() != null) 'Authorization': 'Bearer ${tokenProvider()}'};

  @override
  Future<ReferralInfo> load() async {
    final http.Response r;
    try {
      r = await _client.get(_u('/referral'), headers: _headers).timeout(timeout);
    } on TimeoutException {
      throw const ReferralException(ReferralError.network, 'timeout');
    } on http.ClientException catch (e) {
      throw ReferralException(ReferralError.network, e.message);
    }
    if (r.statusCode == 401) {
      onUnauthorized?.call();
      throw const ReferralException(ReferralError.unauthorized);
    }
    if (r.statusCode != 200) throw ReferralException(ReferralError.unknown, 'HTTP ${r.statusCode}');
    try {
      return ReferralInfo.fromJson(jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>);
    } catch (_) {
      throw const ReferralException(ReferralError.unknown, 'not a JSON object');
    }
  }

  @override
  Future<void> reportDeposit(double amount, {String method = 'demo', String? clientRef}) async {
    if (tokenProvider() == null) return;
    try {
      final r = await _client.post(_u('/deposits'), headers: _headers, body: jsonEncode({'amount': amount, 'method': method, 'clientRef': ?clientRef})).timeout(timeout);
      if (r.statusCode == 401) onUnauthorized?.call();
    } catch (_) {} // the local wallet is the demo's source of truth; a failed report only means the admin list misses this one
  }
}

/// Offline demo: a code made from the player's id and two example friends, so the screen can be looked at without a backend.
class DemoReferralService implements ReferralService {
  DemoReferralService({required this.codeProvider});
  final String Function() codeProvider;

  @override
  bool get isDemo => true;

  @override
  Future<ReferralInfo> load() async {
    final now = DateTime.now();
    return ReferralInfo(
      enabled: true,
      code: codeProvider(),
      referrerReward: 100,
      refereeBonus: 50,
      minDeposit: 100,
      joined: 2,
      deposited: 1,
      earned: 100,
      invited: [
        ReferredFriend(name: 'Sabbir A.', joinedAt: now.subtract(const Duration(days: 1)), status: 'joined', reward: 0),
        ReferredFriend(name: 'Rahim U.', joinedAt: now.subtract(const Duration(days: 6)), status: 'rewarded', reward: 100),
      ],
    );
  }

  @override
  Future<void> reportDeposit(double amount, {String method = 'demo', String? clientRef}) async {}
}
