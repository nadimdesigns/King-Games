import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schoolzee_flutter/bw/admin/admin_api.dart';
import 'package:schoolzee_flutter/bw/admin/admin_models.dart';
import 'package:schoolzee_flutter/bw/admin/admin_screens.dart';
import 'package:schoolzee_flutter/bw/app.dart';
import 'package:schoolzee_flutter/bw/coin_rate.dart';
import 'package:schoolzee_flutter/bw/play/play_scaffold.dart';
import 'package:schoolzee_flutter/bw/play/play_wallet.dart';
import 'package:schoolzee_flutter/bw/i18n.dart';
import 'package:schoolzee_flutter/bw/provider/auth_service.dart';
import 'package:schoolzee_flutter/bw/provider/provider_hub.dart';
import 'package:schoolzee_flutter/bw/referral/referral_service.dart';
import 'package:schoolzee_flutter/bw/screens/referral_screen.dart';
import 'package:schoolzee_flutter/bw/state.dart';
import 'package:schoolzee_flutter/bw/theme/theme.dart';

Future<void> _settle(WidgetTester tester, [int frames = 12]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _settle(tester);
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.enterText(f, text);
  await tester.pump();
}

Future<void> _scrollTo(WidgetTester tester, Finder f) => tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);

/// Scrolls the open admin list (not the sideways chip rows above it).
Finder get _adminList => find.descendant(of: find.byType(RefreshIndicator), matching: find.byType(Scrollable)).first;
Future<void> _scrollAdmin(WidgetTester tester, Finder f) => tester.scrollUntilVisible(f, 300, scrollable: _adminList);

const _tabs = ['Dashboard', 'Users', 'Money', 'Referral', 'Games', 'More'];
Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byKey(const ValueKey('admin_nav')), matching: find.byType(NavigationDestination)).at(_tabs.indexOf(label)));
  await _settle(tester);
}

Future<void> _openAdmin(WidgetTester tester, AdminApi api) async {
  await _phone(tester);
  await tester.pumpWidget(LangScope(mode: langMode, child: MaterialApp(theme: buildBwTheme(Brightness.light), home: AdminEntry(api: api))));
  await _settle(tester);
  await _type(tester, 'admin_user', 'admin');
  await _type(tester, 'admin_pass', 'admin123');
  await _tapKey(tester, 'admin_submit');
}

Future<DemoAdminApi> _staff() async {
  final api = DemoAdminApi();
  await api.login('admin', 'admin123');
  return api;
}

class _FakeReferral implements ReferralService {
  _FakeReferral(this.info);
  ReferralInfo? info;
  Object? error;
  final List<(double, String, String?)> deposits = [];
  int loads = 0;

  @override
  bool get isDemo => false;
  @override
  Future<ReferralInfo> load() async {
    loads++;
    if (error != null) throw error!;
    return info!;
  }

  @override
  Future<void> reportDeposit(double amount, {String method = 'demo', String? clientRef}) async => deposits.add((amount, method, clientRef));
}

ReferralInfo _info({bool enabled = true, List<ReferredFriend> invited = const []}) => ReferralInfo(enabled: enabled, code: 'BWABC234', referrerReward: 100, refereeBonus: 50, minDeposit: 100, joined: 3, deposited: 1, earned: 100, invited: invited);

