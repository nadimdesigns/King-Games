import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:king_games/bw/data/games.dart';
import 'package:king_games/bw/downloads/game_apk.dart';
import 'package:king_games/bw/widgets/game_download_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';

class _Fake implements ApkDownloader {
  _Fake({this.ok = true, this.failStart = false});
  bool ok, failStart;
  int probes = 0;
  final started = <(Uri, String, String)>[];

  @override
  Future<ApkProbe> probe(Uri url) async {
    probes++;
    return ok ? const ApkProbe.ok(49340996) : const ApkProbe.failed();
  }

  @override
  Future<void> start({required Uri url, required String fileName, required String title}) async {
    if (failStart) throw StateError('no');
    started.add((url, fileName, title));
  }
}

Future<void> _open(WidgetTester t, Game g) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  langMode.value = LangMode.en;
  await t.pumpWidget(MaterialApp(
    theme: buildBwTheme(Brightness.dark),
    home: Builder(builder: (c) => Scaffold(body: Center(child: TextButton(key: const ValueKey('open'), onPressed: () => showGameDownloadDialog(c, g), child: const Text('open'))))),
  ));
  await t.tap(find.byKey(const ValueKey('open')));
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  tearDown(() => apkDownloader = AndroidApkDownloader());

  test('every game in the catalogue has an APK address in the King Games repository', () {
    for (final g in kGames) {
      final u = apkUrlFor(g.id);
      expect(u, isNotNull, reason: g.id);
      expect(u.toString(), startsWith('https://raw.githubusercontent.com/nadimdesigns/King-Games/main/downloads/Olimpin'), reason: g.id);
      expect(u!.path.endsWith('.apk'), isTrue, reason: g.id);
    }
    expect(kApkFiles.keys.toSet(), kGames.map((g) => g.id).toSet());
    expect(kApkFiles.values.toSet().length, kApkFiles.length, reason: 'one file per game');
    expect(apkUrlFor('nope'), isNull);
  });

  testWidgets('the dialog names the game and the button starts that game\'s download', (t) async {
    final fake = _Fake();
    apkDownloader = fake;
    await _open(t, gameById('chess'));
    expect(find.byKey(const ValueKey('game_download_dialog')), findsOneWidget);
    expect(find.text('Chess'), findsOneWidget);
    expect(find.textContaining('47 MB'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('dl_cta')));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(fake.started, hasLength(1));
    expect(fake.started.single.$1.toString(), 'https://raw.githubusercontent.com/nadimdesigns/King-Games/main/downloads/OlimpinChess.apk');
    expect(fake.started.single.$2, 'OlimpinChess.apk');
    expect(find.textContaining('Download started'), findsOneWidget);
    // the button now closes the dialog
    await t.tap(find.byKey(const ValueKey('dl_cta')));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('game_download_dialog')), findsNothing);
  });

  testWidgets('a file that cannot be reached shows a message and Try again checks once more', (t) async {
    final fake = _Fake(ok: false);
    apkDownloader = fake;
    await _open(t, gameById('moto'));
    expect(find.textContaining('not available right now'), findsOneWidget);
    expect(fake.started, isEmpty);
    fake.ok = true;
    await t.tap(find.byKey(const ValueKey('dl_cta'))); // "Try again"
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(fake.probes, 2);
    expect(find.textContaining('Olimpin Moto GP Rush app'), findsOneWidget);
  });

  testWidgets('if Android refuses to start it, the dialog says so and can copy the link', (t) async {
    apkDownloader = _Fake(failStart: true);
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await _open(t, gameById('carrom'));
    await t.tap(find.byKey(const ValueKey('dl_cta')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('could not be started'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('dl_copy')));
    await t.pump();
    expect(copied, 'https://raw.githubusercontent.com/nadimdesigns/King-Games/main/downloads/OlimpinCarrom.apk');
    expect(find.text('Link copied'), findsOneWidget);
  });

  testWidgets('Not now closes it without downloading', (t) async {
    final fake = _Fake();
    apkDownloader = fake;
    await _open(t, gameById('cricket'));
    await t.tap(find.byKey(const ValueKey('dl_cancel')));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('game_download_dialog')), findsNothing);
    expect(fake.started, isEmpty);
  });
}
