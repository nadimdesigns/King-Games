import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:schoolzee_flutter/bw/app.dart';
import 'package:schoolzee_flutter/bw/format.dart';
import 'package:schoolzee_flutter/bw/i18n.dart';
import 'package:schoolzee_flutter/bw/play/play_scaffold.dart';
import 'package:schoolzee_flutter/bw/play/play_wallet.dart';
import 'package:schoolzee_flutter/bw/provider/mock_provider.dart';
import 'package:schoolzee_flutter/bw/provider/provider_game_screen.dart';
import 'package:schoolzee_flutter/bw/provider/provider_hub.dart';
import 'package:schoolzee_flutter/bw/screens/guest_bar.dart';
import 'package:schoolzee_flutter/bw/screens/home_screen.dart';
import 'package:schoolzee_flutter/bw/widgets/bottom_nav.dart';
import 'package:schoolzee_flutter/bw/state.dart';

/// Phone-sized surface (the default 800x600 test window is a landscape tablet).
Future<void> _pump(WidgetTester tester, {ThemeMode mode = ThemeMode.light}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  bwThemeMode.value = mode;
  langMode.value = LangMode.design;
  auth.signOut();
  wallet.reset();
  await tester.pumpWidget(const BetWin999App(splash: false));
  await _settle(tester);
}

