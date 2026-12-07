import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:schoolzee_flutter/bw/app.dart';
import 'package:schoolzee_flutter/bw/format.dart';
import 'package:schoolzee_flutter/bw/i18n.dart';
import 'package:schoolzee_flutter/bw/screens/home_screen.dart';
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
  await tester.pumpWidget(const BetWin99App(splash: false));
  await _settle(tester);
}

/// Advance a few frames so route / sheet transitions finish. pumpAndSettle can't be used: the login screen's coins animate forever.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _login(WidgetTester tester) async {
  await tester.tap(find.text('Login'));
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

      // Login screen
      expect(find.text('Login'), findsOneWidget);
      expect(find.text('Register'), findsOneWidget);
      expect(find.text('PLAY · ENJOY · WIN'), findsOneWidget);
      await _login(tester);

      // Home
      expect(find.byType(JackpotPanel), findsOneWidget);
      expect(find.text('MINI'), findsOneWidget);
      expect(find.text('GRAND'), findsOneWidget);
      expect(find.text('MAJOR'), findsOneWidget);
      expect(find.byKey(const ValueKey('game_super_ace')), findsOneWidget); // illustrated covers carry their own titles
      expect(find.byKey(const ValueKey('game_roulette')), findsOneWidget);
      expect(find.textContaining('5,000.00'), findsWidgets);

      // Games (pushed inside the Home tab, bottom bar stays)
      await tester.tap(find.bySemanticsLabel('Play Now'));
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

      // Log out -> back to the login screen
      await tester.tap(find.text('লগ আউট'));
      await _settle(tester);
      await tester.tap(find.text('লগ আউট').last);
      await _settle(tester);
      expect(find.text('PLAY · ENJOY · WIN'), findsOneWidget);
    });
  }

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
