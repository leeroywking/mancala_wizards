// Loose balance targets, checked by brute force with the headless simulator.
// They are wide on purpose: they catch a change that breaks the difficulty
// curve, not one that nudges it. Tune with `dart run tools/sim.dart report`.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/core/sim.dart';

/// Share of whole runs won, and share that got past the first act.
(double, double) rates(int difficulty, int player, {int n = 100}) {
  var runs = 0, first = 0;
  for (var g = 0; g < n; g++) {
    final won = playRun(difficulty, player, Random(g * 104729 + player)).won;
    if (won == runLength) runs++;
    if (won >= duelsPerAct) first++;
  }
  return (runs / n, first / n);
}

void main() {
  test('a careless player can win on Novice, and usually clears act one', () {
    final (run, first) = rates(0, 1);
    expect(run, inInclusiveRange(0.6, 0.97));
    expect(first, greaterThan(0.85));
  });

  test('a planner is challenged, not crushed, on Adept', () {
    final (run, first) = rates(2, 3);
    expect(run, inInclusiveRange(0.4, 0.9));
    expect(first, greaterThan(0.8));
  });

  test('luck leaves room for upsets on Adept', () {
    final (casual, _) = rates(2, 1);
    expect(casual, inInclusiveRange(0.12, 0.55));
  });

  test('skill still matters at every difficulty', () {
    // Legend is left out: a Planner barely scratches it.
    for (var d = 0; d < 4; d++) {
      final (weak, _) = rates(d, 0, n: 60);
      final (strong, _) = rates(d, 3, n: 60);
      expect(strong, greaterThan(weak + 0.2), reason: difficulties[d].name);
    }
  });
}
