import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Sign-in against the app's own backend. The result is a session token for THAT backend; it is not a provider key.

enum AuthError { invalidCredentials, accountBanned, phoneTaken, tooManyAttempts, invalidInput, invalidReferral, unauthorized, network, unknown }

class AuthException implements Exception {
  const AuthException(this.error, [this.message = '']);
  final AuthError error;
  final String message;
  @override
  String toString() => 'AuthException(${error.name}${message.isEmpty ? '' : ': $message'})';
}

class AuthSession {
  const AuthSession({required this.token, required this.name, required this.id, this.referralCode = ''});

  /// Empty in the offline demo (nothing to send to a server).
  final String token;
  final String name;
  final String id;

  /// The player's own code to share with friends (empty when the backend did not send one).
  final String referralCode;

  factory AuthSession.fromJson(Map<String, dynamic> j, {String? token}) {
    final t = token ?? '${j['token'] ?? ''}';
    if (t.isEmpty) throw const AuthException(AuthError.unknown, 'no token in the response');
    return AuthSession(token: t, name: '${j['name'] ?? ''}', id: '${j['id'] ?? ''}', referralCode: '${j['referralCode'] ?? ''}');
  }
}

abstract class AuthService {
  Future<AuthSession> login({required String phone, required String password});
  /// [referralCode] is optional: the code of the friend who invited this player.
  Future<AuthSession> register({required String name, required String phone, required String password, String referralCode = ''});

  /// Check a stored token is still good and return the player behind it. Throws [AuthError.unauthorized] when it is not.
  Future<AuthSession> restore(String token);

  /// Best effort: tell the server this token is finished.
  Future<void> logout(String token);
}

/// The offline demo: accepts anything the form already validated, talks to no one.
class LocalAuthService implements AuthService {
  const LocalAuthService();
  @override
  Future<AuthSession> login({required String phone, required String password}) async => const AuthSession(token: '', name: '', id: '');
  @override
  Future<AuthSession> register({required String name, required String phone, required String password, String referralCode = ''}) async => AuthSession(token: '', name: name, id: '');
  @override
  Future<AuthSession> restore(String token) async => throw const AuthException(AuthError.unauthorized);
  @override
  Future<void> logout(String token) async {}
}

/// Contract (JSON):
///   POST {base}/auth/login     <- {"phone","password"}          -> {"token","name","id"}   401 wrong, 403 banned, 429 too many tries
///   POST {base}/auth/register  <- {"name","phone","password","referralCode"?}   -> {"token","name","id","referralCode"}   409 phone taken, 400 bad input or unknown code
///   GET  {base}/me             (Bearer)                          -> {"name","id","referralCode"}   401 token not valid
///   POST {base}/auth/logout    (Bearer)                          -> 200/204
class HttpAuthService implements AuthService {
  HttpAuthService({required this.baseUrl, http.Client? client, this.timeout = const Duration(seconds: 15)}) : _client = client ?? http.Client();
  final String baseUrl;
  final Duration timeout;
  final http.Client _client;

  Uri _u(String path) => Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}$path');

  Future<http.Response> _call(Future<http.Response> Function() f) async {
    try {
      return await f().timeout(timeout);
    } on TimeoutException {
      throw const AuthException(AuthError.network, 'timeout');
    } on http.ClientException catch (e) {
      throw AuthException(AuthError.network, e.message);
    }
  }

  Map<String, dynamic> _json(http.Response r) {
    try {
      final b = jsonDecode(utf8.decode(r.bodyBytes));
      if (b is Map<String, dynamic>) return b;
    } catch (_) {}
    throw const AuthException(AuthError.unknown, 'not a JSON object');
  }

  Never _fail(http.Response r, {required bool login}) {
    switch (r.statusCode) {
      case 400:
        var said = '';
        try {
          said = '${(jsonDecode(utf8.decode(r.bodyBytes)) as Map)['error'] ?? ''}';
        } catch (_) {}
        throw AuthException(said.contains('referral') ? AuthError.invalidReferral : AuthError.invalidInput, said);
      case 401:
        throw AuthException(login ? AuthError.invalidCredentials : AuthError.unauthorized);
      case 403:
        throw const AuthException(AuthError.accountBanned);
      case 409:
        throw const AuthException(AuthError.phoneTaken);
      case 429:
        throw const AuthException(AuthError.tooManyAttempts);
      default:
        throw AuthException(AuthError.unknown, 'HTTP ${r.statusCode}');
    }
  }

  Future<AuthSession> _credentials(String path, Map<String, String> body, {required bool login}) async {
    final r = await _call(() => _client.post(_u(path), headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'}, body: jsonEncode(body)));
    if (r.statusCode != 200 && r.statusCode != 201) _fail(r, login: login);
    return AuthSession.fromJson(_json(r));
  }

  @override
  Future<AuthSession> login({required String phone, required String password}) => _credentials('/auth/login', {'phone': phone, 'password': password}, login: true);

  @override
  Future<AuthSession> register({required String name, required String phone, required String password, String referralCode = ''}) =>
      _credentials('/auth/register', {'name': name, 'phone': phone, 'password': password, if (referralCode.trim().isNotEmpty) 'referralCode': referralCode.trim()}, login: false);

  @override
  Future<AuthSession> restore(String token) async {
    final r = await _call(() => _client.get(_u('/me'), headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'}));
    if (r.statusCode != 200) _fail(r, login: false);
    return AuthSession.fromJson(_json(r), token: token);
  }

  @override
  Future<void> logout(String token) async {
    await _call(() => _client.post(_u('/auth/logout'), headers: {'Authorization': 'Bearer $token'}));
  }
}

/// Where the session token is kept between launches.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class MemoryTokenStore implements TokenStore {
  String? _t;
  @override
  Future<String?> read() async => _t;
  @override
  Future<void> write(String token) async => _t = token;
  @override
  Future<void> clear() async => _t = null;
}

/// Android Keystore / iOS Keychain backed.
class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? s]) : _s = s ?? const FlutterSecureStorage();
  static const _key = 'king_session_token';
  final FlutterSecureStorage _s;

  @override
  Future<String?> read() async {
    try {
      return await _s.read(key: _key);
    } catch (_) {
      return null; // unreadable storage means "not signed in", never a crash
    }
  }

  @override
  Future<void> write(String token) async {
    try {
      await _s.write(key: _key, value: token);
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      await _s.delete(key: _key);
    } catch (_) {}
  }
}
