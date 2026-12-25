import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'game_provider.dart';
import 'models.dart';

/// Talks to the app's own backend (never to a provider). The backend holds the provider credentials, signs the provider calls,
/// and keeps the real wallet. Contract, all JSON, all authenticated with the player's session token:
///
///   GET  {base}/games                 -> {"games":[{"id","name","category","thumbnail","provider"}]}
///   POST {base}/games/launch          <- {"gameId","lang","returnUrl"}
///                                     -> {"url","sessionId","expiresAt","orientation"}
///   GET  {base}/wallet                -> {"balance":123.45,"currency":"BDT"}
///
/// Errors: HTTP 401 -> unauthorized, 402 -> insufficientFunds, 404 -> notFound, 503 -> maintenance.
class HttpGameProvider implements GameProvider {
  HttpGameProvider({required this.baseUrl, required this.tokenProvider, this.onUnauthorized, http.Client? client, this.timeout = const Duration(seconds: 15)}) : _client = client ?? http.Client();

  final String baseUrl;

  /// The signed-in player's session token for YOUR backend (not a provider key).
  final FutureOr<String?> Function() tokenProvider;
  /// Called on HTTP 401 so the app can end the session.
  final void Function()? onUnauthorized;
  final Duration timeout;
  final http.Client _client;

  Uri _u(String path) => Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}$path');

  Future<Map<String, String>> _headers() async {
    final t = await tokenProvider();
    return {'Content-Type': 'application/json', 'Accept': 'application/json', if (t != null && t.isNotEmpty) 'Authorization': 'Bearer $t'};
  }

  Future<Map<String, dynamic>> _send(Future<http.Response> Function(Map<String, String> h) call) async {
    final http.Response r;
    try {
      r = await call(await _headers()).timeout(timeout);
    } on TimeoutException {
      throw const ProviderException(ProviderError.network, 'timeout');
    } on http.ClientException catch (e) {
      throw ProviderException(ProviderError.network, e.message);
    }
    switch (r.statusCode) {
      case 200:
      case 201:
        try {
          final b = jsonDecode(utf8.decode(r.bodyBytes));
          if (b is Map<String, dynamic>) return b;
        } catch (_) {}
        throw const ProviderException(ProviderError.badResponse, 'not a JSON object');
      case 401:
        onUnauthorized?.call();
        throw const ProviderException(ProviderError.unauthorized);
      case 403:
        throw const ProviderException(ProviderError.unauthorized);
      case 402:
        throw const ProviderException(ProviderError.insufficientFunds);
      case 404:
        throw const ProviderException(ProviderError.notFound);
      case 503:
        throw const ProviderException(ProviderError.maintenance);
      default:
        throw ProviderException(ProviderError.unknown, 'HTTP ${r.statusCode}');
    }
  }

  @override
  Future<List<ProviderGame>> listGames() async {
    final b = await _send((h) => _client.get(_u('/games'), headers: h));
    final list = b['games'];
    if (list is! List) throw const ProviderException(ProviderError.badResponse, 'games missing');
    return [for (final e in list) if (e is Map<String, dynamic>) ProviderGame.fromJson(e)];
  }

  @override
  Future<LaunchResult> launch(String gameId, {String lang = 'en', String? returnUrl}) async {
    final b = await _send((h) => _client.post(_u('/games/launch'), headers: h, body: jsonEncode({'gameId': gameId, 'lang': lang, 'returnUrl': ?returnUrl})));
    return LaunchResult.fromJson(b);
  }

  @override
  Future<WalletBalance> balance() async => WalletBalance.fromJson(await _send((h) => _client.get(_u('/wallet'), headers: h)));

  void close() => _client.close();
}
