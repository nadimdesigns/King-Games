import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../i18n.dart';
import '../sfx.dart';
import '../widgets/tap.dart';
import 'play_scaffold.dart';
import 'play_wallet.dart';
import 'win_celebration.dart';

enum PokerHand { none, jacksOrBetter, twoPair, threeKind, straight, flush, fullHouse, fourKind, straightFlush, royalFlush }

/// Pay per 1 staked (Jacks or Better, 9/6 table).
const Map<PokerHand, int> kPokerPays = {
  PokerHand.royalFlush: 250,
  PokerHand.straightFlush: 50,
  PokerHand.fourKind: 25,
  PokerHand.fullHouse: 9,
  PokerHand.flush: 6,
  PokerHand.straight: 4,
  PokerHand.threeKind: 3,
  PokerHand.twoPair: 2,
  PokerHand.jacksOrBetter: 1,
};

const Map<PokerHand, String> kPokerNames = {
  PokerHand.royalFlush: 'Royal Flush',
  PokerHand.straightFlush: 'Straight Flush',
  PokerHand.fourKind: 'Four of a Kind',
  PokerHand.fullHouse: 'Full House',
  PokerHand.flush: 'Flush',
  PokerHand.straight: 'Straight',
  PokerHand.threeKind: 'Three of a Kind',
  PokerHand.twoPair: 'Two Pair',
  PokerHand.jacksOrBetter: 'Jacks or Better',
  PokerHand.none: 'No win',
};

/// Cards are 0..51: rank = c % 13 (0 = deuce … 12 = ace), suit = c ~/ 13.
PokerHand evaluatePoker(List<int> cards) {
  assert(cards.length == 5);
  final ranks = cards.map((c) => c % 13).toList()..sort();
  final flush = cards.map((c) => c ~/ 13).toSet().length == 1;
  final counts = <int, int>{};
  for (final r in ranks) {
    counts[r] = (counts[r] ?? 0) + 1;
  }
  final shape = counts.values.toList()..sort((a, b) => b.compareTo(a));
  final distinct = counts.length == 5;
  final wheel = ranks.join(',') == '0,1,2,3,12'; // A-2-3-4-5
  final straight = distinct && (ranks.last - ranks.first == 4 || wheel);
  if (straight && flush) return ranks.first == 8 ? PokerHand.royalFlush : PokerHand.straightFlush;
  if (shape[0] == 4) return PokerHand.fourKind;
  if (shape[0] == 3 && shape[1] == 2) return PokerHand.fullHouse;
  if (flush) return PokerHand.flush;
  if (straight) return PokerHand.straight;
  if (shape[0] == 3) return PokerHand.threeKind;
  if (shape[0] == 2 && shape[1] == 2) return PokerHand.twoPair;
  if (shape[0] == 2 && counts.entries.any((e) => e.value == 2 && e.key >= 9)) return PokerHand.jacksOrBetter;
  return PokerHand.none;
}

const _rankLabels = ['2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A'];
const _suitLabels = ['♣', '♦', '♥', '♠'];

class VideoPokerScreen extends StatefulWidget {
  const VideoPokerScreen({super.key, this.rng});
  final Random? rng;
  @override
  State<VideoPokerScreen> createState() => _VideoPokerScreenState();
}

enum _Phase { idle, dealt }

class _VideoPokerScreenState extends State<VideoPokerScreen> {
  static const bets = [10, 20, 50, 100, 200, 500, 1000];
  late final Random _rng = widget.rng ?? Random();
  int _betIdx = 0;
  _Phase _phase = _Phase.idle;
  List<int> _deck = [];
  List<int> _hand = [];
  final List<bool> _held = List.filled(5, false);
  PokerHand? _result;
  int _won = 0;
  final List<int> _ver = List.filled(5, 0); // bumps whenever a card is dealt so it flips in again
  Timer? _celebrate;

  int get _bet => bets[_betIdx];

  void _deal() {
    if (!playWallet.spend(_bet)) return notEnoughCoins(context);
    _deck = List.generate(52, (i) => i)..shuffle(_rng);
    Sfx.play('card');
    setState(() {
      for (var i = 0; i < 5; i++) {
        _ver[i]++;
      }
      _hand = _deck.sublist(0, 5);
      _deck = _deck.sublist(5);
      for (var i = 0; i < 5; i++) {
        _held[i] = false;
      }
      _phase = _Phase.dealt;
      _result = null;
      _won = 0;
    });
  }

  void _draw() {
    final next = [..._hand];
    var k = 0;
    for (var i = 0; i < 5; i++) {
      if (!_held[i]) {
        next[i] = _deck[k++];
        _ver[i]++;
      }
    }
    Sfx.play('card');
    final r = evaluatePoker(next);
    final pay = _bet * (kPokerPays[r] ?? 0);
    if (pay > 0) playWallet.win(pay);
    if (pay > _bet) {
      _celebrate = Timer(const Duration(milliseconds: 900), () {
        if (mounted) showWinCelebration(context, amount: pay, bet: _bet, subtitle: kPokerNames[r]);
      });
    }
    setState(() {
      _hand = next;
      _phase = _Phase.idle;
      _result = r;
      _won = pay;
    });
  }

