import 'dart:math' as math;

import 'package:olimpin_cards/olimpin_cards.dart' show PlayingCard;

/// Suits: 0 spades, 1 hearts, 2 diamonds, 3 clubs (same as [PlayingCard]). Ranks: 1 (ace), 7-13 (8 is an 8, 11 jack, 12 queen, 13 king).
enum M29Phase { bidding, trump, playing, over }

/// What happened when a player put a bid in.
enum M29BidResult { next, bidWon, redeal }

/// What a played card did.
class M29Played {
  const M29Played({this.marriage = false});

  /// The player's team declared a marriage (king and queen of trump) with this card.
  final bool marriage;
}

/// The result of a finished trick.
class M29Trick {
  const M29Trick(this.winner, this.points, {this.last = false});
  final int winner, points;
  final bool last;
}

/// "29" (Twenty-Nine), the four-player trick-taking game of South Asia, in the shape most people play it.
///
/// * 32 cards (7 to ace). In each suit the order is J, 9, A, 10, K, Q, 8, 7 and they are worth 3, 2, 1, 1, 0, 0, 0, 0: 28 points in
///   all, and the last trick adds one more, which makes 29.
/// * Four players, two teams: players 0 and 2 (you and your partner) against 1 and 3. Everyone is dealt four cards, then bids once
///   (15 to 28, or passes). The highest bidder names the trump suit (shown openly here), then the other four cards are dealt.
/// * Follow the suit led if you can; otherwise play anything (a trump wins unless a higher trump is played).
/// * Marriage: a player who started with the king and queen of trump and whose team has won a trick declares the marriage when they
///   play either of them. It lowers the target of the bidding team by 4, or raises it by 4 when the other team declares it.
/// * The bidding team needs at least its target in points; it gets +1 game point if it makes it and -1 if not. A team that reaches
///   +3 wins the match and a team that falls to -3 loses it.
class Marriage29 {
  Marriage29([int? seed]) : _rng = math.Random(seed) {
    _dealFour();
  }

  final math.Random _rng;

  static const matchGoal = 3;
  static const minBid = 15, maxBid = 28;

  int dealer = 0;
  M29Phase phase = M29Phase.bidding;
  final List<List<PlayingCard>> hands = [[], [], [], []];
  final List<PlayingCard> _stock = [];

  // bidding
  int bidTurn = 1;
  int bid = 0, bidder = -1;

  /// What each player said: null = not yet, 0 = pass, otherwise the bid.
  final List<int?> bids = [null, null, null, null];
  int redeals = 0;

  // play
  int trump = 0;
  int turn = 0;
  final List<(int, PlayingCard)> trick = [];
  final List<PlayingCard> played = [];
  final List<int> teamPoints = [0, 0], teamTricks = [0, 0];
  final List<bool> marriage = [false, false];
  final List<bool> _pairHolder = [false, false, false, false];
  int lastWinner = -1;

  // result of the deal and of the match
  int target = 0;
  bool madeIt = false;
  final List<int> match = [0, 0];
  final List<int> captured = [0, 0];
  int? matchWinner;

  static int teamOf(int p) => p % 2;
  static const _strength = {11: 7, 9: 6, 1: 5, 10: 4, 13: 3, 12: 2, 8: 1, 7: 0};
  static int strength(PlayingCard c) => _strength[c.rank]!;
  static int cardPoints(PlayingCard c) => switch (c.rank) {
        11 => 3,
        9 => 2,
        1 || 10 => 1,
        _ => 0,
      };

  /// Suits in the order a hand is sorted in (black and red alternate).
  static const _suitOrder = [0, 1, 3, 2];

  bool get trickComplete => trick.length == 4;
  int get bidTeam => teamOf(bidder);

  /// The target of the bidding team, with any marriages counted.
  int get liveTarget => bid - (marriage[bidTeam] ? 4 : 0) + (marriage[1 - bidTeam] ? 4 : 0);

  // ------------------------------------------------------------------ dealing

  void _dealFour() {
    final deck = [
      for (var s = 0; s < 4; s++)
        for (final r in const [1, 7, 8, 9, 10, 11, 12, 13]) PlayingCard(s, r),
    ]..shuffle(_rng);
    for (final h in hands) {
      h.clear();
    }
    for (var i = 0; i < 4; i++) {
      for (var p = 0; p < 4; p++) {
        hands[p].add(deck.removeLast());
      }
    }
    _stock
      ..clear()
      ..addAll(deck);
    for (final h in hands) {
      _sort(h);
    }
    phase = M29Phase.bidding;
    bidTurn = (dealer + 1) % 4;
    bid = 0;
    bidder = -1;
    for (var i = 0; i < 4; i++) {
      bids[i] = null;
    }
    trick.clear();
    played.clear();
    for (var t = 0; t < 2; t++) {
      teamPoints[t] = 0;
      teamTricks[t] = 0;
      marriage[t] = false;
    }
    lastWinner = -1;
    target = 0;
    madeIt = false;
  }

