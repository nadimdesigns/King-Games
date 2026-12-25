import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:schoolzee_flutter/bw/play/super_ace_engine.dart';

void main() {
  test('simulation: what a bought bonus is worth', () {
    final e = SuperAceEngine(Random(77));
    const bet = 100, n = 20000;
    var back = 0;
    for (var i = 0; i < n; i++) {
      back += playSession(e, bet, buy: true).total;
    }
    final avg = back / n / bet;
    // ignore: avoid_print
    print('BUY avg ${avg.toStringAsFixed(1)}x bet  ->  RTP at cost ${kBuyCostMultiple}x = ${(avg / kBuyCostMultiple * 100).toStringAsFixed(1)}%');
    expect(avg / kBuyCostMultiple, inInclusiveRange(.9, 1.02));
  });

  test('simulation: RTP, hit rate and free spin frequency', () {
    final e = SuperAceEngine(Random(2024));
    const bet = 100, n = 120000;
    var staked = 0, back = 0, hits = 0, frees = 0, big = 0;
    for (var i = 0; i < n; i++) {
      staked += bet;
      final s = playSession(e, bet);
      back += s.total;
      if (s.total > 0) hits++;
      if (s.main.triggersFree) frees++;
      if (s.total >= bet * 20) big++;
    }
    // ignore: avoid_print
    print('RTP ${(back / staked * 100).toStringAsFixed(1)}%  hit ${(hits / n * 100).toStringAsFixed(1)}%  free 1/${(n / frees).round()}  20x+ 1/${(n / big).round()}');
    expect(back / staked, inInclusiveRange(.9, 1.0));
    expect(hits / n, inInclusiveRange(.25, .65));
  });

  test('boards are always 5x4 with unique ids, golden only on reels 2-4, wilds never on reel 1 or 5', () {
    final e = SuperAceEngine(Random(5));
    for (var i = 0; i < 3000; i++) {
      final o = e.spin(100, free: i.isOdd);
      expect(o.steps.last.lines, isEmpty);
      for (final st in o.steps) {
        expect(st.grid.length, kCols);
        final ids = <int>{};
        for (var c = 0; c < kCols; c++) {
          expect(st.grid[c].length, kRows);
          for (final cell in st.grid[c]) {
            expect(ids.add(cell.id), isTrue);
            if (cell.golden) expect(c >= 1 && c <= 3, isTrue);
            if (cell.sym == kWild) expect(c >= 1 && c <= 3, isTrue);
          }
        }
      }
      expect(o.total, o.steps.fold<int>(0, (a, s) => a + s.win).clamp(0, 100 * kMaxWinMultiple));
    }
  });

  test('cascades keep survivors, turn golden winners wild and grow the multiplier', () {
    final e = SuperAceEngine(Random(11));
    var sawWild = false, sawChain = false;
    for (var i = 0; i < 4000 && !(sawWild && sawChain); i++) {
      final o = e.spin(100);
      for (var k = 0; k + 1 < o.steps.length; k++) {
        final st = o.steps[k], next = o.steps[k + 1].grid;
        final nextIds = {for (final c in next) for (final cell in c) cell.id: cell};
        for (final col in st.grid) {
          for (final cell in col) {
            final stays = !st.winIds.contains(cell.id) || st.wildIds.contains(cell.id);
            expect(nextIds.containsKey(cell.id), stays);
            if (st.wildIds.contains(cell.id)) {
              expect(nextIds[cell.id]!.sym, kWild);
              sawWild = true;
            }
          }
        }
        expect(st.multiplier, kMainMultipliers[k.clamp(0, kMainMultipliers.length - 1)]);
        if (k >= 1) sawChain = true;
      }
    }
    expect(sawWild, isTrue);
    expect(sawChain, isTrue);
  });

  test('free spins use the bigger multipliers and three scatters trigger them', () {
    final e = SuperAceEngine(Random(3));
    SpinSession? withFree;
    for (var i = 0; i < 20000 && withFree == null; i++) {
      final s = playSession(e, 100);
      if (s.main.triggersFree) withFree = s;
    }
    expect(withFree, isNotNull);
    expect(withFree!.free.length, greaterThanOrEqualTo(kFreeSpinsAward));
    for (final o in withFree.free) {
      for (final st in o.steps.where((s) => s.lines.isNotEmpty)) {
        expect(kFreeMultipliers, contains(st.multiplier));
      }
    }
    expect(withFree.total, withFree.main.total + withFree.free.fold(0, (a, o) => a + o.total));
  });
}
