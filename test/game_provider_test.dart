import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:schoolzee_flutter/bw/data/games.dart';
import 'package:schoolzee_flutter/bw/play/super_ace_game.dart';
import 'package:schoolzee_flutter/bw/provider/game_provider.dart';
import 'package:schoolzee_flutter/bw/provider/http_provider.dart';
import 'package:schoolzee_flutter/bw/provider/mock_provider.dart';
import 'package:schoolzee_flutter/bw/provider/models.dart';
import 'package:schoolzee_flutter/bw/provider/provider_game_screen.dart';
import 'package:schoolzee_flutter/bw/provider/provider_hub.dart';

HttpGameProvider _http(MockClient c, {String? token = 'tok'}) => HttpGameProvider(baseUrl: 'https://api.example.com/v1/', tokenProvider: () => token, client: c);

class _Fake implements GameProvider {
  _Fake(this.next);
  Object next; // LaunchResult or ProviderException
  int launches = 0;
  String? lastGame, lastLang, lastReturn;
  @override
  Future<LaunchResult> launch(String gameId, {String lang = 'en', String? returnUrl}) async {
    launches++;
    lastGame = gameId;
    lastLang = lang;
    lastReturn = returnUrl;
    if (next is ProviderException) throw next as ProviderException;
    return next as LaunchResult;
  }

  @override
  Future<List<ProviderGame>> listGames() async => const [];
  @override
  Future<WalletBalance> balance() async => const WalletBalance(5, 'BDT');
}