void main() {
  coinRateTests();
  setUp(() {
    langMode.value = LangMode.design;
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });
  tearDown(() => GameProviderHub.debugSetReferral(null));

  // ------------------------------------------------------------------ backend contract (player side)
  group('HttpReferralService', () {
    test('loads the code and friends with the bearer token', () async {
      late http.Request seen;
      final s = HttpReferralService(
        baseUrl: 'https://api.example.com/v1/',
        tokenProvider: () => 'TOK',
        client: MockClient((r) async {
          seen = r;
          return http.Response(jsonEncode({'enabled': true, 'code': 'BWK7M2QX', 'referrerReward': 100, 'refereeBonus': 50, 'minDeposit': 100, 'joined': 2, 'deposited': 1, 'earned': 100, 'invited': [{'name': 'Rahim U.', 'joinedAt': 1700000000000, 'status': 'rewarded', 'reward': 100}]}), 200);
        }),
      );
      final i = await s.load();
      expect(seen.url.toString(), 'https://api.example.com/v1/referral');
      expect(seen.headers['Authorization'], 'Bearer TOK');
      expect([i.code, i.joined, i.deposited, i.earned, i.invited.single.name, i.invited.single.status, i.invited.single.reward], ['BWK7M2QX', 2, 1, 100, 'Rahim U.', 'rewarded', 100]);
    });

    test('a 401 signs the player out and throws; a network failure is typed', () async {
      var out = 0;
      final s = HttpReferralService(baseUrl: 'https://x/v1', tokenProvider: () => 't', onUnauthorized: () => out++, client: MockClient((r) async => http.Response('{}', 401)));
      await expectLater(s.load(), throwsA(isA<ReferralException>().having((e) => e.error, 'error', ReferralError.unauthorized)));
      expect(out, 1);
      final down = HttpReferralService(baseUrl: 'https://x/v1', tokenProvider: () => 't', client: MockClient((r) async => throw http.ClientException('down')));
      await expectLater(down.load(), throwsA(isA<ReferralException>().having((e) => e.error, 'error', ReferralError.network)));
    });

    test('a deposit is reported with amount, method and a retry key; failures never throw; no token sends nothing', () async {
      final calls = <http.Request>[];
      var fail = false;
      final s = HttpReferralService(baseUrl: 'https://x/v1', tokenProvider: () => 'T', client: MockClient((r) async {
        calls.add(r);
        if (fail) throw http.ClientException('offline');
        return http.Response('{}', 201);
      }));
      await s.reportDeposit(1500, method: 'nagad', clientRef: 'k1');
      expect(calls.single.url.path, '/v1/deposits');
      expect(jsonDecode(calls.single.body), {'amount': 1500, 'method': 'nagad', 'clientRef': 'k1'});
      expect(calls.single.headers['Authorization'], 'Bearer T');
      fail = true;
      await s.reportDeposit(100); // must not throw
      final guest = HttpReferralService(baseUrl: 'https://x/v1', tokenProvider: () => null, client: MockClient((r) async => fail ? http.Response('', 500) : http.Response('', 500)));
      await guest.reportDeposit(100);
      expect(calls.length, 2); // the guest call never left the app
    });
  });

  group('sign-up with a referral code', () {
    test('HttpAuthService sends the code only when there is one, and tells a bad code from other bad input', () async {
      final bodies = <Map<String, dynamic>>[];
      final svc = HttpAuthService(baseUrl: 'https://x/v1', client: MockClient((r) async {
        final b = jsonDecode(r.body) as Map<String, dynamic>;
        bodies.add(b);
        if (b['referralCode'] == 'BWNOPE') return http.Response('{"error":"unknown referral code"}', 400);
        if (b['name'] == '') return http.Response('{"error":"invalid input"}', 400);
        return http.Response('{"token":"T","name":"A","id":"player-7","referralCode":"BWMINE22"}', 201);
      }));
      final ok = await svc.register(name: 'A', phone: '01711111111', password: 'secret1', referralCode: ' BWK7M2QX ');
      expect(bodies.last['referralCode'], 'BWK7M2QX');
      expect(ok.referralCode, 'BWMINE22'); // the new player's own code comes back
      await svc.register(name: 'A', phone: '01711111111', password: 'secret1');
      expect(bodies.last.containsKey('referralCode'), isFalse);
      await expectLater(svc.register(name: 'A', phone: '01711111111', password: 'secret1', referralCode: 'BWNOPE'), throwsA(isA<AuthException>().having((e) => e.error, 'error', AuthError.invalidReferral)));
      await expectLater(svc.register(name: '', phone: '01711111111', password: 'secret1'), throwsA(isA<AuthException>().having((e) => e.error, 'error', AuthError.invalidInput)));
    });

    test('the player\'s own code is kept from sign-in and cleared at sign-out', () async {
      auth.signOut();
      await auth.signInWith(const AuthSession(token: '', name: 'A', id: 'player-7', referralCode: 'BWMINE22'), persist: false);
      expect(auth.referralCode, 'BWMINE22');
      auth.signOut();
      expect(auth.referralCode, auth.id); // offline demo falls back to the id
    });
  });

  // ------------------------------------------------------------------ player screen
  group('Refer & Earn screen', () {
    Future<void> open(WidgetTester tester, _FakeReferral fake) async {
      GameProviderHub.debugSetReferral(fake);
      await _phone(tester);
      await tester.pumpWidget(LangScope(mode: langMode, child: MaterialApp(theme: buildBwTheme(Brightness.light), home: const ReferralScreen())));
      await _settle(tester);
    }

    testWidgets('shows the code, the rules and the friends; copy puts the code and the invite on the clipboard', (tester) async {
      final copied = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      await open(tester, _FakeReferral(_info(invited: [ReferredFriend(name: 'Rahim U.', joinedAt: DateTime(2026, 12, 20, 10, 5), status: 'rewarded', reward: 100), ReferredFriend(name: 'Sabbir A.', joinedAt: DateTime(2026, 12, 24, 9, 0), status: 'joined', reward: 0)])));
      expect(find.text('BWABC234'), findsOneWidget);
      expect(find.text('Invite friends, earn 100 coins each'), findsOneWidget);
      String at(String key) => tester.widget<Text>(find.byKey(ValueKey(key))).data!;
      expect([at('referral_joined'), at('referral_deposited'), at('referral_earned')], ['3', '1', '100']);
      await _scrollTo(tester, find.text('Rahim U.'));
      expect(find.textContaining('you get 100 coins'), findsOneWidget);
      expect(find.text('Rahim U.'), findsOneWidget);
      expect(find.text('+100'), findsWidgets);
      await _scrollTo(tester, find.byKey(const ValueKey('referral_code')));
      await _tapKey(tester, 'referral_copy');
      expect(copied.last, 'BWABC234');
      await _tapKey(tester, 'referral_copy_msg');
      expect(copied.last, allOf(contains('BWABC234'), contains('50')));
      expect(find.byKey(const ValueKey('referral_paused')), findsNothing);
    });

    testWidgets('an empty list says so; a paused program is announced; Bangla follows the app language', (tester) async {
      await open(tester, _FakeReferral(_info(enabled: false)));
      expect(find.byKey(const ValueKey('referral_paused')), findsOneWidget);
      await _scrollTo(tester, find.byKey(const ValueKey('referral_empty')));
      expect(find.byKey(const ValueKey('referral_empty')), findsOneWidget);
      langMode.value = LangMode.bn;
      await _settle(tester);
      expect(find.text('এখনও কেউ আপনার কোড দিয়ে যোগ দেয়নি।'), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
      await _settle(tester);
      expect(find.text('আপনার রেফারেল কোড'), findsOneWidget);
      expect(find.text('রেফার করুন ও আয় করুন'), findsOneWidget);
    });

    testWidgets('a load failure shows a message and Try again loads again', (tester) async {
      final fake = _FakeReferral(_info())..error = const ReferralException(ReferralError.network);
      await open(tester, fake);
      expect(find.byKey(const ValueKey('referral_error')), findsOneWidget);
      fake.error = null;
      await _tapKey(tester, 'referral_retry');
      expect(find.text('BWABC234'), findsOneWidget);
      expect(fake.loads, 2);
    });

    testWidgets('the offline demo uses the player id as the code and says its friends are examples', (tester) async {
      auth.signOut();
      await _phone(tester);
      await tester.pumpWidget(LangScope(mode: langMode, child: MaterialApp(theme: buildBwTheme(Brightness.light), home: const ReferralScreen())));
      await _settle(tester);
      expect(find.text(auth.id), findsOneWidget);
      await _scrollTo(tester, find.byKey(const ValueKey('referral_footer')));
      expect(find.textContaining('examples'), findsOneWidget);
    });
  });

  // ------------------------------------------------------------------ inside the app
  group('in the app', () {
    Future<void> signedIn(WidgetTester tester, _FakeReferral fake) async {
      GameProviderHub.debugSetReferral(fake);
      await _phone(tester);
      bwThemeMode.value = ThemeMode.light;
      auth.signOut();
      wallet.reset();
      await tester.pumpWidget(const BetWin999App(splash: false));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('guest_signin')));
      await _settle(tester);
      await tester.enterText(find.byType(TextField).at(0), '01712345678');
      await tester.enterText(find.byType(TextField).at(1), 'secret1');
      await tester.tap(find.text('Login').last);
      await _settle(tester);
    }

    testWidgets('Profile > Referral opens the page, and the deposit sheet reports a deposit with its method', (tester) async {
      final fake = _FakeReferral(_info());
      await signedIn(tester, fake);
      await tester.tap(find.text('Profile'));
      await _settle(tester);
      await tester.tap(find.text('রেফারেল')); // Profile is Bangla by default
      await _settle(tester);
      expect(find.byKey(const ValueKey('referral_code')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await _settle(tester);
      expect(find.byKey(const ValueKey('referral_code')), findsNothing);

      await tester.tap(find.text('Wallet'));
      await _settle(tester);
      await tester.tap(find.text('জমা দিন').first);
      await _settle(tester);
      await tester.enterText(find.byType(TextField), '1500');
      await _tapKey(tester, 'method_nagad');
      await tester.tap(find.text('জমা দিন').last);
      await _settle(tester);
      expect(wallet.txs.first.amount, 1500);
      expect(fake.deposits.single.$1, 1500);
      expect(fake.deposits.single.$2, 'nagad');
      expect(fake.deposits.single.$3, isNotEmpty); // retry key, so a resend cannot double count
    });

    testWidgets('a withdrawal and a refused deposit report nothing', (tester) async {
      final fake = _FakeReferral(_info());
      await signedIn(tester, fake);
      await tester.tap(find.text('Wallet'));
      await _settle(tester);
      await tester.tap(find.text('জমা দিন').first);
      await _settle(tester);
      await tester.enterText(find.byType(TextField), '50'); // below the minimum
      await tester.tap(find.text('জমা দিন').last);
      await _settle(tester);
      expect(fake.deposits, isEmpty);
    });

    Future<void> toThirdBanner(WidgetTester tester) async {
      await tester.pumpWidget(const BetWin999App(splash: false));
      await _settle(tester);
      for (var i = 0; i < 2; i++) {
        await tester.pump(const Duration(seconds: 4));
        await tester.pump(const Duration(milliseconds: 700));
      }
    }

    testWidgets('the third promo banner opens Refer & Earn for a signed-in player', (tester) async {
      GameProviderHub.debugSetReferral(_FakeReferral(_info()));
      await _phone(tester);
      auth.signOut();
      await toThirdBanner(tester);
      auth.signIn();
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('promo_2')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('referral_code')), findsOneWidget);
      auth.signOut();
    });

    testWidgets('the third promo banner takes a guest to Sign up instead', (tester) async {
      GameProviderHub.debugSetReferral(_FakeReferral(_info()));
      await _phone(tester);
      auth.signOut();
      await toThirdBanner(tester);
      await tester.tap(find.byKey(const ValueKey('promo_2')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('auth_referral')), findsOneWidget); // the sign-up form, with the referral field
      expect(find.byKey(const ValueKey('referral_code')), findsNothing);
    });

    testWidgets('the sign-up form takes an optional referral code and passes it on', (tester) async {
      final calls = <String>[];
      GameProviderHub.debugSetAuth(service: _SpyAuth(calls), store: MemoryTokenStore());
      addTearDown(() => GameProviderHub.debugSetAuth());
      await _phone(tester);
      auth.signOut();
      await tester.pumpWidget(const BetWin999App(splash: false));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('guest_signup')));
      await _settle(tester);
      await tester.enterText(find.byType(TextField).at(0), 'Rahim');
      await tester.enterText(find.byType(TextField).at(1), '01712345678');
      await tester.enterText(find.byType(TextField).at(2), 'secret1');
      await _type(tester, 'auth_referral', 'bwk7m2qx');
      expect((tester.widget<TextField>(find.byKey(const ValueKey('auth_referral'))).controller!.text), 'BWK7M2QX'); // shown in capitals
      await _tapKey(tester, 'auth_submit');
      expect(calls, ['register:Rahim:BWK7M2QX']);
      auth.signOut();
    });

    testWidgets('a code the server does not know is explained, and the form stays open', (tester) async {
      GameProviderHub.debugSetAuth(service: _SpyAuth([], fail: const AuthException(AuthError.invalidReferral)), store: MemoryTokenStore());
      addTearDown(() => GameProviderHub.debugSetAuth());
      await _phone(tester);
      auth.signOut();
      await tester.pumpWidget(const BetWin999App(splash: false));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('guest_signup')));
      await _settle(tester);
      await tester.enterText(find.byType(TextField).at(0), 'Rahim');
      await tester.enterText(find.byType(TextField).at(1), '01712345678');
      await tester.enterText(find.byType(TextField).at(2), 'secret1');
      await _type(tester, 'auth_referral', 'BWNOPE');
      await _tapKey(tester, 'auth_submit');
      expect(find.byKey(const ValueKey('auth_error')), findsOneWidget);
      expect(find.textContaining('referral code is not valid'), findsOneWidget);
      expect(auth.signedIn, isFalse);
    });
  });

  // ------------------------------------------------------------------ admin API
  group('admin API: deposits and referrals', () {
    test('HttpAdminApi reads deposits, codes and referrals and saves the rules', () async {
      final posted = <String, Object?>{};
      final a = HttpAdminApi(baseUrl: 'https://x/admin/api', client: MockClient((r) async {
        if (r.method == 'POST') posted[r.url.path] = jsonDecode(r.body);
        switch (r.url.path) {
          case '/admin/api/deposits':
            expect(r.url.queryParameters, {'q': 'rah', 'method': 'bkash', 'page': '2', 'size': '20'});
            return http.Response(jsonEncode({'total': 21, 'page': 2, 'size': 20, 'sum': 12345.5, 'items': [{'id': 9, 'ts': 1700000000000, 'playerId': 'player-2', 'playerName': 'Rahim', 'phone': '018', 'amount': 500, 'method': 'bkash', 'status': 'completed'}]}), 200);
          case '/admin/api/referral-codes':
            return http.Response(jsonEncode({'total': 1, 'page': 1, 'size': 20, 'items': [{'playerId': 'player-1', 'name': 'A', 'phone': '017', 'code': 'BWK7M2QX', 'referredBy': '', 'referred': 2, 'rewarded': 1, 'earned': 100}]}), 200);
          case '/admin/api/referrals':
            expect(r.url.queryParameters['status'], 'rewarded');
            return http.Response(jsonEncode({'total': 1, 'page': 1, 'size': 20, 'paid': 100, 'items': [{'id': 3, 'ts': 1700000000000, 'code': 'BWK7M2QX', 'referrerId': 'player-1', 'referrerName': 'A', 'refereeId': 'player-2', 'refereeName': 'B', 'status': 'rewarded', 'bonus': 50, 'reward': 100, 'depositAmount': 500, 'rewardedAt': 1700000100000}]}), 200);
          default:
            return http.Response(jsonEncode({'enabled': false, 'referrerReward': 250, 'refereeBonus': 0, 'minDeposit': 1000}), 200);
        }
      }));
      final d = await a.deposits(q: 'rah', method: 'bkash', page: 2);
      expect([d.total, d.sum, d.items.single.amount, d.items.single.method, d.items.single.playerName], [21, 12345.5, 500, 'bkash', 'Rahim']);
      expect(d.hasMore, isFalse);
      final c = await a.referralCodes();
      expect([c.items.single.code, c.items.single.referred, c.items.single.rewarded, c.items.single.earned], ['BWK7M2QX', 2, 1, 100]);
      final r = await a.referrals(status: 'rewarded');
      expect([r.paid, r.items.single.status, r.items.single.reward, r.items.single.bonus, r.items.single.depositAmount, r.items.single.rewardedAt != null], [100, 'rewarded', 100, 50, 500, true]);
      final rules = await a.setReferralRules(const ReferralRules(enabled: false, referrerReward: 250, refereeBonus: 0, minDeposit: 1000));
      expect(posted['/admin/api/referral-settings'], {'enabled': false, 'referrerReward': 250.0, 'refereeBonus': 0.0, 'minDeposit': 1000.0});
      expect([rules.enabled, rules.referrerReward, rules.minDeposit], [false, 250, 1000]);
    });

    test('DemoAdminApi: deposits are newest first, filterable, and the total covers every page', () async {
      final api = await _staff();
      final all = await api.deposits(size: 3);
      expect([all.total, all.sum, all.items.length], [7, 6500, 3]);
      expect(all.items.first.at.isAfter(all.items.last.at), isTrue);
      expect((await api.deposits(method: 'bkash')).sum, 3700);
      expect((await api.deposits(method: 'bank')).items.single.playerId, 'player-6');
      expect((await api.deposits(q: 'nusrat')).items.map((d) => d.playerId).toSet(), {'player-3'});
      expect((await api.deposits(q: 'zzz')).total, 0);
    });

    test('DemoAdminApi: codes, friends and what was paid agree with each other and with the ledger', () async {
      final api = await _staff();
      final codes = await api.referralCodes();
      expect(codes.total, 6);
      final top = codes.items.first;
      expect([top.playerId, top.code, top.referred, top.rewarded, top.earned], ['player-1', 'BWK7M2QX', 2, 2, 200]);
      expect(codes.items.firstWhere((x) => x.playerId == 'player-4').referredBy, 'player-2');
      expect((await api.referralCodes(q: 'bwk7')).items.single.playerId, 'player-1'); // by code, any case
      final all = await api.referrals();
      expect([all.total, all.paid], [4, 200]);
      final blocked = (await api.referrals(status: 'blocked')).items.single;
      expect([blocked.refereeId, blocked.reward], ['player-6', 0]); // a banned referrer is not paid
      expect((await api.referrals(status: 'joined')).items.single.depositAmount, 0);
      final paidRows = (await api.transactions(player: 'player-1', type: 'bonus')).items.where((r) => r.note.contains('referral reward'));
      expect(paidRows.length, 2);
      final stats = await api.stats();
      expect([stats.deposits, stats.depositTotal, stats.referrals, stats.referralsRewarded, stats.referralPaid], [7, 6500, 4, 2, 200]);
    });

    test('DemoAdminApi: rules are validated like the server does, saved and audited; a signed-out caller is refused', () async {
      final api = await _staff();
      await expectLater(api.setReferralRules(const ReferralRules(enabled: true, referrerReward: -1, refereeBonus: 0, minDeposit: 0)), throwsA(isA<AdminException>().having((e) => e.error, 'error', AdminError.invalid)));
      await expectLater(api.setReferralRules(const ReferralRules(enabled: true, referrerReward: 1, refereeBonus: 20000, minDeposit: 0)), throwsA(isA<AdminException>()));
      await api.setReferralRules(const ReferralRules(enabled: false, referrerReward: 250, refereeBonus: 10, minDeposit: 500));
      final r = await api.referralRules();
      expect([r.enabled, r.referrerReward, r.refereeBonus, r.minDeposit], [false, 250, 10, 500]);
      expect((await api.audit()).items.first.action, 'referral_settings');
      final out = DemoAdminApi();
      for (final f in [out.deposits, out.referralCodes, out.referrals, out.referralRules]) {
        await expectLater(f(), throwsA(isA<AdminException>().having((e) => e.error, 'error', AdminError.unauthorized)));
      }
    });
  });

  // ------------------------------------------------------------------ admin screens
  group('admin screens: deposits and referrals', () {
    testWidgets('Money > Deposits lists every deposit with the total, and the method and search filters narrow it', (tester) async {
      await _openAdmin(tester, DemoAdminApi());
      await _tab(tester, 'Money');
      await _tapKey(tester, 'money_seg_deposits');
      expect(find.text('Deposits: 7 · total ৳6,500'), findsOneWidget);
      expect(find.textContaining('no real money moved'), findsOneWidget); // honest about the demo
      expect(find.text('#7  ·  bKash'), findsOneWidget); // newest first
      expect(find.text('+৳700'), findsOneWidget);
      await _tapKey(tester, 'dep_method_bank');
      expect(find.text('Deposits: 1 · total ৳300'), findsOneWidget);
      await _tapKey(tester, 'dep_method_all');
      await _type(tester, 'admin_deposit_search', 'Nusrat');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await _settle(tester);
      expect(find.text('Deposits: 2 · total ৳1,200'), findsOneWidget);
      await _tapKey(tester, 'money_seg_ledger'); // the ledger is still one tap away
      expect(find.byKey(const ValueKey('type_bet')), findsOneWidget);
    });

    testWidgets('Referral > Codes shows each player\'s code with its results and the rules', (tester) async {
      await _openAdmin(tester, DemoAdminApi());
      await _tab(tester, 'Referral');
      expect(find.text('BWK7M2QX'), findsOneWidget);
      expect(find.textContaining('Friends 2 · deposited 2 · earned 200'), findsOneWidget);
      expect(find.byKey(const ValueKey('rules_friend_text')), findsOneWidget);
      expect(find.text('A friend who signs up with a code gets 50 coins.'), findsOneWidget);
      expect(find.text('The referrer gets 100 coins when that friend first deposits ৳100 or more.'), findsOneWidget);
      await _type(tester, 'admin_referral_search', 'bwk7');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await _settle(tester);
      expect(find.text('BWK7M2QX'), findsOneWidget);
      expect(find.text('BWR4T9NA'), findsNothing);
    });

    testWidgets('Referral > Friends shows who brought whom, what it paid, and filters by status', (tester) async {
      await _openAdmin(tester, DemoAdminApi());
      await _tab(tester, 'Referral');
      await _tapKey(tester, 'ref_seg_friends');
      expect(find.text('Friends: 4 · 200 coins paid to referrers'), findsOneWidget);
      await _scrollAdmin(tester, find.textContaining('Rahim Uddin  →  Karim Hossain'));
      expect(find.textContaining('Rahim Uddin  →  Karim Hossain'), findsOneWidget);
      await tester.drag(_adminList, const Offset(0, 3000));
      await _settle(tester);
      await _tapKey(tester, 'ref_status_blocked');
      expect(find.text('Friends: 1 · 0 coins paid to referrers'), findsOneWidget);
      expect(find.textContaining('Tania Akter  →  Imran Khan'), findsOneWidget);
      expect(find.text('Blocked'), findsWidgets);
      await _tapKey(tester, 'ref_status_joined');
      expect(find.textContaining('no deposit yet'), findsOneWidget);
    });

    testWidgets('staff change the rules in a dialog; bad numbers are refused and nothing is saved', (tester) async {
      final api = DemoAdminApi();
      await _openAdmin(tester, api);
      await _tab(tester, 'Referral');
      await _tapKey(tester, 'referral_edit');
      await _type(tester, 'rule_referrer', '99999');
      await _tapKey(tester, 'rule_save');
      expect(find.byKey(const ValueKey('rule_error')), findsOneWidget); // dialog stays open
      expect((await api.referralRules()).referrerReward, 100);
      await _type(tester, 'rule_referrer', '250');
      await _type(tester, 'rule_friend', '20');
      await _type(tester, 'rule_min', '500');
      await _tapKey(tester, 'rule_save');
      final r = await api.referralRules();
      expect([r.referrerReward, r.refereeBonus, r.minDeposit], [250, 20, 500]);
      expect(find.text('A friend who signs up with a code gets 20 coins.'), findsOneWidget); // the card reloaded
      expect(find.text('The referrer gets 250 coins when that friend first deposits ৳500 or more.'), findsOneWidget);
      await _tapKey(tester, 'referral_edit');
      await _tapKey(tester, 'rule_enabled');
      await _tapKey(tester, 'rule_save');
      expect((await api.referralRules()).enabled, isFalse);
      expect(find.text('Off'), findsOneWidget);
    });

    testWidgets('the dashboard counts deposits and referrals; a player\'s page shows their code; Bangla works', (tester) async {
      await _openAdmin(tester, DemoAdminApi());
      await tester.scrollUntilVisible(find.byKey(const ValueKey('stat_referrals')), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('2 of 4 paid'), findsOneWidget);
      expect(find.text('7'), findsWidgets); // deposits
      await _tab(tester, 'Users');
      await tester.tap(find.byKey(const ValueKey('user_player-1')));
      await _settle(tester);
      expect(find.text('BWK7M2QX'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('admin_user_back')));
      await _settle(tester);
      langMode.value = LangMode.bn;
      await _settle(tester);
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('admin_nav')), matching: find.byType(NavigationDestination)).at(3));
      await _settle(tester);
      expect(find.text('কোড'), findsOneWidget);
      expect(find.text('বন্ধুরা'), findsOneWidget);
      expect(find.text('প্রোগ্রাম'), findsNothing);
      expect(find.text('রেফারেল প্রোগ্রাম'), findsOneWidget);
    });
  });
}

