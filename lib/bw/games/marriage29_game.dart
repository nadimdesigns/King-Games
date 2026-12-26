import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import '../widgets/tap.dart';
import 'cards_engine.dart' show PlayingCard;
import 'cards_game.dart' show CardBack, CardFace, FeltPainter, SuitIcon;
import 'marriage29_engine.dart';
import 'play_kit.dart';

class Marriage29GameScreen extends StatelessWidget {
  const Marriage29GameScreen({super.key, this.seed});
  final int? seed;
  @override
  Widget build(BuildContext context) => GameFrame(
        id: 'marriage29',
        title: context.tr('Marriage 29', 'ম্যারেজ ২৯'),
        hint: context.tr(
          'You and North are a team. Win points with J(3) 9(2) A(1) 10(1). King+Queen of trump = Marriage (-4 target).',
          'আপনি ও উত্তর একটি দল। J(৩) 9(২) A(১) 10(১) জিতলে পয়েন্ট। ট্রাম্পের রাজা+রানি = ম্যারেজ (টার্গেট -৪)।',
        ),
        child: Marriage29Game(seed: seed),
      );
}

class Marriage29Game extends StatefulWidget {
  const Marriage29Game({super.key, this.seed, this.thinkDelay = const Duration(milliseconds: 750)});
  final int? seed;
  final Duration thinkDelay;
  @override
  State<Marriage29Game> createState() => Marriage29GameState();
}

