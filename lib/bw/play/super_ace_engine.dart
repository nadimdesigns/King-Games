import 'dart:math';

/// Pure game maths for the "Super Ace" slot: 5 reels x 4 rows, 1,024 ways, golden cards that turn wild, cascading wins with a
/// growing multiplier and free spins. No Flutter in here so it can be simulated and unit-tested.

const int kCols = 5, kRows = 4;

/// Symbol ids: 0-3 suits (low), 4-7 J Q K A (high), then the specials.
const int kWild = 8, kScatter = 9;
const int kNormalSymbols = 8;

/// Weight of each symbol 0..7 on a reel.
const List<int> kSymbolWeights = [22, 20, 18, 16, 13, 10, 8, 6];

/// Chance that a freshly dealt card on reels 2-4 is golden.
const double kGoldenChance = 0.10;

/// Golden cards are much more common in free games, which is what makes them pay.
const double kGoldenChanceFree = 0.30;

/// Chance a freshly dealt card is a scatter (any reel).
const double kScatterChance = 0.0163;

/// Overall pay scale (tuned with the simulation in test/super_ace_engine_test.dart).
const double kPayScale = 0.553;

/// Pay per way for 3 / 4 / 5 reels, as a fraction of the total bet.
const List<List<double>> kPays = [
  [.020, .060, .160],
  [.025, .075, .200],
  [.030, .090, .240],
  [.040, .120, .320],
  [.070, .200, .500],
  [.100, .300, .800],
  [.160, .450, 1.200],
  [.250, .700, 2.000],
];

/// Multiplier for the 1st, 2nd, 3rd, 4th+ win of a cascade chain.
const List<int> kMainMultipliers = [1, 2, 3, 5];
const List<int> kFreeMultipliers = [2, 4, 6, 10];

const int kFreeSpinsAward = 10, kFreeSpinsRetrigger = 5, kFreeSpinsCap = 30;
const int kMaxWinMultiple = 5000;

/// Price of Buy Bonus (free games straight away), in multiples of the bet.
const int kBuyCostMultiple = 60;

class Cell {
  const Cell(this.id, this.sym, {this.golden = false});
  final int id;
  final int sym;
  final bool golden;

  Cell asWild() => Cell(id, kWild);
}

typedef Grid = List<List<Cell>>; // [col][row], row 0 = top

class WinLine {
  const WinLine({required this.sym, required this.reels, required this.ways, required this.amount});
  final int sym;
  final int reels;
  final int ways;

  /// Before the multiplier.
  final double amount;
}

class CascadeStep {
  const CascadeStep({required this.grid, this.lines = const [], this.winIds = const {}, this.wildIds = const {}, this.multiplier = 1, this.win = 0});

  /// The board at the start of this step.
  final Grid grid;
  final List<WinLine> lines;

  /// Cells that take part in a win; they vanish (except [wildIds]).
  final Set<int> winIds;

  /// Golden cards inside a win: they stay and turn wild.
  final Set<int> wildIds;
  final int multiplier;

  /// Coins won in this step, multiplier included.
  final int win;
}

class SpinOutcome {
  const SpinOutcome({required this.steps, required this.total, required this.scatters});
  final List<CascadeStep> steps;
  final int total;
  final int scatters;

  Grid get initial => steps.first.grid;
  Grid get last => steps.last.grid;
  bool get triggersFree => scatters >= 3;
}

class SuperAceEngine {
  SuperAceEngine(this.rng);
  final Random rng;
  int _nextId = 1;

  int _pickSymbol() {
    var r = rng.nextInt(kSymbolWeights.reduce((a, b) => a + b));
    for (var i = 0; i < kSymbolWeights.length; i++) {
      r -= kSymbolWeights[i];
      if (r < 0) return i;
    }
    return 0;
  }

  Cell _deal(int col, bool free) {
    if (rng.nextDouble() < kScatterChance) return Cell(_nextId++, kScatter);
    final s = _pickSymbol();
    final golden = col >= 1 && col <= 3 && rng.nextDouble() < (free ? kGoldenChanceFree : kGoldenChance);
    return Cell(_nextId++, s, golden: golden);
  }

  Grid freshGrid({bool free = false}) => List.generate(kCols, (c) => List.generate(kRows, (_) => _deal(c, free)));