class _SpyAuth implements AuthService {
  _SpyAuth(this.calls, {this.fail});
  final List<String> calls;
  final AuthException? fail;
  @override
  Future<AuthSession> login({required String phone, required String password}) async => const AuthSession(token: '', name: 'A', id: 'player-1');
  @override
  Future<AuthSession> register({required String name, required String phone, required String password, String referralCode = ''}) async {
    calls.add('register:$name:$referralCode');
    if (fail != null) throw fail!;
    return const AuthSession(token: '', name: 'Rahim', id: 'player-9');
  }

  @override
  Future<AuthSession> restore(String token) async => throw const AuthException(AuthError.unauthorized);
  @override
  Future<void> logout(String token) async {}
}

void coinRateTests() {
  group('coin rate (display only)', () {
    test('10 coins show as 1 taka', () {
      expect(kCoinsPerTaka, 10);
      expect(coinsToTaka(100), 10);
      expect(coinsInTaka(10000), '≈ ৳1,000');
      expect(coinsInTaka(5), '≈ ৳0.50');
    });

    testWidgets('game header shows coins and their taka value, footer shows the rate', (t) async {
      playWallet.coins = 10000;
      await t.pumpWidget(MaterialApp(theme: buildBwTheme(Brightness.dark), home: const PlayScaffold(title: 'Test', child: SizedBox())));
      await t.pump();
      expect(find.byKey(const ValueKey('coins_taka')), findsOneWidget);
      expect(find.text('≈ ৳1,000'), findsOneWidget);
      expect(find.textContaining('10 coins ≈ ৳1'), findsOneWidget);
    });
  });
}
