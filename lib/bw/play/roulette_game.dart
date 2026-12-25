import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../i18n.dart';
import '../sfx.dart';
import '../widgets/art.dart';
import '../widgets/common.dart';
import '../widgets/tap.dart';
import 'play_scaffold.dart';
import 'play_wallet.dart';
import 'win_celebration.dart';

const Set<int> kRouletteReds = {1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36};

enum PocketColor { green, red, black }

PocketColor pocketColor(int n) => n == 0 ? PocketColor.green : (kRouletteReds.contains(n) ? PocketColor.red : PocketColor.black);

/// Bet keys: `n17` (straight up), `red` `black` `odd` `even` `low` (1-18) `high` (19-36), `d1..d3` (dozens), `c1..c3` (columns).
/// Returns what a winning bet returns per unit staked, stake included (so 36 for a straight-up win, 2 for red), 0 when it loses.
int rouletteMultiplier(String key, int result) {
  if (key.startsWith('n')) return int.parse(key.substring(1)) == result ? 36 : 0;
  if (result == 0) return 0;
  final win = switch (key) {
    'red' => pocketColor(result) == PocketColor.red,
    'black' => pocketColor(result) == PocketColor.black,
    'odd' => result.isOdd,
    'even' => result.isEven,
    'low' => result <= 18,
    'high' => result >= 19,
    'd1' => result <= 12,
    'd2' => result >= 13 && result <= 24,
    'd3' => result >= 25,
    'c1' => result % 3 == 1,
    'c2' => result % 3 == 2,
    'c3' => result % 3 == 0,
    _ => false,
  };
  if (!win) return 0;
  return key.startsWith('d') || key.startsWith('c') ? 3 : 2;
}

/// Total returned for all [stakes] (key -> chips) when [result] comes up.
int rouletteReturn(Map<String, int> stakes, int result) => stakes.entries.fold(0, (sum, e) => sum + e.value * rouletteMultiplier(e.key, result));

Color _pocketPaint(int n) => switch (pocketColor(n)) {
      PocketColor.green => const Color(0xFF138A45),
      PocketColor.red => const Color(0xFFD7263D),
      PocketColor.black => const Color(0xFF14141C),
    };

class RouletteGameScreen extends StatefulWidget {
  const RouletteGameScreen({super.key, this.rng});
  final Random? rng;
  @override
  State<RouletteGameScreen> createState() => _RouletteGameScreenState();
}

class _RouletteGameScreenState extends State<RouletteGameScreen> with SingleTickerProviderStateMixin {
  static const chips = [10, 50, 100, 500, 1000];
  late final Random _rng = widget.rng ?? Random();
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..addStatusListener(_onSpinStatus);
  late final Animation<double> _turns = Tween<double>(begin: 0, end: 4).animate(CurvedAnimation(parent: _spin, curve: Curves.easeOutCubic));

  int _chip = 0;
  final Map<String, int> _stakes = {};
  Map<String, int> _previous = {};
  final List<int> _history = [];
  int? _result;
  int _lastReturn = 0;
  int _lastStake = 0;
  bool _spinning = false;
  Timer? _celebrate;

  int get _staked => _stakes.values.fold(0, (a, b) => a + b);

  void _place(String key) {
    if (_spinning) return;
    final c = chips[_chip];
    if (!playWallet.spend(c)) return notEnoughCoins(context);
    Sfx.play('chip');
    setState(() => _stakes[key] = (_stakes[key] ?? 0) + c);
  }

  void _clear() {
    if (_spinning || _stakes.isEmpty) return;
    playWallet.win(_staked);
    setState(_stakes.clear);
  }

  void _rebet() {
    if (_spinning || _previous.isEmpty) return;
    final total = _previous.values.fold(0, (a, b) => a + b);
    if (total > playWallet.coins + _staked) return notEnoughCoins(context);
    playWallet.win(_staked); // take back what is on the table, then repeat the last round
    playWallet.spend(total);
    setState(() {
      _stakes
        ..clear()
        ..addAll(_previous);
    });
  }