  void _sort(List<PlayingCard> h) => h.sort((a, b) {
        if (a.suit != b.suit) return _suitOrder.indexOf(a.suit) - _suitOrder.indexOf(b.suit);
        return strength(b) - strength(a);
      });

  /// Starts the next deal of the same match (the dealer moves on).
  void nextDeal() {
    dealer = (dealer + 1) % 4;
    _dealFour();
  }

  /// A completely new match.
  void newMatch() {
    match[0] = match[1] = 0;
    captured[0] = captured[1] = 0;
    matchWinner = null;
    redeals = 0;
    nextDeal();
  }

  // ------------------------------------------------------------------ bidding

  /// Whether [n] is an allowed bid for the player whose turn it is.
  bool canBid(int n) => phase == M29Phase.bidding && n >= math.max(minBid, bid + 1) && n <= maxBid;

  /// Player [p] bids [n] (15 to 28) or passes with 0. Each player speaks once; if everyone passes the cards are dealt again.
  M29BidResult placeBid(int p, int n) {
    assert(phase == M29Phase.bidding && p == bidTurn);
    if (n > 0 && canBid(n)) {
      bid = n;
      bidder = p;
      bids[p] = n;
    } else {
      bids[p] = 0;
    }
    if (bids.every((b) => b != null)) {
      if (bidder < 0) {
        redeals++;
        nextDeal();
        return M29BidResult.redeal;
      }
      phase = M29Phase.trump;
      return M29BidResult.bidWon;
    }
    bidTurn = (p + 1) % 4;
    return M29BidResult.next;
  }

  /// How much the computer wants to bid with its first four cards (0 = pass).
  int aiBid(int p) {
    final h = hands[p];
    var pts = 0;
    final len = [0, 0, 0, 0];
    for (final c in h) {
      pts += cardPoints(c);
      len[c.suit]++;
    }
    var est = 10.5 + pts * 1.2 + (len.reduce(math.max) - 1) * 1.2;
    for (var s = 0; s < 4; s++) {
      if (h.contains(PlayingCard(s, 13)) && h.contains(PlayingCard(s, 12))) est += 1.5;
    }
    final want = est.floor();
    final next = math.max(minBid, bid + 1);
    return want >= next && next <= maxBid ? next : 0;
  }

  // ------------------------------------------------------------------ trump

  /// The suit the computer would name as trump.
  int aiTrump(int p) {
    final h = hands[p];
    var best = 0;
    var bestScore = -1.0;
    for (var s = 0; s < 4; s++) {
      final cards = h.where((c) => c.suit == s).toList();
      var sc = cards.length * 3.0;
      for (final c in cards) {
        sc += cardPoints(c) * 2 + strength(c) * .3;
      }
      if (cards.any((c) => c.rank == 13) && cards.any((c) => c.rank == 12)) sc += 3;
      if (sc > bestScore) {
        bestScore = sc;
        best = s;
      }
    }
    return best;
  }

  /// The bidder names [suit] as trump; the other four cards are dealt and play starts with the player after the dealer.
  void chooseTrump(int suit) {
    assert(phase == M29Phase.trump);
    trump = suit;
    for (var p = 0; p < 4; p++) {
      for (var i = 0; i < 4; i++) {
        hands[p].add(_stock.removeLast());
      }
      _sort(hands[p]);
      _pairHolder[p] = hands[p].contains(PlayingCard(trump, 13)) && hands[p].contains(PlayingCard(trump, 12));
    }
    phase = M29Phase.playing;
    turn = (dealer + 1) % 4;
  }

  // ------------------------------------------------------------------ play

  List<PlayingCard> legal(int p) {
    final h = hands[p];
    if (trick.isEmpty) return List.of(h);
    final led = trick.first.$2.suit;
    final follow = h.where((c) => c.suit == led).toList();
    return follow.isEmpty ? List.of(h) : follow;
  }

  bool canPlay(int p, PlayingCard c) => phase == M29Phase.playing && !trickComplete && turn == p && legal(p).contains(c);

  /// The player currently winning the trick and their card.
  (int, PlayingCard) get trickLeader {
    var best = trick.first;
    final led = trick.first.$2.suit;
    for (final e in trick.skip(1)) {
      if (_beats(e.$2, best.$2, led)) best = e;
    }
    return best;
  }

  bool _beats(PlayingCard a, PlayingCard b, int led) {
    if (a.suit == b.suit) return strength(a) > strength(b);
    if (a.suit == trump) return true;
    return false;
  }

  M29Played? playCard(int p, PlayingCard c) {
    if (!canPlay(p, c)) return null;
    hands[p].remove(c);
    var married = false;
    final team = teamOf(p);
    if (_pairHolder[p] && c.suit == trump && (c.rank == 12 || c.rank == 13) && teamTricks[team] >= 1 && !marriage[team]) {
      marriage[team] = true;
      married = true;
    }
    trick.add((p, c));
    if (!trickComplete) turn = (p + 1) % 4;
    return M29Played(marriage: married);
  }