class Marriage29GameState extends State<Marriage29Game> {
  late Marriage29 game = Marriage29(widget.seed);
  String message = '';
  bool newBest = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _drive());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _name(int p) => switch (p) {
        0 => context.tr('You', 'আপনি'),
        1 => context.tr('West', 'পশ্চিম'),
        2 => context.tr('North', 'উত্তর'),
        _ => context.tr('East', 'পূর্ব'),
      };

  void _later(VoidCallback f, {double factor = 1}) {
    _timer?.cancel();
    _timer = Timer(widget.thinkDelay * factor, () {
      if (!mounted) return;
      f();
    });
  }

  /// Moves the game on whenever it is the computer's turn.
  void _drive() {
    if (!mounted) return;
    final g = game;
    switch (g.phase) {
      case M29Phase.bidding:
        if (g.bidTurn != 0) {
          _later(() {
            final p = g.bidTurn;
            _afterBid(p, g.placeBid(p, g.aiBid(p)), g.bids[p] ?? 0);
          });
        }
      case M29Phase.trump:
        if (g.bidder != 0) {
          _later(() {
            final s = g.aiTrump(g.bidder);
            g.chooseTrump(s);
            Sfx.play('card', volume: .6);
            setState(() => message = context.tr('${_name(g.bidder)} named trump', '${_name(g.bidder)} ট্রাম্প বেছেছে'));
            _drive();
          }, factor: 1.2);
        }
      case M29Phase.playing:
        if (g.trickComplete) {
          _later(_collect, factor: 1.5);
        } else if (g.turn != 0) {
          _later(() {
            final p = g.turn;
            _played(p, g.playCard(p, g.aiCard(p)));
          });
        }
      case M29Phase.over:
        break;
    }
  }

  void _afterBid(int p, M29BidResult r, int n) {
    setState(() {
      switch (r) {
        case M29BidResult.redeal:
          message = context.tr('Everyone passed: new deal', 'সবাই পাস: নতুন বিলি');
        case M29BidResult.bidWon:
          message = context.tr('${_name(game.bidder)} won the bid at ${game.bid}', '${_name(game.bidder)} ${game.bid} ডেকে জিতেছে');
        case M29BidResult.next:
          message = n == 0 ? context.tr('${_name(p)}: Pass', '${_name(p)}: পাস') : context.tr('${_name(p)}: bid $n', '${_name(p)}: ডাক $n');
      }
    });
    Sfx.play('card', volume: .5);
    _drive();
  }

  void _played(int p, M29Played? r) {
    if (r == null) return;
    Sfx.play('card');
    setState(() {
      if (r.marriage) {
        final mine = Marriage29.teamOf(p) == 0;
        message = context.tr(
          'Marriage! ${mine ? 'Your team' : 'The other team'} declared it: target is now ${game.liveTarget}',
          'ম্যারেজ! ${mine ? 'আপনার দল' : 'অন্য দল'} ঘোষণা করেছে: টার্গেট এখন ${game.liveTarget}',
        );
      } else {
        message = '';
      }
    });
    if (r.marriage) Sfx.play('win_small', volume: .7);
    _drive();
  }

  void _collect() {
    final g = game;
    final t = g.resolveTrick();
    setState(() {
      message = t.winner == 0
          ? context.tr('You win the trick (+${t.points})', 'ট্রিক আপনার (+${t.points})')
          : context.tr('${_name(t.winner)} wins the trick (+${t.points})', '${_name(t.winner)} ট্রিক জিতেছে (+${t.points})');
    });
    if (g.phase == M29Phase.over) {
      _finish();
    } else {
      _drive();
    }
  }

  void _finish() {
    final g = game;
    if (g.matchWinner != null) {
      final won = g.matchWinner == 0;
      newBest = won && BestScores.submit('marriage29', g.captured[0]);
      if (!won) BestScores.noteGame();
      Sfx.play(won ? 'win_big' : 'win_small');
    } else {
      Sfx.play(g.madeIt == (g.bidTeam == 0) ? 'win_small' : 'shoot', volume: .8);
    }
    setState(() {});
  }

  void _next() {
    _timer?.cancel();
    setState(() {
      if (game.matchWinner != null) {
        game.newMatch();
      } else {
        game.nextDeal();
      }
      message = '';
      newBest = false;
    });
    _drive();
  }

  // ------------------------------------------------------------------ human input

  void _bid(int n) {
    final g = game;
    if (g.phase != M29Phase.bidding || g.bidTurn != 0) return;
    _afterBid(0, g.placeBid(0, n), n);
  }

  void _pickTrump(int s) {
    final g = game;
    if (g.phase != M29Phase.trump || g.bidder != 0) return;
    g.chooseTrump(s);
    Sfx.play('card', volume: .6);
    setState(() => message = '');
    _drive();
  }

  void _tapCard(PlayingCard c) {
    final g = game;
    if (!g.canPlay(0, c)) return;
    _played(0, g.playCard(0, c));
  }

  // ------------------------------------------------------------------ build

  bool get _myTurn => game.phase == M29Phase.playing && !game.trickComplete && game.turn == 0;

  @override
  Widget build(BuildContext context) {
    final g = game;
    final inPlay = g.phase == M29Phase.playing || g.phase == M29Phase.over;
    return Stack(children: [
      const Positioned.fill(child: CustomPaint(painter: FeltPainter())),
      Column(children: [
        const SizedBox(height: 6),
        _hud(context),
        const SizedBox(height: 4),
        _seatTop(context),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            return Stack(alignment: Alignment.center, children: [
              Positioned(left: 6, top: 0, bottom: 0, child: Center(child: _seatSide(context, 1))),
              Positioned(right: 6, top: 0, bottom: 0, child: Center(child: _seatSide(context, 3))),
              Center(child: SizedBox(width: math.min(box.maxWidth - 96, 230), height: math.min(box.maxHeight, 270), child: _table(context))),
            ]);
          }),
        ),
        SizedBox(height: 24, child: Center(child: Text(message, key: const ValueKey('m29_msg'), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)))),
        _hand(context, inPlay),
        const SizedBox(height: 6),
      ]),
      if (g.phase == M29Phase.over) _resultCard(context),
    ]);
  }

  Widget _hud(BuildContext context) {
    final g = game;
    final playing = g.phase == M29Phase.playing || g.phase == M29Phase.over;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (playing) ...[
          HudChip(context.tr('Bid ${g.bid}', 'ডাক ${g.bid}'), key: const ValueKey('m29_bid')),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: .4), borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(context.tr('Trump ', 'ট্রাম্প '), style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800)),
              SuitIcon(g.trump, 15, color: g.trump == 1 || g.trump == 2 ? const Color(0xFFFF6A5A) : Colors.white),
            ]),
          ),
          const SizedBox(width: 6),
          HudChip(context.tr('Target ${g.liveTarget}', 'টার্গেট ${g.liveTarget}'), key: const ValueKey('m29_target'), color: kGameGold),
          const SizedBox(width: 6),
          HudChip(context.tr('Us ${g.teamPoints[0]} · Them ${g.teamPoints[1]}', 'আমরা ${g.teamPoints[0]} · ওরা ${g.teamPoints[1]}'), key: const ValueKey('m29_points')),
        ] else
          HudChip(g.bidder < 0 ? context.tr('Bidding', 'ডাকাডাকি') : context.tr('Bid ${g.bid} · ${_name(g.bidder)}', 'ডাক ${g.bid} · ${_name(g.bidder)}'), key: const ValueKey('m29_bid')),
        const SizedBox(width: 6),
        HudChip(context.tr('Match ${g.match[0]} : ${g.match[1]}', 'ম্যাচ ${g.match[0]} : ${g.match[1]}'), key: const ValueKey('m29_match'), color: const Color(0xFFFFD27A)),
      ]),
    );
  }

  Widget _badge(BuildContext context, int p) {
    final g = game;
    final turn = (g.phase == M29Phase.bidding && g.bidTurn == p) || (g.phase == M29Phase.playing && !g.trickComplete && g.turn == p);
    final bidText = g.phase == M29Phase.bidding && g.bids[p] != null ? (g.bids[p] == 0 ? context.tr('Pass', 'পাস') : '${g.bids[p]}') : null;
    final isBidder = g.phase != M29Phase.bidding && g.bidder == p;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: turn ? kGameGold : Colors.transparent, width: 1.6),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(_name(p), style: TextStyle(color: p == 2 ? const Color(0xFF9BE7B5) : Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
        if (isBidder) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.gavel_rounded, size: 12, color: kGameGold)),
        if (bidText != null) Padding(padding: const EdgeInsets.only(left: 5), child: Text(bidText, style: const TextStyle(color: kGameGold, fontSize: 12, fontWeight: FontWeight.w900))),
      ]),
    );
  }

  Widget _seatTop(BuildContext context) {
    final n = game.hands[2].length;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _badge(context, 2),
      const SizedBox(height: 4),
      SizedBox(
        height: 46,
        width: n * 14.0 + 30,
        child: Stack(children: [
          for (var i = 0; i < n; i++) Positioned(left: i * 14.0, top: 0, child: const CardBack(width: 30, height: 44)),
        ]),
      ),
    ]);
  }

  Widget _seatSide(BuildContext context, int p) {
    final n = game.hands[p].length;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _badge(context, p),
      const SizedBox(height: 4),
      SizedBox(
        width: 40,
        height: n * 9.0 + 24,
        child: Stack(children: [
          for (var i = 0; i < n; i++) Positioned(left: 0, top: i * 9.0, child: const CardBack(width: 40, height: 28)),
        ]),
      ),
    ]);
  }

  Widget _table(BuildContext context) {
    final g = game;
    if (g.phase == M29Phase.bidding && g.bidTurn == 0) return _biddingPanel(context);
    if (g.phase == M29Phase.trump && g.bidder == 0) return _trumpPanel(context);
    const cw = 56.0, ch = 80.0;
    // where each seat's card lies, relative to the centre of the table
    const spots = {0: Offset(0, 56), 1: Offset(-62, -4), 2: Offset(0, -56), 3: Offset(62, -4)};
    const from = {0: Offset(0, 190), 1: Offset(-190, 0), 2: Offset(0, -190), 3: Offset(190, 0)};
    return Stack(clipBehavior: Clip.none, children: [
      for (final e in g.trick)
        Positioned.fill(
          key: ValueKey('trick_${e.$1}_${e.$2}'),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            builder: (context, t, child) {
              final o = Offset.lerp(from[e.$1]!, spots[e.$1]!, t)!;
              return Align(alignment: Alignment.center, child: Transform.translate(offset: o, child: Transform.rotate(angle: (e.$1 - 1.5) * .08, child: child)));
            },
            child: UnconstrainedBox(child: CardFace(e.$2, width: cw, height: ch, glow: g.trickComplete && g.trickLeader.$1 == e.$1)),
          ),
        ),
      if (g.phase == M29Phase.bidding || (g.phase == M29Phase.trump && g.bidder != 0))
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(14)),
            child: Text(
              g.phase == M29Phase.bidding ? context.tr('${_name(g.bidTurn)} is bidding…', '${_name(g.bidTurn)} ডাকছে…') : context.tr('${_name(g.bidder)} is choosing trump…', '${_name(g.bidder)} ট্রাম্প বাছছে…'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
        ),
    ]);
  }

  Widget _panel(Widget child) => Center(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(color: const Color(0xEE0A1226), borderRadius: BorderRadius.circular(18), border: Border.all(color: kGameGold)),
          child: child,
        ),
      );

  Widget _biddingPanel(BuildContext context) {
    final g = game;
    return _panel(Column(mainAxisSize: MainAxisSize.min, children: [
      Text(g.bid == 0 ? context.tr('Your bid', 'আপনার ডাক') : context.tr('Highest: ${g.bid} (${_name(g.bidder)})', 'সর্বোচ্চ: ${g.bid} (${_name(g.bidder)})'), style: const TextStyle(color: kGameInk, fontSize: 14, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Wrap(spacing: 5, runSpacing: 5, alignment: WrapAlignment.center, children: [
        for (var n = Marriage29.minBid; n <= Marriage29.maxBid; n++)
          BwTap(
            onTap: g.canBid(n) ? () => _bid(n) : () {},
            child: Container(
              key: ValueKey('m29_bid_$n'),
              width: 34,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9),
                gradient: g.canBid(n) ? const LinearGradient(colors: [Color(0xFFFFE27A), Color(0xFFE3A01A)]) : null,
                color: g.canBid(n) ? null : Colors.white12,
              ),
              child: Text('$n', style: TextStyle(color: g.canBid(n) ? const Color(0xFF3A1D00) : Colors.white30, fontWeight: FontWeight.w900, fontSize: 14)),
            ),
          ),
      ]),
      const SizedBox(height: 8),
      BwTap(
        onTap: () => _bid(0),
        child: Container(
          key: const ValueKey('m29_pass'),
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 7),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white54)),
          child: Text(context.tr('Pass', 'পাস'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        ),
      ),
    ]));
  }

  Widget _trumpPanel(BuildContext context) {
    return _panel(Column(mainAxisSize: MainAxisSize.min, children: [
      Text(context.tr('You won the bid at ${game.bid}. Pick trump', 'আপনি ${game.bid} ডেকে জিতেছেন। ট্রাম্প বাছুন'), textAlign: TextAlign.center, style: const TextStyle(color: kGameInk, fontSize: 14, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Row(mainAxisSize: MainAxisSize.min, children: [
        for (var s = 0; s < 4; s++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: BwTap(
              onTap: () => _pickTrump(s),
              child: Container(key: ValueKey('m29_trump_$s'), width: 46, height: 46, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)), child: Center(child: SuitIcon(s, 26, color: s == 1 || s == 2 ? const Color(0xFFD93025) : const Color(0xFF1A1A1A)))),
            ),
          ),
      ]),
    ]));
  }

  Widget _hand(BuildContext context, bool inPlay) {
    final g = game;
    final cards = g.hands[0];
    return SizedBox(
      height: 112,
      child: LayoutBuilder(builder: (context, box) {
        const cw = 64.0, ch = 94.0;
        final n = cards.length;
        final w = box.maxWidth - 16;
        final step = n <= 1 ? 0.0 : math.min(cw + 8, (w - cw) / (n - 1));
        final total = cw + step * (n - 1);
        final left0 = (box.maxWidth - total) / 2;
        return Stack(children: [
          for (var i = 0; i < n; i++)
            Positioned(
              left: left0 + i * step,
              bottom: 2,
              child: BwTap(
                onTap: () => _tapCard(cards[i]),
                child: AnimatedContainer(
                  key: ValueKey('m29_hand_$i'),
                  duration: const Duration(milliseconds: 140),
                  transform: Matrix4.translationValues(0, _myTurn && g.canPlay(0, cards[i]) ? -12 : 0, 0),
                  child: ColorFiltered(
                    colorFilter: ColorFilter.mode(_myTurn && !g.canPlay(0, cards[i]) ? const Color(0x66000A1E) : const Color(0x00000000), BlendMode.srcATop),
                    child: CardFace(cards[i], width: cw, height: ch, glow: _myTurn && g.canPlay(0, cards[i])),
                  ),
                ),
              ),
            ),
        ]);
      }),
    );
  }

  Widget _resultCard(BuildContext context) {
    final g = game;
    final us = g.bidTeam == 0;
    final won = g.madeIt == us; // our team won this deal
    final matchOver = g.matchWinner != null;
    final lines = <String>[
      context.tr('${_name(g.bidder)} bid ${g.bid}, target ${g.target}', '${_name(g.bidder)} ডেকেছিল ${g.bid}, টার্গেট ${g.target}'),
      context.tr('Points: Us ${g.teamPoints[0]} · Them ${g.teamPoints[1]}', 'পয়েন্ট: আমরা ${g.teamPoints[0]} · ওরা ${g.teamPoints[1]}'),
      if (g.marriage[0]) context.tr('Your team had a marriage', 'আপনার দলের ম্যারেজ ছিল'),
      if (g.marriage[1]) context.tr('The other team had a marriage', 'অন্য দলের ম্যারেজ ছিল'),
      context.tr('Match: Us ${g.match[0]} · Them ${g.match[1]} (first to ${Marriage29.matchGoal} wins)', 'ম্যাচ: আমরা ${g.match[0]} · ওরা ${g.match[1]} (${Marriage29.matchGoal} পেলে জয়)'),
    ];
    final String title;
    if (matchOver) {
      title = g.matchWinner == 0 ? context.tr('You won the match!', 'আপনারা ম্যাচ জিতেছেন!') : context.tr('The other team won the match', 'অন্য দল ম্যাচ জিতেছে');
    } else if (g.madeIt) {
      title = us ? context.tr('Your team made the bid!', 'আপনার দল ডাক পূরণ করেছে!') : context.tr('They made their bid', 'ওরা ডাক পূরণ করেছে');
    } else {
      title = us ? context.tr('Your team fell short', 'আপনার দল পারেনি') : context.tr('You stopped their bid!', 'আপনারা ওদের ডাক আটকেছেন!');
    }
    return ResultCard(
      emoji: (matchOver ? g.matchWinner == 0 : won) ? '🏆' : '🃏',
      title: title,
      lines: lines,
      newBest: newBest,
      againLabel: matchOver ? context.tr('New match', 'নতুন ম্যাচ') : context.tr('Next deal', 'পরের বিলি'),
      onAgain: _next,
    );
  }
}