  void _go() {
    if (_spinning) return;
    if (_stakes.isEmpty) return showToast(context, context.tr('Place a bet first', 'আগে বেট ধরুন'));
    setState(() {
      _spinning = true;
      _result = null;
    });
    Sfx.play('spin');
    _spin.forward(from: 0);
  }

  void _onSpinStatus(AnimationStatus s) {
    if (s != AnimationStatus.completed || !mounted) return;
    final r = _rng.nextInt(37);
    final back = rouletteReturn(_stakes, r);
    if (back > 0) playWallet.win(back);
    Sfx.play('tick');
    final net0 = back - _staked, stake0 = _staked;
    if (net0 > 0) {
      _celebrate = Timer(const Duration(milliseconds: 700), () {
        if (mounted) showWinCelebration(context, amount: net0, bet: stake0, subtitle: '${context.tr('Number', 'নম্বর')} $r');
      });
    }
    setState(() {
      _result = r;
      _lastStake = _staked;
      _lastReturn = back;
      _history.insert(0, r);
      if (_history.length > 12) _history.removeLast();
      _previous = Map.of(_stakes);
      _stakes.clear();
      _spinning = false;
    });
  }

  @override
  void dispose() {
    _celebrate?.cancel();
    _spin.dispose();
    super.dispose();
  }