  /// Settles a complete trick: the winner collects it and leads next. After the eighth trick the deal is scored.
  M29Trick resolveTrick() {
    assert(trickComplete);
    final win = trickLeader.$1;
    var pts = 0;
    for (final e in trick) {
      pts += cardPoints(e.$2);
      played.add(e.$2);
    }
    final lastTrick = hands[0].isEmpty;
    final team = teamOf(win);
    if (lastTrick) pts += 1;
    teamPoints[team] += pts;
    teamTricks[team]++;
    lastWinner = win;
    trick.clear();
    turn = win;
    if (lastTrick) _score();
    return M29Trick(win, pts, last: lastTrick);
  }

  void _score() {
    target = liveTarget;
    madeIt = teamPoints[bidTeam] >= target;
    match[bidTeam] += madeIt ? 1 : -1;
    captured[0] += teamPoints[0];
    captured[1] += teamPoints[1];
    for (var t = 0; t < 2; t++) {
      if (match[t] >= matchGoal) matchWinner = t;
      if (match[t] <= -matchGoal) matchWinner ??= 1 - t;
    }
    phase = M29Phase.over;
  }

  // ------------------------------------------------------------------ computer play

  bool _isTrumpCard(PlayingCard c) => c.suit == trump;

  /// Whether no unseen card of the same suit beats [c].
  bool _isMaster(int p, PlayingCard c) {
    final seen = <PlayingCard>{...played, ...hands[p], for (final e in trick) e.$2};
    for (final r in const [1, 7, 8, 9, 10, 11, 12, 13]) {
      final o = PlayingCard(c.suit, r);
      if (!seen.contains(o) && strength(o) > strength(c)) return false;
    }
    return true;
  }

  int _cost(PlayingCard c) => (_isTrumpCard(c) ? 100 : 0) + cardPoints(c) * 10 + strength(c);

  PlayingCard _cheapest(Iterable<PlayingCard> l) => l.reduce((a, b) => _cost(a) <= _cost(b) ? a : b);

  /// The card the computer plays as player [p].
  PlayingCard aiCard(int p) {
    final legals = legal(p);
    if (legals.length == 1) return legals.first;
    final team = teamOf(p);
    if (trick.isEmpty) return _aiLead(p, legals, team);
    final led = trick.first.$2.suit;
    final lead = trickLeader;
    final trickPts = trick.fold<int>(0, (a, e) => a + cardPoints(e.$2));
    final last = trick.length == 3;
    if (teamOf(lead.$1) == team) {
      // partner is winning: add points when it is safe, otherwise stay low
      final wc = lead.$2;
      final safe = last || (wc.suit == trump && strength(wc) >= 6) || (wc.suit != trump && wc.suit == led && _isMaster(p, wc));
      if (!safe) return _cheapest(legals);
      final pool = legals.where((c) => !_isTrumpCard(c)).toList();
      final from = pool.isEmpty ? legals : pool;
      return from.reduce((a, b) {
        final pa = cardPoints(a), pb = cardPoints(b);
        if (pa != pb) return pa > pb ? a : b;
        return strength(a) <= strength(b) ? a : b;
      });
    }
    final winners = legals.where((c) => _beats(c, lead.$2, led)).toList();
    if (winners.isNotEmpty) {
      final cheapest = winners.reduce((a, b) => (_isTrumpCard(a) ? 100 : 0) + strength(a) <= (_isTrumpCard(b) ? 100 : 0) + strength(b) ? a : b);
      final cutting = cheapest.suit != led;
      if (cutting && trickPts == 0 && strength(lead.$2) < 5) return _cheapest(legals);
      if (!cutting && !last && trickPts == 0 && strength(cheapest) >= 6) return _cheapest(legals);
      return cheapest;
    }
    return _cheapest(legals);
  }

  PlayingCard _aiLead(int p, List<PlayingCard> legals, int team) {
    final h = hands[p];
    // marriage: lead the king of trump when it can be declared
    if (_pairHolder[p] && !marriage[team] && teamTricks[team] >= 1) {
      for (final r in const [13, 12]) {
        final c = PlayingCard(trump, r);
        if (h.contains(c)) return c;
      }
    }
    final ours = teamOf(bidder) == team;
    final masters = legals.where((c) => _isMaster(p, c)).toList();
    final plain = masters.where((c) => !_isTrumpCard(c)).toList();
    if (plain.isNotEmpty) {
      return plain.reduce((a, b) => cardPoints(a) >= cardPoints(b) ? a : b);
    }
    final trumps = legals.where(_isTrumpCard).toList();
    if (ours && trumps.isNotEmpty && (trumps.length >= 3 || trumps.any((c) => strength(c) >= 6))) {
      return trumps.reduce((a, b) => strength(a) >= strength(b) ? a : b);
    }
    if (masters.isNotEmpty) return masters.first;
    return _cheapest(legals);
  }
}
