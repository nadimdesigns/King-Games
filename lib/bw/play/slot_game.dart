import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../format.dart';
import '../i18n.dart';
import 'play_scaffold.dart';
import 'play_wallet.dart';

/// Symbols for every slot, lowest to highest paying. Index = symbol id in [kSlotPays] / [kSlotWeights].
const Map<String, List<String>> kSlotThemes = {
  'super_ace': ['🍒', '🍋', '🍇', '🔔', '⭐', '👑', '🃏'],
  'mahjong_ways_2': ['🎋', '🏮', '🧧', '🍵', '🀄', '💰', '🐉'],
  'fortune_gems': ['🍀', '🪙', '🔶', '🔷', '💎', '👑', '💰'],
  'slots_777': ['🍒', '🍋', '🍊', '🍇', '🔔', '💎', '7️⃣'],
  'money_coming': ['🧧', '🪙', '🍊', '🏮', '💰', '🐉', '🀄'],
  'golden_empire': ['🪔', '🏺', '🗡️', '🛡️', '👑', '🏯', '🦅'],
  'mega_ace': ['♣️', '♦️', '♥️', '♠️', '🃏', '👑', '💎'],
};
const List<String> kSlotDefaultTheme = ['🍒', '🍋', '🍇', '🔔', '⭐', '👑', '7️⃣'];

/// Three of a kind on the middle row pays bet × this.
const List<int> kSlotPays = [8, 12, 20, 30, 60, 120, 300];

/// How often each symbol shows up on a reel.
const List<int> kSlotWeights = [30, 25, 20, 14, 8, 4, 2];

int pickSlotSymbol(Random rng) {
  var r = rng.nextInt(kSlotWeights.reduce((a, b) => a + b));
  for (var i = 0; i < kSlotWeights.length; i++) {
    r -= kSlotWeights[i];
    if (r < 0) return i;
  }
  return 0;
}

/// Pay for the middle row [line] (3 symbol ids): three of a kind pays the symbol's multiple, a pair on the first two reels pays 1.5×.
int slotPayout(List<int> line, int bet) {
  if (line[0] != line[1]) return 0;
  if (line[1] == line[2]) return bet * kSlotPays[line[0]];
  return bet * 3 ~/ 2;
}

class SlotGameScreen extends StatefulWidget {
  const SlotGameScreen({super.key, required this.game, this.rng});
  final Game game;
  final Random? rng;
  @override
  State<SlotGameScreen> createState() => _SlotGameScreenState();
}

class _SlotGameScreenState extends State<SlotGameScreen> {
  static const bets = [10, 20, 50, 100, 200, 500, 1000];
  late final Random _rng = widget.rng ?? Random();
  late final List<String> _sym = kSlotThemes[widget.game.id] ?? kSlotDefaultTheme;
  int _betIdx = 0;
  late final List<List<int>> _grid = List.generate(3, (_) => List.generate(3, (_) => pickSlotSymbol(_rng))); // [reel][row]
  List<List<int>> _target = [];
  final List<bool> _stopped = [true, true, true];
  final List<Timer> _timers = [];
  Timer? _tick;
  int _win = 0;
  bool _played = false;

  bool get _spinning => _stopped.contains(false);
  int get _bet => bets[_betIdx];

  void _spin() {
    if (_spinning) return;
    if (!playWallet.spend(_bet)) return notEnoughCoins(context);
    _target = List.generate(3, (_) => List.generate(3, (_) => pickSlotSymbol(_rng)));
    setState(() {
      _win = 0;
      _played = false;
      for (var i = 0; i < 3; i++) {
        _stopped[i] = false;
      }
    });
    _tick = Timer.periodic(const Duration(milliseconds: 70), (_) {
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < 3; i++) {
          if (!_stopped[i]) _grid[i] = List.generate(3, (_) => pickSlotSymbol(_rng));
        }
      });
    });
    for (var i = 0; i < 3; i++) {
      _timers.add(Timer(Duration(milliseconds: 550 + i * 320), () => _stop(i)));
    }
  }

  void _stop(int i) {
    if (!mounted) return;
    setState(() {
      _grid[i] = _target[i];
      _stopped[i] = true;
      if (!_spinning) {
        _tick?.cancel();
        _win = slotPayout([for (var r = 0; r < 3; r++) _grid[r][1]], _bet);
        _played = true;
        if (_win > 0) playWallet.win(_win);
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const cell = 78.0;
    final msg = _spinning
        ? context.tr('Spinning…', 'ঘুরছে…')
        : _win > 0
            ? context.tr('WIN +${groupInt(_win)}', 'জিতেছেন +${groupInt(_win)}')
            : _played
                ? context.tr('No win — try again', 'জেতেননি — আবার চেষ্টা করুন')
                : context.tr('Match 3 on the middle line', 'মাঝের লাইনে ৩টি মেলান');
    return PlayScaffold(
      title: widget.game.name,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        children: [
          PlayPanel(
            child: Column(children: [
              SizedBox(
                height: cell * 3 + 16,
                child: Stack(children: [
                  Row(children: [
                    for (var r = 0; r < 3; r++) ...[
                      if (r > 0) const SizedBox(width: 8),
                      Expanded(
                        child: Column(children: [
                          for (var row = 0; row < 3; row++) ...[
                            if (row > 0) const SizedBox(height: 8),
                            Expanded(
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(color: const Color(0xFF020B4A), borderRadius: BorderRadius.circular(14)),
                                child: Opacity(opacity: _stopped[r] ? 1 : .75, child: Text(_sym[_grid[r][row]], key: ValueKey('reel_${r}_$row'), style: const TextStyle(fontSize: 44))),
                              ),
                            ),
                          ],
                        ]),
                      ),
                    ],
                  ]),
                  // payline marker around the middle row
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Align(
                        alignment: Alignment.center,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          height: cell + 4,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _win > 0 ? kGold : kGold.withValues(alpha: .35), width: _win > 0 ? 3 : 1.5),
                            boxShadow: _win > 0 ? [BoxShadow(color: kGold.withValues(alpha: .55), blurRadius: 16)] : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              Text(msg, key: const ValueKey('slot_msg'), style: TextStyle(color: _win > 0 ? kGold : Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
            ]),
          ),
          const SizedBox(height: 14),
          Center(child: BetPicker(bets: bets, index: _betIdx, enabled: !_spinning, onChanged: (i) => setState(() => _betIdx = i))),
          const SizedBox(height: 14),
          PlayButton(label: 'SPIN', height: 58, onTap: _spinning ? null : _spin),
          const SizedBox(height: 16),
          PlayPanel(
            padding: const EdgeInsets.all(10),
            child: Column(children: [
              Text(context.tr('PAY TABLE · 3 in a row', 'পে টেবিল · পরপর ৩টি'), style: const TextStyle(color: Color(0xFF9FB0FF), fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1)),
              const SizedBox(height: 8),
              Wrap(spacing: 14, runSpacing: 6, alignment: WrapAlignment.center, children: [
                for (var i = kSlotPays.length - 1; i >= 0; i--)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(_sym[i], style: const TextStyle(fontSize: 20)),
                    const SizedBox(width: 4),
                    Text('×${kSlotPays[i]}', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                  ]),
              ]),
              const SizedBox(height: 6),
              Text(context.tr('Two matching on reels 1–2 pays ×1.5', 'প্রথম দুই রিলে মিললে ×১.৫'), style: const TextStyle(color: Color(0xFF9FB0FF), fontSize: 11.5)),
            ]),
          ),
        ],
      ),
    );
  }
}
