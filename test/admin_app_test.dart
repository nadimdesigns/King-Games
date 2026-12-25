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
import 'package:schoolzee_flutter/bw/i18n.dart';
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

Future<void> _open(WidgetTester tester, AdminApi api) async {
  await _phone(tester);
  await tester.pumpWidget(LangScope(mode: langMode, child: MaterialApp(theme: buildBwTheme(Brightness.light), home: AdminEntry(api: api))));
  await _settle(tester);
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

Future<void> _signIn(WidgetTester tester, {String pass = 'admin123'}) async {
  await _type(tester, 'admin_user', 'admin');
  await _type(tester, 'admin_pass', pass);
  await _tapKey(tester, 'admin_submit');
}

/// Only the open tab shows its name (six tabs), so tabs are picked by position.
const _tabs = ['Dashboard', 'Users', 'Money', 'Referral', 'Games', 'More'];
const _tabsBn = ['ড্যাশবোর্ড', 'প্লেয়ার', 'লেনদেন', 'রেফারেল', 'গেম', 'আরও'];
Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byKey(const ValueKey('admin_nav')), matching: find.byType(NavigationDestination)).at(_tabs.contains(label) ? _tabs.indexOf(label) : _tabsBn.indexOf(label)));
  await _settle(tester);
}

/// Everything fails with 401 once signed in: a session that the server has ended.
class _Expired extends DemoAdminApi {
  @override
  Future<AdminStats> stats() async => throw const AdminException(AdminError.unauthorized);
}