void main() {
  group('isAllowedNavigation', () {
    final launch = Uri.parse('https://games.provider.com/play?x=1');
    test('same host and subdomains pass, others do not', () {
      expect(isAllowedNavigation(Uri.parse('https://games.provider.com/a'), launch), isTrue);
      expect(isAllowedNavigation(Uri.parse('https://cdn.games.provider.com/a.js'), launch), isTrue);
      expect(isAllowedNavigation(Uri.parse('https://evilgames.provider.com.attacker.io/'), launch), isFalse);
      expect(isAllowedNavigation(Uri.parse('https://notgames.provider.com/'), launch), isFalse);
      expect(isAllowedNavigation(Uri.parse('https://other.com/'), launch), isFalse);
    });
    test('extra hosts are honoured', () {
      expect(isAllowedNavigation(Uri.parse('https://cdn.other.com/x'), launch, extraHosts: {'other.com'}), isTrue);
    });
    test('an https game never downgrades to http, and odd schemes are refused', () {
      expect(isAllowedNavigation(Uri.parse('http://games.provider.com/'), launch), isFalse);
      expect(isAllowedNavigation(Uri.parse('javascript:alert(1)'), launch), isFalse);
      expect(isAllowedNavigation(Uri.parse('file:///etc/passwd'), launch), isFalse);
      expect(isAllowedNavigation(Uri.parse('intent://x#Intent;end'), launch), isFalse);
    });
  });

  group('LaunchResult.fromJson', () {
    test('parses url, session, expiry and orientation', () {
      final r = LaunchResult.fromJson({'url': 'https://g.example.com/p?s=1', 'sessionId': 's1', 'expiresAt': '2999-01-01T00:00:00Z', 'orientation': 'landscape'});
      expect(r.kind, LaunchKind.web);
      expect(r.url!.host, 'g.example.com');
      expect(r.sessionId, 's1');
      expect(r.landscape, isTrue);
      expect(r.expired, isFalse);
      expect(LaunchResult.fromJson({'url': 'https://g.example.com/', 'expiresAt': '2000-01-01T00:00:00Z'}).expired, isTrue);
    });
    test('refuses urls that are not http(s)', () {
      for (final bad in ['javascript:alert(1)', 'file:///x', '', 'not a url', 'https://']) {
        expect(() => LaunchResult.fromJson({'url': bad}), throwsA(isA<ProviderException>().having((e) => e.error, 'error', ProviderError.badResponse)), reason: bad);
      }
    });
  });

  group('HttpGameProvider', () {
    test('lists games and sends the bearer token', () async {
      late http.Request seen;
      final p = _http(MockClient((r) async {
        seen = r;
        return http.Response(jsonEncode({'games': [{'id': 'a', 'name': 'A', 'category': 'slots', 'provider': 'x'}, {'id': 'b', 'category': 'weird'}]}), 200);
      }));
      final games = await p.listGames();
      expect(seen.url.toString(), 'https://api.example.com/v1/games'); // no double slash
      expect(seen.headers['Authorization'], 'Bearer tok');
      expect(games.map((g) => g.id), ['a', 'b']);
      expect(games[0].category, ProviderCategory.slots);
      expect(games[1].category, ProviderCategory.other);
      expect(games[1].name, 'b');
    });

    test('launch posts game, language and return url', () async {
      late Map<String, dynamic> body;
      final p = _http(MockClient((r) async {
        body = jsonDecode(r.body) as Map<String, dynamic>;
        expect(r.method, 'POST');
        return http.Response(jsonEncode({'url': 'https://g.example.com/x', 'sessionId': 'S'}), 200);
      }));
      final r = await p.launch('slot1', lang: 'bn', returnUrl: kCloseUrl);
      expect(body, {'gameId': 'slot1', 'lang': 'bn', 'returnUrl': kCloseUrl});
      expect(r.sessionId, 'S');
    });

    test('no token means no Authorization header', () async {
      late http.Request seen;
      final p = _http(MockClient((r) async {
        seen = r;
        return http.Response('{"balance":12.5,"currency":"BDT"}', 200);
      }), token: null);
      final b = await p.balance();
      expect(seen.headers.containsKey('Authorization'), isFalse);
      expect(b.amount, 12.5);
      expect(b.currency, 'BDT');
    });

    test('HTTP status codes map to typed errors', () async {
      const map = {401: ProviderError.unauthorized, 403: ProviderError.unauthorized, 402: ProviderError.insufficientFunds, 404: ProviderError.notFound, 503: ProviderError.maintenance, 500: ProviderError.unknown};
      for (final e in map.entries) {
        final p = _http(MockClient((r) async => http.Response('{}', e.key)));
        await expectLater(p.launch('x'), throwsA(isA<ProviderException>().having((x) => x.error, 'error', e.value)), reason: '${e.key}');
      }
    });

    test('network failures, timeouts and junk bodies are typed too', () async {
      await expectLater(_http(MockClient((r) async => throw http.ClientException('down'))).listGames(), throwsA(isA<ProviderException>().having((x) => x.error, 'e', ProviderError.network)));
      final slow = HttpGameProvider(baseUrl: 'https://a.b', tokenProvider: () => 't', timeout: const Duration(milliseconds: 20), client: MockClient((r) => Completer<http.Response>().future));
      await expectLater(slow.balance(), throwsA(isA<ProviderException>().having((x) => x.error, 'e', ProviderError.network)));
      await expectLater(_http(MockClient((r) async => http.Response('<html>', 200))).balance(), throwsA(isA<ProviderException>().having((x) => x.error, 'e', ProviderError.badResponse)));
      await expectLater(_http(MockClient((r) async => http.Response('{"games":5}', 200))).listGames(), throwsA(isA<ProviderException>().having((x) => x.error, 'e', ProviderError.badResponse)));
    });
  });

  group('MockGameProvider', () {
    test('lists the catalogue and launches the built-in game', () async {
      final p = MockGameProvider(latency: Duration.zero);
      expect((await p.listGames()).length, kGames.length);
      final r = await p.launch('super_ace');
      expect(r.kind, LaunchKind.internal);
      expect(r.internalGameId, 'super_ace');
      await expectLater(p.launch('nope'), throwsA(isA<ProviderException>().having((x) => x.error, 'e', ProviderError.notFound)));
    });
  });

  group('GameProviderHub', () {
    tearDown(() => GameProviderHub.debugSet(null));
    test('is off by default and serves only the listed ids', () {
      expect(GameProviderHub.enabled, isFalse);
      expect(GameProviderHub.serves('super_ace'), isFalse);
      GameProviderHub.debugSet(MockGameProvider(latency: Duration.zero), ids: {'roulette'});
      expect(GameProviderHub.serves('roulette'), isTrue);
      expect(GameProviderHub.serves('super_ace'), isFalse);
      GameProviderHub.debugSet(MockGameProvider(latency: Duration.zero));
      expect(GameProviderHub.serves('super_ace'), isTrue);
    });
    test('refreshBalance stores the provider balance', () async {
      GameProviderHub.debugSet(_Fake(LaunchResult.internal('super_ace')));
      await GameProviderHub.refreshBalance();
      expect(GameProviderHub.balance.value!.amount, 5);
    });
  });

  group('ProviderGameScreen', () {
    Widget host(Widget child) => MaterialApp(home: child);
    late ProviderWebViewHost page; // what the page inside the web view can call
    Widget fakeWeb(BuildContext c, Uri url, ProviderWebViewHost h) {
      page = h;
      return Column(children: [Text('web:${url.host}', key: const ValueKey('fake_web')), Text('allow:${h.allow(Uri.parse('https://evil.example.org/'))}')]);
    }

    testWidgets('launches, shows the web view after loading, and closes from the page', (tester) async {
      final fake = _Fake(LaunchResult.web(url: Uri.parse('https://games.example.com/play'), sessionId: 's'));
      await tester.pumpWidget(host(Builder(builder: (c) => TextButton(key: const ValueKey('open'), onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => ProviderGameScreen(game: gameById('roulette'), provider: fake, lang: 'bn', webViewBuilder: fakeWeb))), child: const Text('open')))));
      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(fake.lastGame, 'roulette');
      expect(fake.lastLang, 'bn');
      expect(fake.lastReturn, kCloseUrl);
      expect(find.text('web:games.example.com'), findsOneWidget);
      expect(find.byKey(const ValueKey('provider_loading')), findsOneWidget); // page still loading
      expect(find.text('allow:false'), findsOneWidget); // a foreign host is refused
      page.onLoading(false);
      await tester.pump();
      expect(find.byKey(const ValueKey('provider_loading')), findsNothing);
      page.onClose();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('fake_web')), findsNothing);
      expect(find.byKey(const ValueKey('open')), findsOneWidget);
    });

    testWidgets('a launch error shows a message and Try again retries', (tester) async {
      final fake = _Fake(const ProviderException(ProviderError.maintenance));
      await tester.pumpWidget(host(ProviderGameScreen(game: gameById('roulette'), provider: fake, webViewBuilder: fakeWeb)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('provider_error')), findsOneWidget);
      expect(find.textContaining('maintenance'), findsOneWidget);
      fake.next = LaunchResult.web(url: Uri.parse('https://games.example.com/p'));
      await tester.tap(find.byKey(const ValueKey('provider_retry')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(fake.launches, 2);
      expect(find.byKey(const ValueKey('provider_error')), findsNothing);
      expect(find.text('web:games.example.com'), findsOneWidget);
    });

    testWidgets('a page error after launch also shows Try again', (tester) async {
      final fake = _Fake(LaunchResult.web(url: Uri.parse('https://games.example.com/p')));
      await tester.pumpWidget(host(ProviderGameScreen(game: gameById('roulette'), provider: fake, webViewBuilder: fakeWeb)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      page.onError('boom');
      await tester.pump();
      expect(find.byKey(const ValueKey('provider_error')), findsOneWidget);
    });

    testWidgets('the mock provider opens the built-in game', (tester) async {
      await tester.pumpWidget(host(ProviderGameScreen(game: gameById('super_ace'), provider: MockGameProvider(latency: Duration.zero), webViewBuilder: fakeWeb)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SuperAceScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