  /// Ways to win for [sym]: reels counted from the left while the symbol (or a wild) shows up. Null when fewer than 3 reels.
  ({int reels, int ways, Set<int> ids})? _lineFor(Grid g, int sym) {
    var ways = 1, reels = 0;
    final ids = <int>{};
    for (var c = 0; c < kCols; c++) {
      var n = 0;
      for (final cell in g[c]) {
        if (cell.sym == sym || cell.sym == kWild) {
          n++;
          ids.add(cell.id);
        }
      }
      if (n == 0) break;
      ways *= n;
      reels++;
    }
    if (reels < 3) return null;
    // A line made only of wilds on reel 1 is impossible (wilds never sit on reel 1), but be safe:
    if (!g[0].any((c) => c.sym == sym)) return null;
    return (reels: reels, ways: ways, ids: ids);
  }

  /// [forceScatters] drops three scatters on random cells of the first board (used by Buy Bonus).
  SpinOutcome spin(int bet, {bool free = false, bool forceScatters = false}) {
    final mults = free ? kFreeMultipliers : kMainMultipliers;
    var grid = freshGrid(free: free);
    if (forceScatters) {
      final spots = <int>{};
      while (spots.length < 3) {
        spots.add(rng.nextInt(kCols * kRows));
      }
      grid = [
        for (var c = 0; c < kCols; c++) [for (var r = 0; r < kRows; r++) spots.contains(c * kRows + r) ? Cell(_nextId++, kScatter) : grid[c][r]],
      ];
    }
    final scatters = grid.expand((c) => c).where((c) => c.sym == kScatter).length;
    final steps = <CascadeStep>[];
    var total = 0;
    var chain = 0;
    while (true) {
      final lines = <WinLine>[];
      final winIds = <int>{};
      var raw = 0.0;
      for (var s = 0; s < kNormalSymbols; s++) {
        final l = _lineFor(grid, s);
        if (l == null) continue;
        final amount = bet * kPayScale * kPays[s][l.reels - 3] * l.ways;
        lines.add(WinLine(sym: s, reels: l.reels, ways: l.ways, amount: amount));
        winIds.addAll(l.ids);
        raw += amount;
      }
      if (lines.isEmpty) {
        steps.add(CascadeStep(grid: grid));
        break;
      }
      final mult = mults[min(chain, mults.length - 1)];
      final win = (raw * mult).round();
      final wild = <int>{
        for (final col in grid)
          for (final c in col)
            if (c.golden && winIds.contains(c.id)) c.id,
      };
      steps.add(CascadeStep(grid: grid, lines: lines, winIds: winIds, wildIds: wild, multiplier: mult, win: win));
      total += win;
      chain++;
      // cascade: winners go (golden ones stay as wilds), the rest fall, new cards drop in from the top
      final next = <List<Cell>>[];
      for (var c = 0; c < kCols; c++) {
        final keep = <Cell>[];
        for (final cell in grid[c]) {
          if (!winIds.contains(cell.id)) {
            keep.add(cell);
          } else if (wild.contains(cell.id)) {
            keep.add(cell.asWild());
          }
        }
        final fresh = List.generate(kRows - keep.length, (_) => _deal(c, free));
        next.add([...fresh, ...keep]);
      }
      grid = next;
      if (total >= bet * kMaxWinMultiple) {
        total = bet * kMaxWinMultiple;
        steps.add(CascadeStep(grid: grid));
        break;
      }
    }
    return SpinOutcome(steps: steps, total: total, scatters: scatters);
  }
}

/// A whole paid spin: the base game plus any free spins it triggers. [total] is everything won.
class SpinSession {
  const SpinSession({required this.main, required this.free});
  final SpinOutcome main;
  final List<SpinOutcome> free;
  int get total => main.total + free.fold(0, (a, o) => a + o.total);
}

SpinSession playSession(SuperAceEngine e, int bet, {bool buy = false}) {
  final main = e.spin(bet, forceScatters: buy);
  final free = <SpinOutcome>[];
  if (main.triggersFree) {
    var left = kFreeSpinsAward, played = 0;
    while (left > 0) {
      final o = e.spin(bet, free: true);
      free.add(o);
      left--;
      played++;
      if (o.triggersFree && played + left < kFreeSpinsCap) left += kFreeSpinsRetrigger;
    }
  }
  return SpinSession(main: main, free: free);
}