/// Advance a few frames so route / sheet transitions finish. pumpAndSettle can't be used: the login screen's coins animate forever.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _login(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('guest_signin')));
  await _settle(tester);
  await tester.enterText(find.byType(TextField).at(0), '01712345678');
  await tester.enterText(find.byType(TextField).at(1), 'secret1');
  await tester.tap(find.text('Login').last);
  await _settle(tester);
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  test('formatting', () {
    expect(money(57817.45), '57,817.45');
    expect(bdt(5000), '৳5,000.00');
    expect(bdt(1000, decimals: 0), '৳1,000');
    expect(stamp(DateTime(2026, 11, 22, 21, 15)), '22 Nov, 2026 09:15 PM');
    expect(stamp(DateTime(2026, 11, 20, 10, 20)), '20 Nov, 2026 10:20 AM');
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('login -> home -> games -> wallet -> profile ($mode)', (tester) async {
      await _pump(tester, mode: mode);

      // The app opens straight on the lobby as a guest: Sign in / Sign up where the bottom bar will be
      expect(find.byType(JackpotPanel), findsOneWidget);
      expect(find.byKey(const ValueKey('guest_signin')), findsOneWidget);
      expect(find.byKey(const ValueKey('guest_signup')), findsOneWidget);
      expect(find.byType(BwBottomNav), findsNothing);
      await _login(tester);
      expect(find.byType(BwBottomNav), findsOneWidget);
      expect(find.byType(GuestBar), findsNothing);

      // Home
      expect(find.byType(JackpotPanel), findsOneWidget);
      expect(find.text('MINI'), findsOneWidget);
      expect(find.text('GRAND'), findsOneWidget);
      expect(find.text('MAJOR'), findsOneWidget);
      expect(find.byKey(const ValueKey('game_super_ace')), findsOneWidget); // illustrated covers carry their own titles
      await tester.scrollUntilVisible(find.byKey(const ValueKey('game_roulette')), 300, scrollable: find.byType(Scrollable).first); // the banner is taller now
      expect(find.byKey(const ValueKey('game_roulette')), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
      await _settle(tester);
      expect(find.textContaining('5,000.00'), findsWidgets);

      // Games (pushed inside the Home tab, bottom bar stays)
      await tester.scrollUntilVisible(find.text('View all games'), 300, scrollable: find.byType(Scrollable).first);
      await _settle(tester);
      await tester.tap(find.text('View all games'));
      await _settle(tester);
      expect(find.text('Games'), findsOneWidget);
      expect(find.text('Fishing Games'), findsOneWidget);
      expect(find.byKey(const ValueKey('game_fortune_gems')), findsOneWidget);
      expect(find.text('Wallet'), findsOneWidget); // bottom bar still there
      await tester.tap(find.text('Sports'));
      await _settle(tester);
      expect(find.text('Coming soon'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await _settle(tester);
      expect(find.text('Games'), findsNothing);

      // Wallet: Bangla by default (as in the mock-up), deposit updates the balance
      await tester.tap(find.text('Wallet'));
      await _settle(tester);
      expect(find.text('ওয়ালেট'), findsOneWidget);
      expect(find.text('মোট ব্যালেন্স'), findsOneWidget);
      expect(find.text('লেনদেনের ইতিহাস'), findsOneWidget);
      await tester.tap(find.text('জমা দিন').first);
      await _settle(tester);
      await tester.enterText(find.byType(TextField), '2000');
      await tester.tap(find.text('জমা দিন').last);
      await _settle(tester);
      expect(wallet.balance, 7000);
      expect(wallet.txs.first.type, TxType.deposit);
      await _settle(tester);
      expect(find.text('৳7,000.00'), findsOneWidget);

      // Withdraw validation: more than the balance is refused
      await tester.tap(find.text('উত্তোলন').first);
      await _settle(tester);
      await tester.enterText(find.byType(TextField), '999999');
      await tester.tap(find.text('উত্তোলন').last);
      await _settle(tester);
      expect(wallet.balance, 7000);
      expect(find.text('ব্যালেন্স যথেষ্ট নয়'), findsOneWidget);
      await tester.tapAt(const Offset(20, 40)); // dismiss the sheet
      await _settle(tester);

      // Profile
      await tester.tap(find.text('Profile'));
      await _settle(tester);
      expect(find.text('আমার প্রোফাইল'), findsOneWidget);
      expect(find.text('ID: BW123456'), findsOneWidget);
      expect(find.text('VIP'), findsOneWidget);
      expect(find.text('লগ আউট'), findsOneWidget);

      // Log out -> back to the lobby as a guest
      await tester.tap(find.text('লগ আউট'));
      await _settle(tester);
      await tester.tap(find.text('লগ আউট').last);
      await _settle(tester);
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 4000)); // Home keeps its scroll position; the jackpot is the first thing on the page
      await _settle(tester);
      expect(find.byType(JackpotPanel), findsOneWidget);
      expect(find.byKey(const ValueKey('guest_signin')), findsOneWidget);
      expect(find.byType(BwBottomNav), findsNothing);
    });
  }

  group('promo banner carousel', () {
    bool dotActive(WidgetTester t, int i) => t.widget<AnimatedContainer>(find.byKey(ValueKey('promo_dot_$i'))).constraints?.maxWidth == 20;

    testWidgets('three banners slide by themselves, endlessly, and the dots follow', (tester) async {
      await _pump(tester);
      expect(find.byKey(const ValueKey('promo_0')), findsOneWidget);
      expect(dotActive(tester, 0), isTrue);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byKey(const ValueKey('promo_1')), findsOneWidget);
      expect(dotActive(tester, 1), isTrue);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 700));
      expect(dotActive(tester, 2), isTrue);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byKey(const ValueKey('promo_0')), findsOneWidget); // wrapped round to the first
      expect(dotActive(tester, 0), isTrue);
    });

    testWidgets('swiping changes the banner and the timer waits while a finger is down', (tester) async {
      await _pump(tester);
      await tester.drag(find.byKey(const ValueKey('promo_pages')), const Offset(-300, 0));
      await _settle(tester);
      expect(dotActive(tester, 1), isTrue);
      final g = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('promo_pages'))));
      await tester.pump(const Duration(seconds: 9)); // would have moved on twice
      await tester.pump(const Duration(milliseconds: 700));
      expect(dotActive(tester, 1), isTrue);
      await g.up();
      await tester.pump();
    });

    testWidgets('a guest tapping a banner gets the Sign up form; a player goes to Promotion / Rewards', (tester) async {
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('promo_0')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('auth_submit')), findsOneWidget);
      await tester.tapAt(const Offset(20, 40)); // close the sheet
      await _settle(tester);
      auth.signIn();
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('promo_0')));
      await _settle(tester);
      expect(currentTab.value, 1);
    });
  });

  group('guest (not signed in)', () {
    tearDown(() => GameProviderHub.debugSet(null));

    testWidgets('the lobby shows play coins with a DEMO tag, not the wallet; Sign up opens the register form', (tester) async {
      await _pump(tester);
      langMode.value = LangMode.en;
      await _settle(tester);
      expect(find.byKey(const ValueKey('demo_pill')), findsOneWidget);
      expect(find.text('DEMO'), findsWidgets);
      expect(find.textContaining('5,000.00'), findsNothing); // the ৳ wallet is not shown
      expect(find.byKey(const ValueKey('demo_hint')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('guest_signup')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('auth_submit')), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(4)); // name, phone, password, referral code (optional)
    });

    testWidgets('tapping any game opens a free DEMO version that only uses play coins', (tester) async {
      await _pump(tester);
      playWallet.refill();
      final before = wallet.balance;
      await tester.scrollUntilVisible(find.byKey(const ValueKey('game_roulette')), 300, scrollable: find.byType(Scrollable).first);
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('game_roulette')));
      await _settle(tester);
      expect(find.byType(PlayScaffold), findsOneWidget);
      expect(find.byKey(const ValueKey('demo_badge')), findsOneWidget);
      expect(find.textContaining('Demo mode'), findsOneWidget);
      expect(wallet.balance, before); // no account money involved
    });

    testWidgets('even with a game provider configured, a guest gets the demo, never the real-money launch', (tester) async {
      GameProviderHub.debugSet(MockGameProvider(latency: Duration.zero));
      await _pump(tester);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('game_roulette')), 300, scrollable: find.byType(Scrollable).first);
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('game_roulette')));
      await _settle(tester);
      expect(find.byType(PlayScaffold), findsOneWidget);
      expect(find.byType(ProviderGameScreen), findsNothing);
    });

    testWidgets('signing in swaps the bar for the full navigation; the DEMO tag goes away', (tester) async {
      await _pump(tester);
      auth.signIn();
      await _settle(tester);
      expect(find.byType(BwBottomNav), findsOneWidget);
      expect(find.byKey(const ValueKey('guest_signin')), findsNothing);
      expect(find.byKey(const ValueKey('demo_pill')), findsNothing);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('game_roulette')), 300, scrollable: find.byType(Scrollable).first);
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('game_roulette')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('demo_badge')), findsNothing);
    });
  });

  testWidgets('forcing English / Bangla changes every screen', (tester) async {
    await _pump(tester);
    auth.signIn();
    langMode.value = LangMode.bn;
    await _settle(tester);
    expect(find.text('হোম'), findsOneWidget);
    expect(find.text('জনপ্রিয়'), findsOneWidget);
    langMode.value = LangMode.en;
    await _settle(tester);
    currentTab.value = 2;
    await _settle(tester);
    expect(find.text('Total Balance'), findsOneWidget);
    expect(find.text('Transaction History'), findsOneWidget);
  });

  testWidgets('home category chips filter the grid; favourites via long-press', (tester) async {
    await _pump(tester);
    favorites.value = {};
    auth.signIn();
    await _settle(tester);
    await tester.tap(find.text('Fishing'));
    await _settle(tester);
    expect(find.byKey(const ValueKey('game_fishing_world')), findsOneWidget);
    expect(find.byKey(const ValueKey('game_super_ace')), findsNothing);
    await tester.tap(find.text('Favorites'));
    await _settle(tester);
    expect(find.textContaining('No favourites yet'), findsOneWidget);
    await tester.tap(find.text('Popular'));
    await _settle(tester);
    await tester.longPress(find.byKey(const ValueKey('game_super_ace')));
    await _settle(tester);
    expect(favorites.value, contains('super_ace'));
    await tester.tap(find.text('Favorites'));
    await _settle(tester);
    expect(find.byKey(const ValueKey('game_super_ace')), findsOneWidget);
    expect(find.byKey(const ValueKey('game_roulette')), findsNothing);
  });
}
