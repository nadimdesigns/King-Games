import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schoolzee_flutter/bw/app.dart';
import 'package:schoolzee_flutter/bw/i18n.dart';
import 'package:schoolzee_flutter/bw/provider/auth_service.dart';
import 'package:schoolzee_flutter/bw/provider/http_provider.dart';
import 'package:schoolzee_flutter/bw/provider/models.dart';
import 'package:schoolzee_flutter/bw/provider/provider_hub.dart';
import 'package:schoolzee_flutter/bw/state.dart';

class _FakeAuth implements AuthService {
  AuthSession? session = const AuthSession(token: 'T1', name: 'Rahim', id: 'player-9');
  AuthException? failWith;
  final List<String> calls = [];
  final List<String> loggedOut = [];
  AuthSession? restoreResult;
  Object? restoreError;

  @override
  Future<AuthSession> login({required String phone, required String password}) async {
    calls.add('login:$phone:$password');
    if (failWith != null) throw failWith!;
    return session!;
  }

  @override
  Future<AuthSession> register({required String name, required String phone, required String password, String referralCode = ''}) async {
    calls.add('register:$name:$phone${referralCode.isEmpty ? '' : ':$referralCode'}');
    if (failWith != null) throw failWith!;
    return session!;
  }

  @override
  Future<AuthSession> restore(String token) async {
    calls.add('restore:$token');
    if (restoreError != null) throw restoreError!;
    return restoreResult ?? AuthSession(token: token, name: 'Back Again', id: 'player-3');
  }

  @override
  Future<void> logout(String token) async => loggedOut.add(token);
}

