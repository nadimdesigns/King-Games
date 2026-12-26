import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../games/best_store.dart';
import '../games/illustrate.dart';
import '../games/play_kit.dart';
import '../i18n.dart';
import '../sfx.dart';
import '../theme/palette.dart';
import '../theme/theme.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';
import '../widgets/glass.dart';
import '../widgets/patch_label.dart';
import '../widgets/tap.dart';

/// Everything that differs between the single-game apps. The rest (start screen, language, best score, update label) is shared.
class GameAppSpec {
  const GameAppSpec({
    required this.id,
    required this.title,
    required this.titleBn,
    required this.tagline,
    required this.taglineBn,
    required this.heroId,
    required this.accent,
    required this.builder,
  });

  /// Catalogue id: the best score is stored under it (`BestScores.of(id)`).
  final String id;
  final String title, titleBn, tagline, taglineBn;

  /// Which illustration (`illustrate.dart`) stands on the start screen, e.g. `i_chess`.
  final String heroId;

  /// The game's own colour: a soft glow behind the picture.
  final Color accent;

  /// The playable screen.
  final WidgetBuilder builder;
}

/// `main()` of a single-game app: portrait, edge to edge, sounds, saved scores and language, then the start screen.
Future<void> runOlimpinGame(GameAppSpec spec) async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  Sfx.init();
  await persistBestScores();
  final saved = await persistPrefs(langMode, key: 'king_lang', values: LangMode.values);
  if (!saved && ui.PlatformDispatcher.instance.locale.languageCode == 'bn') langMode.value = LangMode.bn;
  runApp(OlimpinGameApp(spec));
}

class OlimpinGameApp extends StatelessWidget {
  const OlimpinGameApp(this.spec, {super.key});
  final GameAppSpec spec;

  @override
  Widget build(BuildContext context) {
    return LangScope(
      mode: langMode,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: spec.title,
        themeMode: ThemeMode.dark,
        theme: buildBwTheme(Brightness.light),
        darkTheme: buildBwTheme(Brightness.dark),
        scrollBehavior: const BwScroll(),
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: kSystemNavColor,
            systemNavigationBarDividerColor: kSystemNavColor,
            systemNavigationBarIconBrightness: Brightness.light,
            systemNavigationBarContrastEnforced: false,
          ),
          child: child!,
        ),
        home: GameStartScreen(spec),
      ),
    );
  }
}

class GameStartScreen extends StatelessWidget {
  const GameStartScreen(this.spec, {super.key});
  final GameAppSpec spec;

  void _toggleLang() {
    langMode.value = langMode.value == LangMode.bn ? LangMode.en : LangMode.bn;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      body: BwBackground(
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, pad.top + 10, 24, pad.bottom + 14),
          child: Column(children: [
            Align(
              alignment: Alignment.centerRight,
              child: BwTap(
                onTap: _toggleLang,
                child: Glass(
                  key: const ValueKey('lang_toggle'),
                  radius: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Text(context.tr('বাংলা', 'English'), style: TextStyle(color: p.text, fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
            const Spacer(flex: 2),
            LayoutBuilder(builder: (context, c) {
              final size = (MediaQuery.sizeOf(context).width * .62).clamp(180.0, 280.0);
              return SizedBox(
                width: size,
                height: size,
                child: Glass(
                  radius: size * .235,
                  glow: spec.accent,
                  child: Stack(fit: StackFit.expand, children: [
                    DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(size * .235), gradient: RadialGradient(colors: [spec.accent.withValues(alpha: .45), spec.accent.withValues(alpha: 0)]))),
                    Padding(padding: EdgeInsets.all(size * .06), child: IllustrationView(spec.heroId, fallback: const SizedBox.shrink())),
                  ]),
                ),
              );
            }),
            const SizedBox(height: 26),
            Text(context.tr(spec.title, spec.titleBn), key: const ValueKey('start_title'), style: TextStyle(color: p.text, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: .2)),
            const SizedBox(height: 6),
            Text(context.tr(spec.tagline, spec.taglineBn), textAlign: TextAlign.center, style: TextStyle(color: p.textDim, fontSize: 14, height: 1.35)),
            const SizedBox(height: 18),
            ValueListenableBuilder<Map<String, int>>(
              valueListenable: BestScores.notifier,
              builder: (context, _, _) {
                final best = BestScores.of(spec.id);
                return best == 0
                    ? const SizedBox(height: 28)
                    : Glass(radius: 16, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), child: Text('${context.tr('Best', 'সেরা')}  $best', key: const ValueKey('start_best'), style: TextStyle(color: p.goldText, fontSize: 13, fontWeight: FontWeight.w800)));
              },
            ),
            const Spacer(flex: 2),
            GradientButton(
              key: const ValueKey('start_play'),
              label: context.tr('Play', 'খেলুন'),
              icon: Icons.play_arrow_rounded,
              height: 56,
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: spec.builder)),
            ),
            const SizedBox(height: 14),
            PatchLabel(color: p.textDim.withValues(alpha: .7), pullHint: false),
          ]),
        ),
      ),
    );
  }
}