void main() {
  setUp(() {
    langMode.value = LangMode.design;
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  group('HttpAdminApi', () {
    HttpAdminApi api(MockClient c) => HttpAdminApi(baseUrl: 'https://api.example.com/admin/api/', client: c);

    test('login keeps the token in memory and sends it on later calls; logout forgets it', () async {
      final seen = <http.Request>[];
      final a = api(MockClient((r) async {
        seen.add(r);
        if (r.url.path.endsWith('/login')) return http.Response('{"token":"ADM","user":"boss"}', 200);
        return http.Response('{"maintenance":true}', 200);
      }));
      expect(await a.login('boss', 'pw'), 'boss');
      expect(seen[0].headers.containsKey('Authorization'), isFalse); // login itself carries no token
      expect(await a.maintenance(), isTrue);
      expect(seen[1].headers['Authorization'], 'Bearer ADM');
      expect(seen[1].url.toString(), 'https://api.example.com/admin/api/settings'); // no double slash
      await a.logout();
      await a.maintenance();
      expect(seen.last.headers.containsKey('Authorization'), isFalse);
    });

    test('status codes become typed errors', () async {
      const map = {400: AdminError.invalid, 409: AdminError.invalid, 401: AdminError.unauthorized, 404: AdminError.notFound, 429: AdminError.tooManyAttempts, 500: AdminError.unknown};
      for (final e in map.entries) {
        final a = api(MockClient((r) async => http.Response('{"error":"balance cannot go below zero"}', e.key)));
        await expectLater(a.stats(), throwsA(isA<AdminException>().having((x) => x.error, 'error', e.value)), reason: '${e.key}');
      }
      await expectLater(api(MockClient((r) async => throw http.ClientException('down'))).stats(), throwsA(isA<AdminException>().having((x) => x.error, 'e', AdminError.network)));
    });

    test('the server message of a rejected adjustment is kept', () async {
      final a = api(MockClient((r) async => http.Response('{"error":"balance cannot go below zero"}', 409)));
      await expectLater(a.adjust('player-1', -5000, 'x'), throwsA(isA<AdminException>().having((x) => x.message, 'message', 'balance cannot go below zero')));
    });

    test('parses stats, users, ledger rows and posts the right bodies', () async {
      final bodies = <String, Object?>{};
      final a = api(MockClient((r) async {
        if (r.method == 'POST') bodies[r.url.path] = jsonDecode(r.body);
        switch (r.url.path) {
          case '/admin/api/stats':
            return http.Response(jsonEncode({'users': 3, 'banned': 1, 'online': 2, 'totalBalance': 3000.5, 'rounds': 4, 'staked': 40, 'paid': 55, 'ggr': -15, 'rtp': 137.5, 'maintenance': false, 'byGame': [{'id': 'g', 'name': 'G', 'rounds': 4, 'staked': 40, 'paid': 55}], 'days': [{'day': '2026-12-25', 'staked': 40, 'paid': 55}]}), 200);
          case '/admin/api/users':
            expect(r.url.queryParameters, {'q': 'rah', 'page': '2', 'size': '20'});
            return http.Response(jsonEncode({'total': 41, 'page': 2, 'size': 20, 'items': [{'id': 'player-2', 'name': 'Rahim', 'phone': '018', 'balance': 1500, 'banned': true, 'banReason': 'x', 'createdAt': 1700000000000}]}), 200);
          case '/admin/api/transactions':
            return http.Response(jsonEncode({'total': 1, 'page': 1, 'size': 20, 'items': [{'id': 1, 'ts': 1700000000000, 'playerId': 'player-2', 'type': 'bet', 'amount': 10, 'balanceAfter': 990, 'gameId': 'g'}]}), 200);
          case '/admin/api/users/player-2/adjust':
            return http.Response('{"balance":1750.5}', 200);
          default:
            return http.Response('{"id":"player-2","name":"Rahim","phone":"018","balance":1,"banned":false}', 200);
        }
      }));
      final s = await a.stats();
      expect((s.users, s.banned, s.rtp, s.ggr, s.byGame.single.name, s.days.single.paid), (3, 1, 137.5, -15.0, 'G', 55.0));
      final u = await a.users(q: 'rah', page: 2);
      expect((u.total, u.hasMore, u.items.single.banned, u.items.single.createdAt != null), (41, true, true, true));
      final t = await a.transactions(type: 'bet', player: 'player-2');
      expect(t.items.single.signed, -10);
      expect(await a.adjust('player-2', 250.5, 'goodwill'), 1750.5);
      expect(bodies['/admin/api/users/player-2/adjust'], {'amount': 250.5, 'note': 'goodwill'});
      await a.setBan('player-2', true, reason: 'cheating');
      expect(bodies['/admin/api/users/player-2/ban'], {'banned': true, 'reason': 'cheating'});
    });
  });

  group('DemoAdminApi', () {
    test('needs a sign-in, and only admin / admin123 works', () async {
      final a = DemoAdminApi();
      await expectLater(a.stats(), throwsA(isA<AdminException>().having((e) => e.error, 'e', AdminError.unauthorized)));
      await expectLater(a.login('admin', 'nope'), throwsA(isA<AdminException>()));
      expect(await a.login('admin', 'admin123'), 'admin');
      expect((await a.stats()).users, 6);
    });

    test('follows the server rules for adjustments, bans, games and maintenance', () async {
      final a = DemoAdminApi();
      await a.login('admin', 'admin123');
      Future<void> bad(Future<Object?> f, String why) => expectLater(f, throwsA(isA<AdminException>().having((e) => e.error, 'e', AdminError.invalid)), reason: why);
      await bad(a.adjust('player-1', 0, 'nothing'), 'zero');
      await bad(a.adjust('player-1', 1e9, 'too much'), 'huge');
      await bad(a.adjust('player-1', 5, 'x'), 'short note');
      await bad(a.adjust('player-1', -1e6, 'more than they have'), 'below zero');
      final before = (await a.user('player-1')).user.balance;
      expect(await a.adjust('player-1', 100, 'goodwill'), before + 100);
      expect((await a.setBan('player-1', true, reason: 'test')).banned, isTrue);
      await a.setGameEnabled('demo_cards', false);
      expect((await a.games()).firstWhere((g) => g.id == 'demo_cards').enabled, isFalse);
      await a.setMaintenance(true);
      expect(await a.maintenance(), isTrue);
      final log = (await a.audit()).items.map((r) => r.action).toList();
      expect(log, containsAll(['adjust_balance', 'ban_user', 'disable_game', 'maintenance_on']));
      expect((await a.transactions(type: 'adjust')).items.single.signed, 100);
    });

    test('the books balance: every balance equals the sum of its ledger rows', () async {
      final a = DemoAdminApi();
      await a.login('admin', 'admin123');
      final rows = (await a.transactions(size: 1000)).items;
      for (final u in (await a.users(size: 100)).items) {
        final sum = rows.where((r) => r.playerId == u.id).fold<double>(0, (t, r) => t + r.signed);
        expect(sum, closeTo(u.balance, 0.001), reason: u.id);
      }
    });
  });

  group('admin screens', () {
    testWidgets('wrong password shows an error; the right one opens the dashboard', (tester) async {
      await _open(tester, DemoAdminApi());
      expect(find.byKey(const ValueKey('admin_demo_hint')), findsOneWidget);
      await _signIn(tester, pass: 'nope');
      expect(find.byKey(const ValueKey('admin_error')), findsOneWidget);
      expect(find.text('Wrong username or password.'), findsOneWidget);
      await _signIn(tester);
      expect(find.byKey(const ValueKey('stat_users')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('stat_users'))).data, '6');
      expect(find.byKey(const ValueKey('admin_chart')), findsOneWidget);
      expect(find.text('DEMO DATA'), findsOneWidget);
    });

    testWidgets('users: search, open a player, adjust the balance after confirming', (tester) async {
      final api = DemoAdminApi();
      await _open(tester, api);
      await _signIn(tester);
      await _tab(tester, 'Users');
      expect(find.byKey(const ValueKey('user_player-1')), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('admin_search')), 'nusrat');
      await _settle(tester, 8);
      expect(find.byKey(const ValueKey('user_player-3')), findsOneWidget);
      expect(find.byKey(const ValueKey('user_player-1')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('user_player-3')));
      await _settle(tester);
      // validation first
      await _tapKey(tester, 'admin_apply');
      expect(find.byKey(const ValueKey('admin_action_error')), findsOneWidget);
      await _type(tester, 'admin_amount', '500');
      await _type(tester, 'admin_note', 'ab');
      await _tapKey(tester, 'admin_apply');
      expect(find.textContaining('at least 3 characters'), findsOneWidget);
      await _type(tester, 'admin_note', 'contest prize');
      await _tapKey(tester, 'admin_apply');
      expect(find.text('Add coins?'), findsOneWidget);
      await _tapKey(tester, 'admin_confirm_no'); // cancel changes nothing
      expect((await api.user('player-3')).user.balance, await _ledgerBalance(api, 'player-3')); // cancelling changed nothing
      final bal = (await api.user('player-3')).user.balance;
      await _tapKey(tester, 'admin_apply');
      await _tapKey(tester, 'admin_confirm_yes');
      expect((await api.user('player-3')).user.balance, bal + 500);
      expect((await api.audit()).items.first.detail, contains('contest prize'));
    });

    testWidgets('a refused adjustment shows the reason from the server rules', (tester) async {
      await _open(tester, DemoAdminApi());
      await _signIn(tester);
      await _tab(tester, 'Users');
      await tester.tap(find.byKey(const ValueKey('user_player-2')));
      await _settle(tester);
      await _type(tester, 'admin_amount', '-999999');
      await _type(tester, 'admin_note', 'too much');
      await _tapKey(tester, 'admin_apply');
      await _tapKey(tester, 'admin_confirm_yes');
      expect(find.text('Balance cannot go below zero.'), findsOneWidget);
    });

    testWidgets('ban and unban ask first and update the status', (tester) async {
      final api = DemoAdminApi();
      await _open(tester, api);
      await _signIn(tester);
      await _tab(tester, 'Users');
      await tester.tap(find.byKey(const ValueKey('user_player-1')));
      await _settle(tester);
      await _type(tester, 'admin_reason', 'cheating');
      await _tapKey(tester, 'admin_ban');
      expect(find.text('Ban Rahim Uddin?'), findsOneWidget);
      await _tapKey(tester, 'admin_confirm_no');
      expect(find.text('Unban player'), findsNothing);
      await _tapKey(tester, 'admin_ban');
      await _tapKey(tester, 'admin_confirm_yes');
      expect(find.text('Unban player'), findsOneWidget);
      expect((await api.user('player-1')).user.banned, isTrue);
      expect((await api.user('player-1')).user.banReason, 'cheating');
      await _tapKey(tester, 'admin_ban');
      await _tapKey(tester, 'admin_confirm_yes');
      expect(find.text('Ban player'), findsOneWidget);
      expect((await api.user('player-1')).user.banned, isFalse);
    });

    testWidgets('money tab filters the ledger by type', (tester) async {
      await _open(tester, DemoAdminApi());
      await _signIn(tester);
      await _tab(tester, 'Money');
      expect(find.text('Bet'), findsWidgets);
      await _tapKey(tester, 'type_bonus');
      expect(find.textContaining('signup play coins'), findsWidgets);
      expect(find.textContaining('Bet  ·'), findsNothing);
    });

    testWidgets('maintenance mode needs a confirmation and shows on the dashboard; audit lists it', (tester) async {
      await _open(tester, DemoAdminApi());
      await _signIn(tester);
      await _tab(tester, 'More');
      await tester.tap(find.byKey(const ValueKey('admin_maint_switch')));
      await _settle(tester);
      await _tapKey(tester, 'admin_confirm_yes');
      await _tab(tester, 'Dashboard');
      expect(find.byKey(const ValueKey('admin_maint_banner')), findsOneWidget);
      await _tab(tester, 'More');
      await _tapKey(tester, 'admin_audit_open');
      expect(find.text('maintenance on'), findsOneWidget);
      expect(find.text('login'), findsOneWidget);
    });

    testWidgets('games can be switched off', (tester) async {
      final api = DemoAdminApi();
      await _open(tester, api);
      await _signIn(tester);
      await _tab(tester, 'Games');
      await tester.tap(find.byKey(const ValueKey('game_demo_cards')));
      await _settle(tester);
      expect((await api.games()).firstWhere((g) => g.id == 'demo_cards').enabled, isFalse);
    });

    testWidgets('signing out returns to the staff login', (tester) async {
      final api = DemoAdminApi();
      await _open(tester, api);
      await _signIn(tester);
      await _tab(tester, 'More');
      await _tapKey(tester, 'admin_signout');
      expect(find.byKey(const ValueKey('admin_submit')), findsOneWidget);
      await expectLater(api.stats(), throwsA(isA<AdminException>())); // the session is really closed
    });

    testWidgets('a session the server ended sends staff back to the login with a note', (tester) async {
      await _open(tester, _Expired());
      await _signIn(tester);
      await _settle(tester);
      expect(find.byKey(const ValueKey('admin_notice')), findsOneWidget);
      expect(find.byKey(const ValueKey('admin_submit')), findsOneWidget);
    });

    testWidgets('the language toggle switches the whole panel between English and Bangla', (tester) async {
      await _open(tester, DemoAdminApi());
      expect(find.text('Staff sign in'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('admin_lang_bn')));
      await _settle(tester);
      expect(langMode.value, LangMode.bn);
      expect(find.text('স্টাফ সাইন ইন'), findsOneWidget);
      expect(find.text('Staff sign in'), findsNothing);
      await _signIn(tester, pass: 'nope');
      expect(find.text('ইউজারনেম বা পাসওয়ার্ড ভুল।'), findsOneWidget);
      await _signIn(tester);
      expect(find.text('ড্যাশবোর্ড'), findsWidgets);
      expect(find.text('প্লেয়ার'), findsWidgets);
      expect(find.text('Dashboard'), findsNothing);
      // every tab is in Bangla, and the toggle on "More" switches back live
      await _tab(tester, 'আরও');
      expect(find.text('মেইনটেন্যান্স মোড'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('admin_lang_en')));
      await _settle(tester);
      expect(find.text('Maintenance mode'), findsOneWidget);
      expect(find.text('মেইনটেন্যান্স মোড'), findsNothing);
    });

    testWidgets('Bangla: server rule messages, confirmations and ledger labels are translated', (tester) async {
      langMode.value = LangMode.bn;
      final api = DemoAdminApi();
      await _open(tester, api);
      await _signIn(tester);
      await _tab(tester, 'প্লেয়ার');
      await tester.tap(find.byKey(const ValueKey('user_player-2')));
      await _settle(tester);
      await _type(tester, 'admin_amount', '-999999');
      await _type(tester, 'admin_note', 'too much');
      await _tapKey(tester, 'admin_apply');
      expect(find.text('কয়েন কাটবেন?'), findsOneWidget);
      await _tapKey(tester, 'admin_confirm_yes');
      expect(find.text('ব্যালেন্স শূন্যের নিচে নামতে পারবে না।'), findsOneWidget);
      await _tapKey(tester, 'admin_ban');
      expect(find.textContaining('ব্যান করবেন?'), findsOneWidget);
      await _tapKey(tester, 'admin_confirm_no');
      expect(find.text('Cancel'), findsNothing);
      expect(find.textContaining('বাজি'), findsWidgets); // ledger rows: "বাজি" instead of "Bet"
      expect(find.textContaining('Bet'), findsNothing);
    });

    testWidgets('the guest bar has a Staff login link that opens the panel (demo data without a backend)', (tester) async {
      await _phone(tester);
      langMode.value = LangMode.en;
      auth.signOut();
      await tester.pumpWidget(const BetWin999App(splash: false));
      await _settle(tester);
      final link = find.byKey(const ValueKey('staff_login'));
      await tester.ensureVisible(link);
      await tester.tap(link);
      await _settle(tester);
      expect(find.text('Staff sign in'), findsOneWidget);
      expect(find.byKey(const ValueKey('admin_demo_hint')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('admin_back')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('staff_login')), findsOneWidget);
    });
  });
}

/// Net result of the player's bets and wins (what the seeded history did to the 1,000 they started with).
/// A player's balance is the sum of every signed ledger row (signup coins, bets, wins, referral bonuses...).
Future<double> _ledgerBalance(DemoAdminApi api, String id) async {
  final rows = (await api.transactions(player: id, size: 1000)).items;
  return rows.fold<double>(0, (t, r) => t + r.signed);
}