  @override
  void dispose() {
    _celebrate?.cancel();
    super.dispose();
  }

  Widget _card(int i, double w) {
    final back = _hand.isEmpty;
    final c = back ? 0 : _hand[i];
    final red = (c ~/ 13) == 1 || (c ~/ 13) == 2;
    final held = _held[i] && _phase == _Phase.dealt;
    return BwTap(
      key: ValueKey('card_$i'),
      onTap: _phase == _Phase.dealt ? () => setState(() => _held[i] = !_held[i]) : null,
      haptic: false,
      scale: .97,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          height: 22,
          alignment: Alignment.center,
          child: held ? Text(context.tr('HELD', 'রাখা'), key: ValueKey('held_$i'), style: const TextStyle(color: kGold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1)) : null,
        ),
        TweenAnimationBuilder<double>(
          key: ValueKey('flip_${i}_${_ver[i]}'),
          tween: Tween(begin: _hand.isEmpty ? 1 : 0, end: 1),
          duration: Duration(milliseconds: 420 + i * 70),
          curve: Curves.easeOutBack,
          builder: (context, v, child) => Opacity(
            opacity: v.clamp(0.0, 1.0),
            child: Transform(alignment: Alignment.center, transform: Matrix4.identity()..setEntry(3, 2, .0012)..rotateY((1 - v) * pi / 2)..translateByDouble(0, (1 - v) * -26, 0, 1), child: child),
          ),
          child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: w,
          height: w * 1.4,
          transform: Matrix4.translationValues(0, held ? -6 : 0, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: back ? null : Colors.white,
            gradient: back ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3A74FF), Color(0xFF14246B)]) : null,
            border: Border.all(color: held ? kGold : Colors.white70, width: held ? 3 : 1.4),
          ),
          child: back
              ? const Center(child: Text('♠', style: TextStyle(color: Colors.white54, fontSize: 30)))
              : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(_rankLabels[c % 13], key: ValueKey('rank_$i'), style: TextStyle(color: red ? const Color(0xFFD7263D) : const Color(0xFF14141C), fontSize: w * .38, fontWeight: FontWeight.w800, height: 1.05)),
                  Text(_suitLabels[c ~/ 13], style: TextStyle(color: red ? const Color(0xFFD7263D) : const Color(0xFF14141C), fontSize: w * .42, height: 1)),
                ]),
        )),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final msg = _phase == _Phase.dealt
        ? context.tr('Tap cards to HOLD, then DRAW', 'রাখতে কার্ডে ট্যাপ করুন, তারপর DRAW')
        : _result == null
            ? context.tr('Press DEAL', 'DEAL চাপুন')
            : _won > 0
                ? '${kPokerNames[_result]!}  +${groupInt(_won)}'
                : context.tr('No win — try again', 'জেতেননি — আবার চেষ্টা করুন');
    return PlayScaffold(
      title: 'Video Poker',
      child: LayoutBuilder(builder: (context, box) {
        final cw = ((box.maxWidth - 32 - 4 * 8) / 5).clamp(40.0, 76.0);
        return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), children: [
          PlayPanel(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Column(children: [
              for (final e in kPokerPays.entries)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                  margin: const EdgeInsets.symmetric(vertical: 1),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), color: _result == e.key ? kGold.withValues(alpha: .25) : null),
                  child: Row(children: [
                    Expanded(child: Text(kPokerNames[e.key]!, style: TextStyle(color: _result == e.key ? kGold : Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600))),
                    Text('×${e.value}', style: TextStyle(color: _result == e.key ? kGold : const Color(0xFF9FB0FF), fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < 5; i++) ...[if (i > 0) const SizedBox(width: 8), _card(i, cw)],
          ]),
          const SizedBox(height: 10),
          Center(child: Text(msg, key: const ValueKey('vp_msg'), textAlign: TextAlign.center, style: TextStyle(color: _won > 0 ? kGold : Colors.white, fontSize: 17, fontWeight: FontWeight.w800))),
          const SizedBox(height: 14),
          Center(child: BetPicker(bets: bets, index: _betIdx, enabled: _phase == _Phase.idle, onChanged: (i) => setState(() => _betIdx = i))),
          const SizedBox(height: 14),
          PlayButton(key: const ValueKey('vp_action'), label: _phase == _Phase.dealt ? 'DRAW' : 'DEAL', height: 56, onTap: _phase == _Phase.dealt ? _draw : _deal),
        ]);
      }),
    );
  }
}