HttpAuthService _svc(MockClient c) => HttpAuthService(baseUrl: 'https://api.example.com/v1/', client: c);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  late _FakeAuth fake;
  late MemoryTokenStore store;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    fake = _FakeAuth();
    store = MemoryTokenStore();
    GameProviderHub.debugSetAuth(service: fake, store: store);
    auth.signOut();
    auth.sessionExpired = false;
  });
  tearDown(() {
    auth.signOut();
    auth.sessionExpired = false;
    GameProviderHub.debugSetAuth();
    GameProviderHub.debugSet(null);
    GameProviderHub.sessionToken = null;
  });

  group('HttpAuthService', () {
    test('login and register post JSON and return the session', () async {
      final seen = <http.Request>[];
      final s = _svc(MockClient((r) async {
        seen.add(r);
        return http.Response(jsonEncode({'token': 'abc', 'name': 'Rahim', 'id': 'player-2'}), r.url.path.endsWith('register') ? 201 : 200);
      }));
      final a = await s.login(phone: '01712345678', password: 'secret1');
      final b = await s.register(name: 'Rahim', phone: '01712345678', password: 'secret1');
      expect(seen[0].url.toString(), 'https://api.example.com/v1/auth/login');
      expect(jsonDecode(seen[0].body), {'phone': '01712345678', 'password': 'secret1'});
      expect(jsonDecode(seen[1].body), {'name': 'Rahim', 'phone': '01712345678', 'password': 'secret1'});
      expect((a.token, a.name, a.id), ('abc', 'Rahim', 'player-2'));
      expect(b.token, 'abc');
    });

    test('status codes become typed errors (401 means wrong password on login, expired on restore)', () async {
      Future<AuthError> run(int code, Future<void> Function(HttpAuthService) f) async {
        try {
          await f(_svc(MockClient((r) async => http.Response('{}', code))));
        } on AuthException catch (e) {
          return e.error;
        }
        fail('did not throw');
      }

      expect(await run(401, (s) => s.login(phone: '1', password: 'x')), AuthError.invalidCredentials);
      expect(await run(403, (s) => s.login(phone: '1', password: 'x')), AuthError.accountBanned);
      expect(await run(429, (s) => s.login(phone: '1', password: 'x')), AuthError.tooManyAttempts);
      expect(await run(409, (s) => s.register(name: 'a', phone: '1', password: 'x')), AuthError.phoneTaken);
      expect(await run(400, (s) => s.register(name: 'a', phone: '1', password: 'x')), AuthError.invalidInput);
      expect(await run(401, (s) => s.restore('old')), AuthError.unauthorized);
      expect(await run(500, (s) => s.login(phone: '1', password: 'x')), AuthError.unknown);
    });

    test('network trouble, junk and a missing token are errors, never a session', () async {
      await expectLater(_svc(MockClient((r) async => throw http.ClientException('down'))).login(phone: '1', password: 'x'), throwsA(isA<AuthException>().having((e) => e.error, 'e', AuthError.network)));
      await expectLater(_svc(MockClient((r) async => http.Response('<html>', 200))).login(phone: '1', password: 'x'), throwsA(isA<AuthException>()));
      await expectLater(_svc(MockClient((r) async => http.Response('{"name":"x"}', 200))).login(phone: '1', password: 'x'), throwsA(isA<AuthException>()));
    });

    test('restore sends the bearer token and keeps it', () async {
      late http.Request seen;
      final s = _svc(MockClient((r) async {
        seen = r;
        return http.Response('{"name":"Rahim","id":"p2"}', 200);
      }));
      final r = await s.restore('tok');
      expect(seen.headers['Authorization'], 'Bearer tok');
      expect(r.token, 'tok');
      expect(r.name, 'Rahim');
    });
  });

  group('AuthState', () {
    test('signInWith keeps the token for the provider and in storage', () async {
      await auth.signInWith(const AuthSession(token: 'T1', name: 'rahim khan', id: 'player-9'));
      expect(auth.signedIn, isTrue);
      expect(auth.name, 'RAHIM KHAN');
      expect(auth.id, 'player-9');
      expect(auth.token, 'T1');
      expect(GameProviderHub.sessionToken, 'T1');
      expect(await store.read(), 'T1');
    });

    test('signOut clears everything and tells the server', () async {
      await auth.signInWith(const AuthSession(token: 'T1', name: 'a', id: 'b'));
      auth.signOut();
      expect(auth.signedIn, isFalse);
      expect(auth.token, isNull);
      expect(GameProviderHub.sessionToken, isNull);
      expect(GameProviderHub.balance.value, isNull);
      expect(await store.read(), isNull);
      await Future<void>.delayed(Duration.zero);
      expect(fake.loggedOut, ['T1']);
      expect(auth.sessionExpired, isFalse);
    });

    test('the server rejecting the token (401) signs the player out and flags it', () async {
      await auth.signInWith(const AuthSession(token: 'T1', name: 'a', id: 'b'));
      final p = HttpGameProvider(baseUrl: 'https://a.b', tokenProvider: () => auth.token, onUnauthorized: () => GameProviderHub.onUnauthorized?.call(), client: MockClient((r) async => http.Response('{}', 401)));
      await expectLater(p.listGames(), throwsA(isA<ProviderException>().having((e) => e.error, 'e', ProviderError.unauthorized)));
      expect(auth.signedIn, isFalse);
      expect(auth.sessionExpired, isTrue);
      expect(await store.read(), isNull);
      expect(fake.loggedOut, isEmpty); // the server already ended it, no point calling logout
    });

    test('offline demo sign-in still works with no token', () {
      auth.signIn(displayName: 'zed');
      expect(auth.signedIn, isTrue);
      expect(auth.token, isNull);
    });

    test('restore signs in with a saved token that the server accepts', () async {
      await store.write('SAVED');
      await auth.restore();
      expect(auth.signedIn, isTrue);
      expect(auth.token, 'SAVED');
      expect(auth.name, 'BACK AGAIN');
      expect(fake.calls, ['restore:SAVED']);
    });

    test('restore deletes a token the server rejects, but keeps it when the network is down', () async {
      await store.write('OLD');
      fake.restoreError = const AuthException(AuthError.unauthorized);
      await auth.restore();
      expect(auth.signedIn, isFalse);
      expect(await store.read(), isNull);

      await store.write('KEEP');
      fake.restoreError = const AuthException(AuthError.network);
      await auth.restore();
      expect(auth.signedIn, isFalse);
      expect(await store.read(), 'KEEP');
    });

    test('restore does nothing when there is no token', () async {
      await auth.restore();
      expect(fake.calls, isEmpty);
      expect(auth.signedIn, isFalse);
    });
  });

  group('login screen', () {
    Future<void> pumpApp(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      langMode.value = LangMode.en;
      await tester.pumpWidget(const BetWin999App(splash: false));
      await _settle(tester);
    }

    Future<void> fillAndSubmit(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('guest_signin')));
      await _settle(tester);
      await tester.enterText(find.byType(TextField).at(0), '01712345678');
      await tester.enterText(find.byType(TextField).at(1), 'secret1');
      await tester.tap(find.byKey(const ValueKey('auth_submit')));
      await _settle(tester);
    }

    testWidgets('logging in calls the service and signs in with its token', (tester) async {
      await pumpApp(tester);
      await fillAndSubmit(tester);
      expect(fake.calls, ['login:01712345678:secret1']);
      expect(auth.signedIn, isTrue);
      expect(GameProviderHub.sessionToken, 'T1');
      expect(auth.name, 'RAHIM');
    });

    testWidgets('a wrong password shows the message and stays on the sheet', (tester) async {
      fake.failWith = const AuthException(AuthError.invalidCredentials);
      await pumpApp(tester);
      await fillAndSubmit(tester);
      expect(auth.signedIn, isFalse);
      expect(find.byKey(const ValueKey('auth_error')), findsOneWidget);
      expect(find.text('Wrong phone number or password'), findsOneWidget);
      expect(GameProviderHub.sessionToken, isNull);
    });

    testWidgets('a suspended account sees why and is not signed in', (tester) async {
      fake.failWith = const AuthException(AuthError.accountBanned);
      await pumpApp(tester);
      await fillAndSubmit(tester);
      expect(auth.signedIn, isFalse);
      expect(find.text('This account has been suspended. Contact support.'), findsOneWidget);
    });

    testWidgets('registering passes the name and phone', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const ValueKey('guest_signup')));
      await _settle(tester);
      await tester.enterText(find.byType(TextField).at(0), 'Rahim');
      await tester.enterText(find.byType(TextField).at(1), '01712345678');
      await tester.enterText(find.byType(TextField).at(2), 'secret1');
      await tester.tap(find.byKey(const ValueKey('auth_submit')));
      await _settle(tester);
      expect(fake.calls, ['register:Rahim:01712345678']);
      expect(auth.signedIn, isTrue);
    });

    testWidgets('an expired session shows a note above the Sign in / Sign up buttons', (tester) async {
      await auth.signInWith(const AuthSession(token: 'T1', name: 'a', id: 'b'));
      await pumpApp(tester);
      expect(find.byKey(const ValueKey('session_expired')), findsNothing);
      auth.signOut(expired: true);
      await _settle(tester);
      expect(find.byKey(const ValueKey('session_expired')), findsOneWidget);
    });
  });
}
