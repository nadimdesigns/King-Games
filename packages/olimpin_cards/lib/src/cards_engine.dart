import 'dart:math' as math;

/// Suits: 0 spades, 1 hearts, 2 diamonds, 3 clubs. Ranks: 1 (ace) to 13 (king).
class PlayingCard {
  const PlayingCard(this.suit, this.rank);
  final int suit, rank;
  bool get red => suit == 1 || suit == 2;
  String get rankLabel => const ['', 'A', '2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K'][rank];

  /// Penalty points when stuck in a hand at the end of a round.
  int get points => rank == 8 ? 50 : (rank >= 11 ? 10 : rank);

  @override
  bool operator ==(Object other) => other is PlayingCard && other.suit == suit && other.rank == rank;
  @override
  int get hashCode => suit * 16 + rank;
  @override
  String toString() => '$rankLabel${'SHDC'[suit]}';
}

/// "Crazy Eights" for a player (index 0) and the computer (index 1). Play a card of the same suit or rank as the top card; an 8
/// is wild and lets you name the suit. If you cannot play you draw until you can. First to empty their hand wins.
class CrazyEights {
  CrazyEights([int? seed]) : _rng = math.Random(seed) {
    deal();
  }

  final math.Random _rng;
  final List<PlayingCard> drawPile = [];
  final List<PlayingCard> discard = [];
  final List<List<PlayingCard>> hands = [[], []];
  int turn = 0;

  /// The suit that must be followed (differs from the top card's suit after an 8).
  int suit = 0;
  int? winner;

  PlayingCard get top => discard.last;

  void deal() {
    drawPile
      ..clear()
      ..addAll([for (var s = 0; s < 4; s++) for (var r = 1; r <= 13; r++) PlayingCard(s, r)])
      ..shuffle(_rng);
    discard.clear();
    hands[0].clear();
    hands[1].clear();
    for (var i = 0; i < 7; i++) {
      hands[0].add(drawPile.removeLast());
      hands[1].add(drawPile.removeLast());
    }
    // the starting card is never an 8
    var first = drawPile.removeLast();
    while (first.rank == 8) {
      drawPile.insert(0, first);
      first = drawPile.removeLast();
    }
    discard.add(first);
    suit = first.suit;
    turn = 0;
    winner = null;
  }

  bool canPlay(PlayingCard c) => c.rank == 8 || c.suit == suit || c.rank == top.rank;

  List<PlayingCard> playable(int who) => [for (final c in hands[who]) if (canPlay(c)) c];

  /// Plays [c] for [who]. [chosen] is the suit named when [c] is an 8. Returns false when the move is not allowed.
  bool play(int who, PlayingCard c, {int? chosen}) {
    if (winner != null || who != turn || !hands[who].contains(c) || !canPlay(c)) return false;
    hands[who].remove(c);
    discard.add(c);
    suit = c.rank == 8 ? (chosen ?? _bestSuit(hands[who])) : c.suit;
    if (hands[who].isEmpty) {
      winner = who;
    } else {
      turn = 1 - who;
    }
    return true;
  }

  /// Draws one card for [who] (only allowed while they have nothing to play). Returns the card, or null when it could not.
  PlayingCard? draw(int who) {
    if (winner != null || who != turn || playable(who).isNotEmpty) return null;
    if (drawPile.isEmpty) _recycle();
    if (drawPile.isEmpty) {
      turn = 1 - who; // nothing left to draw: pass
      return null;
    }
    final c = drawPile.removeLast();
    hands[who].add(c);
    return c;
  }

  void _recycle() {
    if (discard.length <= 1) return;
    final keep = discard.removeLast();
    drawPile.addAll(discard..shuffle(_rng));
    discard
      ..clear()
      ..add(keep);
  }

  /// Whether [who] is stuck: no playable card and nothing to draw.
  bool get blocked => playable(turn).isEmpty && drawPile.isEmpty && discard.length <= 1;

  int _bestSuit(List<PlayingCard> hand) {
    final n = [0, 0, 0, 0];
    for (final c in hand) {
      if (c.rank != 8) n[c.suit]++;
    }
    var best = suit;
    for (var s = 0; s < 4; s++) {
      if (n[s] > n[best]) best = s;
    }
    return best;
  }

  /// The computer's turn: plays a card if it can, otherwise draws until it can. Returns a short description for the UI.
  ({PlayingCard? played, int drawn}) computerTurn() {
    var drawn = 0;
    while (winner == null && turn == 1) {
      final options = playable(1);
      if (options.isEmpty) {
        final c = draw(1);
        if (c == null) return (played: null, drawn: drawn);
        drawn++;
        continue;
      }
      // prefer a normal card of the suit it holds most of; keep 8s for emergencies
      final normal = options.where((c) => c.rank != 8).toList();
      PlayingCard pick;
      if (normal.isNotEmpty) {
        final count = [0, 0, 0, 0];
        for (final c in hands[1]) {
          count[c.suit]++;
        }
        normal.sort((a, b) => (count[b.suit] * 20 + b.points).compareTo(count[a.suit] * 20 + a.points));
        pick = normal.first;
      } else {
        pick = options.first;
      }
      play(1, pick);
      return (played: pick, drawn: drawn);
    }
    return (played: null, drawn: drawn);
  }

  int get playerPoints => hands[1].fold(0, (a, c) => a + c.points);
}
