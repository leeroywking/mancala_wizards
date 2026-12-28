// The warnings the board shows, and the test players who heed or ignore
// them.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/ai.dart';
import 'package:mancala_wizards/core/board.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/core/duel.dart';
import 'package:mancala_wizards/game/run_controller.dart';

/// A mid-duel position against a rival who hits hard, past the first round.
DuelState position(int seed) {
  final rng = Random(seed);
  final d = DuelState(
      playerHp: 80,
      rival: const Rival('Test', 'the Brute', 200, 4, 3, 0),
      familiars: const [],
      rules: standardRules,
      rng: rng)
    ..current = 0
    ..turnsDone[0] = 1
    ..turnsDone[1] = 1;
  return d;
}

void main() {
  test('a warning is the most the rival can really take next turn', () {
    for (var seed = 0; seed < 30; seed++) {
      final d = position(seed);
      final w = warnings(d);
      for (final m in d.legalMoves()) {
        final c = d.copy()..play(m);
        if (c.current == 0) continue;
        // Whatever a strong rival actually does, it takes no more.
        final hp = c.hp[0];
        final rng = Random(seed);
        while (c.winner == null && c.current == 1 && c.storm == d.storm) {
          c.play(chooseMove(c, 5, rng));
        }
        expect(hp - c.hp[0], lessThanOrEqualTo(w[m]));
      }
    }
  });

  test('empty pits and finished duels carry no warning', () {
    final d = DuelState(
        playerHp: 80,
        rival: const Rival('Test', '', 100, 1, 1, 0),
        familiars: const [],
        rng: Random(1),
        board: Board.fromCounts([0, 4, 4, 4, 4, 4], [4, 4, 4, 4, 4, 4]));
    expect(warnings(d)[0], 0);
    d.current = 1;
    expect(warnings(d), everyElement(0));
  });

  test('a small reply is not worth a warning, a quarter of health is', () {
    final d = position(1);
    expect(warned(d, 0), isFalse);
    expect(warned(d, 19), isFalse);
    expect(warned(d, 20), isTrue);
  });

  test('a reply that would end the duel is always warned', () {
    final d = position(1)..hp[0] = 12;
    expect(warned(d, 11), isFalse);
    expect(warned(d, 12), isTrue);
    expect(knocksOut(d, 12), isTrue);
    expect(knocksOut(d, 11), isFalse);
  });

  test('a move that runs a row dry warns of the sweep it invites', () {
    // The old sweep position: sowing the last stone hands the rival 24.
    final d = DuelState(
        playerHp: 80,
        rival: const Rival('Test', '', 100, 1, 1, 0),
        familiars: const [],
        rng: Random(1),
        board: Board.fromCounts([0, 0, 0, 0, 0, 1], [4, 4, 4, 4, 4, 4]))
      ..turnsDone[0] = 1
      ..turnsDone[1] = 1;
    expect(warnings(d)[5], 24);
    final hp = d.hp[0];
    d.play(5);
    expect(hp - d.hp[0], 24);
  });

  test('the warnings are quick enough to work out between frames', () {
    var worst = 0;
    for (var seed = 0; seed < 200; seed++) {
      final d = position(seed);
      final sw = Stopwatch()..start();
      warnings(d);
      worst = max(worst, sw.elapsedMilliseconds);
    }
    // ignore: avoid_print
    print('slowest warnings: $worst ms');
    expect(worst, lessThan(200));
  });

  test('a player who heeds the warnings leaves the rival less', () {
    var ignored = 0, heeded = 0;
    for (var seed = 0; seed < 300; seed++) {
      final d = position(seed);
      final w = warnings(d);
      ignored += w[personas[0].move(d, Random(seed))];
      heeded += w[personas[1].move(d, Random(seed))];
    }
    expect(heeded, lessThan(ignored * 0.8));
  });

  test('a safe player moves smaller piles than a bold one', () {
    var safe = 0, bold = 0;
    for (var seed = 0; seed < 300; seed++) {
      final d = position(seed);
      safe += d.board.count(0, personas[2].move(d, Random(seed)));
      bold += d.board.count(0, personas[4].move(d, Random(seed)));
    }
    expect(safe, lessThan(bold));
  });

  test('every test player always makes a legal move', () {
    for (final who in personas) {
      for (var seed = 0; seed < 100; seed++) {
        final d = position(seed);
        expect(d.legalMoves(), contains(who.move(d, Random(seed))));
      }
    }
  });

  test('a big rival strike is told as what caused it', () async {
    final c = RunController(rng: Random(4), speed: 0, rules: const Rules());
    c.newRun();
    c.pickFamiliar(c.picks.first);
    // A rival who never slips, set up for an extra turn into a capture.
    final r = c.run.ladder[0];
    c.run.ladder[0] = Rival(r.name, r.title, 500, 4, 5, r.hue);
    c.beginDuel();
    final d = c.duel!
      ..board = Board.fromCounts([4, 4, 4, 4, 4, 4], [4, 4, 4, 1, 1, 1])
      ..current = 0
      ..turnsDone[0] = 1
      ..turnsDone[1] = 1;
    final banners = <String>[];
    c.addListener(() => banners.add(c.banner));
    await c.tapPit(0, 1);
    expect(d.hp[0], lessThan(80 - 19));
    final seen = banners.toSet();
    expect(
        seen.any((b) =>
            b.startsWith('${r.name} strikes for') &&
            b.contains('extra turn') &&
            b.contains('a capture of')),
        isTrue,
        reason: '$seen');
  });
}