  Widget _cell(String key, String label, {required Color color, double? w, double h = 36, double fs = 12.5, int? number}) {
    final stake = _stakes[key] ?? 0;
    final hit = number != null && number == _result;
    final child = Container(
      width: w,
      height: h,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6), border: Border.all(color: hit ? kGold : Colors.white24, width: hit ? 2.2 : .8)),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        Text(label, maxLines: 1, style: TextStyle(color: Colors.white, fontSize: fs, fontWeight: FontWeight.w700)),
        if (stake > 0)
          Positioned(
            right: -2,
            top: -h / 2 + 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(color: kGold, borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white, width: 1)),
              child: Text(stake >= 1000 ? '${stake ~/ 1000}k' : '$stake', style: const TextStyle(color: Color(0xFF3A2200), fontSize: 9.5, fontWeight: FontWeight.w800)),
            ),
          ),
      ]),
    );
    return BwTap(key: ValueKey('rl_$key'), onTap: _spinning ? null : () => _place(key), haptic: false, scale: .94, child: child);
  }

  Widget _row(List<Widget> cells) => Row(children: [for (var i = 0; i < cells.length; i++) ...[if (i > 0) const SizedBox(width: 3), Expanded(child: cells[i])]]);

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF4A1A1F);
    final net = _lastReturn - _lastStake;
    final status = _spinning
        ? context.tr('No more bets…', 'আর বেট নয়…')
        : _result == null
            ? context.tr('Place your chips, then SPIN', 'চিপ বসান, তারপর SPIN')
            : net > 0
                ? context.tr('WIN +${groupInt(net)}', 'জিতেছেন +${groupInt(net)}')
                : net == 0
                    ? context.tr('Even — bet returned', 'সমান সমান')
                    : context.tr('Lost ${groupInt(-net)}', 'হেরেছেন ${groupInt(-net)}');
    return PlayScaffold(
      title: 'Roulette',
      child: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 10), children: [
            PlayPanel(
              child: Row(children: [
                SizedBox(
                  width: 112,
                  height: 112,
                  child: Stack(children: [
                    RotationTransition(turns: _turns, child: const CustomPaint(size: Size(112, 112), painter: RoulettePainter())),
                    // the ball runs against the wheel and settles at the top
                    AnimatedBuilder(
                      animation: _spin,
                      builder: (context, _) {
                        final a = -pi / 2 - 7 * 2 * pi * Curves.easeOutCubic.transform(_spin.value);
                        final rr = 56 * (.9 - .12 * Curves.easeIn.transform(_spin.value));
                        return Positioned(left: 56 + rr * cos(a) - 5, top: 56 + rr * sin(a) - 5, child: Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .5), blurRadius: 3)])));
                      },
                    ),
                  ]),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        key: const ValueKey('rl_result'),
                        width: 54,
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: _result == null ? navy : _pocketPaint(_result!), border: Border.all(color: kGold, width: 2)),
                        child: Text(_result?.toString() ?? '–', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(status, key: const ValueKey('rl_status'), style: TextStyle(color: net > 0 && !_spinning ? kGold : Colors.white, fontSize: 15, fontWeight: FontWeight.w800))),
                    ]),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 24,
                      child: ListView(scrollDirection: Axis.horizontal, children: [
                        for (final n in _history)
                          Container(
                            margin: const EdgeInsets.only(right: 4),
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: _pocketPaint(n)),
                            child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                          ),
                      ]),
                    ),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            PlayPanel(
              padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
              child: Column(children: [
                _cell('n0', '0', color: _pocketPaint(0), h: 34, number: 0),
                const SizedBox(height: 4),
                for (final top in const [3, 2, 1]) ...[
                  _row([for (var k = 0; k < 12; k++) _cell('n${top + k * 3}', '${top + k * 3}', color: _pocketPaint(top + k * 3), h: 36, fs: 11.5, number: top + k * 3)]),
                  const SizedBox(height: 3),
                ],
                const SizedBox(height: 3),
                _row([_cell('d1', '1st 12', color: navy, h: 32), _cell('d2', '2nd 12', color: navy, h: 32), _cell('d3', '3rd 12', color: navy, h: 32)]),
                const SizedBox(height: 3),
                _row([_cell('c1', 'Col 1 · 2:1', color: navy, h: 32, fs: 11.5), _cell('c2', 'Col 2 · 2:1', color: navy, h: 32, fs: 11.5), _cell('c3', 'Col 3 · 2:1', color: navy, h: 32, fs: 11.5)]),
                const SizedBox(height: 3),
                _row([
                  _cell('low', '1-18', color: navy, h: 34, fs: 11),
                  _cell('even', 'EVEN', color: navy, h: 34, fs: 11),
                  _cell('red', 'RED', color: _pocketPaint(1), h: 34, fs: 11),
                  _cell('black', 'BLACK', color: _pocketPaint(2), h: 34, fs: 11),
                  _cell('odd', 'ODD', color: navy, h: 34, fs: 11),
                  _cell('high', '19-36', color: navy, h: 34, fs: 11),
                ]),
                const SizedBox(height: 8),
                Text(context.tr('Number pays 35:1 · Red/Black, Odd/Even, 1-18/19-36 pay 1:1 · 0 loses outside bets', 'নম্বর ৩৫:১ · লাল/কালো, জোড়/বিজোড়, ১-১৮/১৯-৩৬ ১:১ · ০ এলে বাইরের বেট হারে'),
                    textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFD9C08F), fontSize: 10.5)),
              ]),
            ),
          ]),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          decoration: const BoxDecoration(color: Color(0xFF1E1114), border: Border(top: BorderSide(color: kPlayBorder))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(child: Text('${context.tr('On table', 'টেবিলে')}: ${groupInt(_staked)}', key: const ValueKey('rl_staked'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
              BetPicker(bets: chips, index: _chip, enabled: !_spinning, onChanged: (i) => setState(() => _chip = i)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(flex: 3, child: PlayButton(key: const ValueKey('rl_clear'), label: context.tr('CLEAR', 'মুছুন'), height: 46, secondary: true, onTap: _spinning || _stakes.isEmpty ? null : _clear)),
              const SizedBox(width: 8),
              Expanded(flex: 3, child: PlayButton(key: const ValueKey('rl_rebet'), label: context.tr('REBET', 'আবার'), height: 46, secondary: true, onTap: _spinning || _previous.isEmpty ? null : _rebet)),
              const SizedBox(width: 8),
              Expanded(flex: 4, child: PlayButton(key: const ValueKey('rl_spin'), label: 'SPIN', height: 46, onTap: _spinning ? null : _go)),
            ]),
          ]),
        ),
      ]),
    );
  }
}
