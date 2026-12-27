// Loose balance targets, checked by brute force with the headless simulator.
// They are wide on purpose: they catch a change that breaks the difficulty
// curve, not one that nudges it. Tune with `dart run tools/sim.dart report`.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/core/sim.dart';

/// Share of whole runs won, and share of first duels won.
(double, double) rates(int difficulty, int player, {int n = 120}) {
  var runs = 0, first = 0;
  for (var g = 0; g < n; g++) {
    final won = playRun(difficulty, player, Random(g * 104729 + player));
    if (won == rivals.length) runs++;
    if (won >= 1) first++;
  }
  return (runs / n, first / n);
}

void main() {
  test('a careless player can win on Novice, and nearly always the first duel',
      () {
    final (run, first) = rates(0, 1);
    expect(run, inInclusiveRange(0.40, 0.85));
    expect(first, greaterThan(0.9));
  });

  test('a planner is challenged, not crushed, on Adept', () {
    final (run, first) = rates(2, 3);
    expect(run, inInclusiveRange(0.45, 0.9));
    expect(first, greaterThan(0.9));
  });

  test('Archmage is hard for a planner and beatable by a better one', () {
    final (planner, _) = rates(3, 3);
    final (wary, _) = rates(3, 4);
    expect(planner, inInclusiveRange(0.15, 0.6));
    expect(wary, greaterThan(planner + 0.15));
  });

  test('skill matters at every difficulty', () {
    for (var d = 0; d < difficulties.length; d++) {
      final (weak, _) = rates(d, 0, n: 80);
      final (strong, _) = rates(d, 4, n: 80);
      expect(strong, greaterThan(weak + 0.4), reason: difficulties[d].name);
    }
  });
}
