import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import '../widgets/tap.dart';

const kGameBg = [Color(0xFF16264A), Color(0xFF0A1226)];
const kGameGold = Color(0xFFFFC21A);
const kGameInk = Color(0xFFF6F1E1);

/// Best score per game for this run of the app. Higher is better for every game here.
class BestScores {
  BestScores._();
  static final ValueNotifier<Map<String, int>> notifier = ValueNotifier(const {});
  static int of(String id) => notifier.value[id] ?? 0;

  /// Counts up every time a game is finished (won or lost). The player profile listens to this.
  static final ValueNotifier<int> finished = ValueNotifier(0);

  /// Records [score] at the end of a game and returns true when it is a new best.
  static bool submit(String id, int score) {
    finished.value++;
    if (score <= of(id)) return false;
    notifier.value = {...notifier.value, id: score};
    return true;
  }

  static void reset() => notifier.value = const {};

  /// A game that ended without a score worth recording (a lost round of cards).
  static void noteGame() => finished.value++;
}

/// The frame around every game: back button, title, sound toggle, best score. No coins, no betting: these are plain games.
class GameFrame extends StatelessWidget {
  const GameFrame({super.key, required this.id, required this.title, required this.child, this.hint});
  final String id;
  final String title;
  final Widget child;

  /// One line of "how to play" under the game.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: kGameBg)),
        child: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(children: [
                  BwTap(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: const SizedBox(width: 44, height: 48, child: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 26)),
                  ),
                  Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800))),
                  ValueListenableBuilder<Map<String, int>>(
                    valueListenable: BestScores.notifier,
                    builder: (context, _, _) => Container(
                      key: const ValueKey('best_score'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: .35), borderRadius: BorderRadius.circular(14), border: Border.all(color: kGameGold.withValues(alpha: .6))),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.emoji_events_rounded, color: kGameGold, size: 16),
                        const SizedBox(width: 4),
                        Text('${BestScores.of(id)}', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
                      ]),
                    ),
                  ),
                  const _SoundButton(),
                ]),
              ),
            ),
            Expanded(child: ClipRect(child: child)),
            Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 2, left: 16, right: 16),
              child: Text(
                hint ?? context.tr('Free to play, just for fun.', 'ফ্রি গেম, শুধু মজার জন্য।'),
                key: const ValueKey('game_hint'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFD9C08F), fontSize: 11.5),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _SoundButton extends StatelessWidget {
  const _SoundButton();
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: Sfx.enabled,
        builder: (context, on, _) => BwTap(
          onTap: () => Sfx.enabled.value = !on,
          child: SizedBox(width: 42, height: 44, child: Icon(on ? Icons.volume_up_rounded : Icons.volume_off_rounded, color: on ? Colors.white : Colors.white54, size: 24)),
        ),
      );
}

/// Game-over / result panel laid over a game.
class ResultCard extends StatelessWidget {
  const ResultCard({super.key, required this.title, required this.lines, required this.onAgain, this.newBest = false, this.emoji = '🏆', this.againLabel});
  final String title;
  final List<String> lines;
  final VoidCallback onAgain;
  final bool newBest;
  final String emoji;

  /// Text of the button; "Play again" when null.
  final String? againLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        key: const ValueKey('result_card'),
        margin: const EdgeInsets.symmetric(horizontal: 28),
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
        decoration: BoxDecoration(
          color: const Color(0xEE0A1226),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: kGameGold, width: 1.6),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 24)],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(emoji, style: const TextStyle(fontSize: 40)),
          const SizedBox(height: 4),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(color: kGameInk, fontSize: 22, fontWeight: FontWeight.w900)),
          if (newBest) ...[
            const SizedBox(height: 4),
            Text(context.tr('New best score!', 'নতুন সেরা স্কোর!'), key: const ValueKey('new_best'), style: const TextStyle(color: kGameGold, fontSize: 14, fontWeight: FontWeight.w800)),
          ],
          const SizedBox(height: 8),
          for (final l in lines) Padding(padding: const EdgeInsets.symmetric(vertical: 1.5), child: Text(l, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15))),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: BwTap(
              onTap: onAgain,
              child: Container(
                key: const ValueKey('play_again'),
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(23), gradient: const LinearGradient(colors: [Color(0xFFFFE27A), Color(0xFFE3A01A)])),
                child: Text(againLabel ?? context.tr('Play again', 'আবার খেলুন'), style: const TextStyle(color: Color(0xFF3A1D00), fontSize: 16, fontWeight: FontWeight.w900)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A small label chip for scores and status over a game board.
class HudChip extends StatelessWidget {
  const HudChip(this.text, {super.key, this.color = Colors.white});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .4), borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: TextStyle(color: color, fontSize: 13.5, fontWeight: FontWeight.w800)),
      );
}

/// Per-frame game loop on a [Ticker]. Call [startLoop] in initState; [update] gets the seconds since the last frame (capped, so a
/// slow frame never makes things jump).
mixin GameLoop<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  Ticker? _loopTicker;
  Duration _lastTick = Duration.zero;

  void startLoop() {
    _loopTicker = createTicker((d) {
      final dt = ((d - _lastTick).inMicroseconds / 1e6).clamp(0.0, maxDt).toDouble();
      _lastTick = d;
      if (!mounted) return;
      setState(() => update(dt));
    })..start();
  }

  void update(double dt);

  /// The longest step handed to [update]; slower frames are cut short (a game may raise it and sub-step to keep real-time speed).
  double get maxDt => 0.05;

  @override
  void dispose() {
    _loopTicker?.dispose();
    super.dispose();
  }
}

double clampd(double v, double lo, double hi) => math.max(lo, math.min(hi, v));
