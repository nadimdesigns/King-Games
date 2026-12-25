import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../format.dart';
import '../i18n.dart';
import '../sfx.dart';
import 'play_scaffold.dart';
import 'play_wallet.dart';
import 'win_celebration.dart';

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

const double _kCell = 78, _kGap = 8, _kUnit = _kCell + _kGap;

class _SlotGameScreenState extends State<SlotGameScreen> with SingleTickerProviderStateMixin {
  static const bets = [10, 20, 50, 100, 200, 500, 1000];
  late final Random _rng = widget.rng ?? Random();
  late final List<String> _sym = kSlotThemes[widget.game.id] ?? kSlotDefaultTheme;
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 460));
  int _betIdx = 0;
  late final List<List<int>> _grid = List.generate(3, (_) => List.generate(3, (_) => pickSlotSymbol(_rng))); // [reel][row]
  List<List<int>> _target = [];
  final List<bool> _stopped = [true, true, true];
  final List<Timer> _timers = [];
  int _win = 0;
  bool _played = false;

  bool get _spinning => _stopped.contains(false);
  int get _bet => bets[_betIdx];

  void _spin() {
    if (_spinning) return;
    if (!playWallet.spend(_bet)) return notEnoughCoins(context);
    _target = List.generate(3, (_) => List.generate(3, (_) => pickSlotSymbol(_rng)));
    _pulse.stop();
    _pulse.value = 0;
    Sfx.play('spin');
    setState(() {
      _win = 0;
      _played = false;
      for (var i = 0; i < 3; i++) {
        _stopped[i] = false;
      }
    });
    for (var i = 0; i < 3; i++) {
      _timers.add(Timer(Duration(milliseconds: 750 + i * 420), () => _stop(i)));
    }
  }

  void _stop(int i) {
    if (!mounted) return;
    Sfx.play('tick');
    setState(() {
      _grid[i] = _target[i];
      _stopped[i] = true;
      if (!_spinning) {
        final line = [for (var r = 0; r < 3; r++) _grid[r][1]];
        _win = slotPayout(line, _bet);
        _played = true;
        if (_win > 0) {
          playWallet.win(_win);
          _pulse.repeat(reverse: true);
          final amount = _win, bet = _bet;
          final sub = line[1] == line[2] ? '${_sym[line[0]]} ${_sym[line[0]]} ${_sym[line[0]]}  ×${kSlotPays[line[0]]}' : context.tr('Pair on reels 1–2  ×1.5', 'প্রথম দুই রিলে জোড়া  ×১.৫');
          _timers.add(Timer(const Duration(milliseconds: 750), () {
            if (mounted) showWinCelebration(context, amount: amount, bet: bet, subtitle: sub);
          }));
        }
      }
    });
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                height: _kUnit * 3 - _kGap,
                child: Stack(children: [
                  Row(children: [
                    for (var r = 0; r < 3; r++) ...[
                      if (r > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _Reel(index: r, glyphs: _sym, column: _grid[r], rolling: !_stopped[r], pulse: _win > 0 ? _pulse : null, rng: _rng),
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
                          height: _kCell + 4,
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
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: FadeTransition(opacity: a, child: c)),
                child: Text(msg, key: ValueKey('slot_msg_$msg'), style: TextStyle(color: _win > 0 ? kGold : Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
              ),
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
              Text(context.tr('PAY TABLE · 3 in a row', 'পে টেবিল · পরপর ৩টি'), style: const TextStyle(color: Color(0xFFD9C08F), fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1)),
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
              Text(context.tr('Two matching on reels 1–2 pays ×1.5', 'প্রথম দুই রিলে মিললে ×১.৫'), style: const TextStyle(color: Color(0xFFD9C08F), fontSize: 11.5)),
            ]),
          ),
        ],
      ),
    );
  }
}

/// One reel. While [rolling] it scrolls an endless strip of random symbols downwards; when [rolling] turns false the
/// final [column] drops in from above with a little bounce.
class _Reel extends StatefulWidget {
  const _Reel({required this.index, required this.glyphs, required this.column, required this.rolling, required this.rng, this.pulse});
  final int index;
  final List<String> glyphs;
  final List<int> column;
  final bool rolling;
  final Random rng;
  final Animation<double>? pulse; // pulses the middle symbol on a win

  @override
  State<_Reel> createState() => _ReelState();
}

class _ReelState extends State<_Reel> with TickerProviderStateMixin {
  static const _k = 8; // symbols in one strip loop
  late final AnimationController _roll = AnimationController(vsync: this, duration: const Duration(milliseconds: 560));
  late final AnimationController _land = AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: 1);
  late List<int> _strip = _randoms(_k);
  late List<int> _fill = _randoms(4);

  List<int> _randoms(int n) => List.generate(n, (_) => pickSlotSymbol(widget.rng));

  @override
  void initState() {
    super.initState();
    if (widget.rolling) _roll.repeat();
  }

  @override
  void didUpdateWidget(covariant _Reel old) {
    super.didUpdateWidget(old);
    if (widget.rolling && !old.rolling) {
      _strip = _randoms(_k);
      _roll.repeat();
    } else if (!widget.rolling && old.rolling) {
      _roll.stop();
      _fill = _randoms(4);
      _land.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _roll.dispose();
    _land.dispose();
    super.dispose();
  }

  Widget _cell(int id, {bool win = false, bool blur = false}) {
    Widget glyph = Text(widget.glyphs[id], style: const TextStyle(fontSize: 44));
    if (win && widget.pulse != null) {
      glyph = AnimatedBuilder(animation: widget.pulse!, builder: (_, c) => Transform.scale(scale: 1 + .2 * Curves.easeInOut.transform(widget.pulse!.value), child: c), child: glyph);
    }
    return SizedBox(
      height: _kUnit,
      child: Padding(
        padding: const EdgeInsets.only(bottom: _kGap),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0xFF020B4A), borderRadius: BorderRadius.circular(14)),
          child: Opacity(opacity: blur ? .7 : 1, child: glyph),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.index;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: _kUnit * 3 - _kGap,
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: 0,
          maxHeight: double.infinity,
          child: AnimatedBuilder(
            animation: Listenable.merge([_roll, _land]),
            builder: (context, _) {
              if (widget.rolling) {
                // strip + its first three symbols again, so the loop is seamless
                final dy = -_k * _kUnit * (1 - _roll.value);
                return Transform.translate(
                  offset: Offset(0, dy),
                  child: Column(children: [for (final s in [..._strip, ..._strip.take(3)]) _cell(s, blur: true)]),
                );
              }
              // [spare, t0, t1, t2, g0, g1, g2]: at rest the window shows t0..t2; it slides down from g0..g2.
              final e = Curves.easeOutBack.transform(_land.value);
              final dy = -_kUnit - 3 * _kUnit * (1 - e);
              final col = widget.column;
              return Transform.translate(
                offset: Offset(0, dy),
                child: Column(children: [
                  _cell(_fill[0]),
                  _cell(col[0]),
                  KeyedSubtree(key: ValueKey('reel_${i}_1'), child: _cell(col[1], win: true)),
                  _cell(col[2]),
                  _cell(_fill[1]),
                  _cell(_fill[2]),
                  _cell(_fill[3]),
                ]),
              );
            },
          ),
        ),
      ),
    );
  }
}
