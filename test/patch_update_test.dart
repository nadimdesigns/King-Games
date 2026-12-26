import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:king_games/bw/app.dart';
import 'package:king_games/bw/i18n.dart';
import 'package:king_games/bw/state.dart';
import 'package:king_games/bw/store.dart';
import 'package:king_games/bw/updates/patch_service.dart';

/// Stands in for Shorebird: returns what the test says and counts the checks.
class _FakePatches extends PatchService {
  _FakePatches(this.result, {this.isAvailable = true, this.patch});
  PatchResult result;
  final bool isAvailable;
  int? patch;
  int checks = 0;
  bool _loaded = false;

  @override
  bool get available => isAvailable;
  @override
  int? get currentPatch => patch;
  @override
  bool get loaded => _loaded;
  @override
  Future<void> load() async {
    _loaded = true;
    notifyListeners();
  }

  @override
  Future<PatchResult> checkAndDownload() async {
    checks++;
    return result;
  }
}

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  bwThemeMode.value = ThemeMode.dark;
  currentTab.value = 0; // a test that opened Profile must not leave the next one there
  langMode.value = LangMode.design;
  kv = MemoryKv();
  await tester.pumpWidget(const KingGamesApp(splash: false));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Pull the Home page down far enough to start the refresh, then let it finish.
Future<void> _pullDown(WidgetTester tester) async {
  await tester.fling(find.byType(CustomScrollView).first, const Offset(0, 400), 1000);
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  late PatchService original;
  final originalClose = closeApp;
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    original = patchService;
  });
  tearDown(() {
    patchService = original;
    closeApp = originalClose;
  });

  group('pull down on Home checks for a patch', () {
    testWidgets('a new patch is downloaded and the player is told to close and reopen the app', (tester) async {
      final f = patchService = _FakePatches(const PatchResult(PatchCheck.downloaded, current: 1, next: 2), patch: 1);
      await _pump(tester);
      await _pullDown(tester);
      expect(f.checks, 1);
      expect(find.byKey(const ValueKey('update_dialog')), findsOneWidget);
      expect(find.textContaining('A new update (patch 2) was downloaded'), findsOneWidget);
    });

    testWidgets('Close app button closes the app; Later keeps it open', (tester) async {
      var closed = 0;
      closeApp = () async => closed++;
      patchService = _FakePatches(const PatchResult(PatchCheck.downloaded, current: 1, next: 2), patch: 1);
      await _pump(tester);
      await _pullDown(tester);
      await tester.tap(find.byKey(const ValueKey('update_later')));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(closed, 0);
      expect(find.byKey(const ValueKey('update_dialog')), findsNothing);
      await _pullDown(tester);
      await tester.tap(find.byKey(const ValueKey('update_close')));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(closed, 1);
    });

    testWidgets('already on the newest patch', (tester) async {
      final f = patchService = _FakePatches(const PatchResult(PatchCheck.upToDate, current: 2), patch: 2);
      await _pump(tester);
      await _pullDown(tester);
      expect(f.checks, 1);
      expect(find.text('You have the latest version (patch 2).'), findsOneWidget);
    });

    testWidgets('release without any patch yet', (tester) async {
      patchService = _FakePatches(const PatchResult(PatchCheck.upToDate));
      await _pump(tester);
      await _pullDown(tester);
      expect(find.text('You have the latest version.'), findsOneWidget);
    });

    testWidgets('offline says so', (tester) async {
      patchService = _FakePatches(const PatchResult(PatchCheck.failed));
      await _pump(tester);
      await _pullDown(tester);
      expect(find.textContaining('Could not check for updates'), findsOneWidget);
    });

    testWidgets('a build without the updater says updates need the release app', (tester) async {
      patchService = _FakePatches(const PatchResult(PatchCheck.unavailable), isAvailable: false);
      await _pump(tester);
      await _pullDown(tester);
      expect(find.text('Updates only work in the installed release app.'), findsOneWidget);
    });

    testWidgets('Bangla text follows the language switch', (tester) async {
      patchService = _FakePatches(const PatchResult(PatchCheck.downloaded, current: 1, next: 2), patch: 1);
      await _pump(tester);
      langMode.value = LangMode.bn;
      await tester.pump(const Duration(milliseconds: 200));
      await _pullDown(tester);
      expect(find.text('আপডেট প্রস্তুত'), findsOneWidget);
      expect(find.text('অ্যাপ বন্ধ করুন'), findsOneWidget);
    });
  });

  group('patch label', () {
    testWidgets('shows the running patch number when the updater exists', (tester) async {
      patchService = _FakePatches(const PatchResult(PatchCheck.upToDate), patch: 3);
      await _pump(tester);
      expect(find.byKey(const ValueKey('patch_note')), findsNothing); // the Home page is just the games: no small print
      await tester.tap(find.byKey(const ValueKey('home_profile')));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.byKey(const ValueKey('patch_note')), findsOneWidget);
      expect(find.textContaining('Patch 3'), findsOneWidget);
      await tester.pumpWidget(const SizedBox()); // leave nothing running for the next test
    });

    testWidgets('is hidden in builds without the updater', (tester) async {
      patchService = _FakePatches(const PatchResult(PatchCheck.unavailable), isAvailable: false);
      await _pump(tester);
      expect(find.byKey(const ValueKey('patch_note')), findsNothing);
    });
  });

  group('promo banners', () {
    testWidgets('three banners slide on their own at 3:1 and the yellow news strip is gone', (tester) async {
      patchService = _FakePatches(const PatchResult(PatchCheck.unavailable), isAvailable: false);
      await _pump(tester);
      expect(find.text('ব্রেকিং'), findsNothing);
      final box = find.byKey(const ValueKey('promo_banners'));
      expect(box, findsOneWidget);
      final size = tester.getSize(box);
      expect((size.width / size.height - 3).abs(), lessThan(.01));
      expect(find.text('Moto GP'), findsWidgets);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('Cricket'), findsWidgets); // the second banner came by itself
      await tester.pumpWidget(const SizedBox());
    });
  });
}
