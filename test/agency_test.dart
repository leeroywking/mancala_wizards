// The rival's plan as the board shows it, and the test players who heed or
// ignore it.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/ai.dart';
import 'package:mancala_wizards/core/board.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/core/duel.dart';
import 'package:mancala_wizards/game/run_controller.dart';
import 'package:mancala_wizards/game/tutorial.dart';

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
  test('the rival\'s rings show an extra turn and a capture in waiting', () {
    // Rival pit 6 holds one stone beside their store; pit 5 holds one
    // stone beside an empty pit that faces four of ours.
    final d = DuelState(
        playerHp: 80,
        rival: const Rival('Test', '', 100, 1, 1, 0),
        familiars: const [],
        rng: Random(1),
        board: Board.fromCounts([4, 4, 4, 4, 4, 4], [4, 4, 4, 0, 1, 0]));
    final before = d.toJson().toString();
    final marks = rivalMarks(d);
    expect(marks[4], 2);
    expect(marks[3], 0, reason: 'an empty pit is set up for nothing');
    // Looking at the plan does not disturb the duel.
    expect(d.toJson().toString(), before);
    expect(d.current, 0);

    final e = DuelState(
        playerHp: 80,
        rival: const Rival('Test', '', 100, 1, 1, 0),
        familiars: const [],
        rng: Random(1),
        board: Board.fromCounts([4, 4, 4, 4, 4, 4], [4, 4, 4, 4, 4, 1]));
    expect(rivalMarks(e)[5], 1);
  });

  test('what the rings promise is what the rival can then do', () {
    for (var seed = 0; seed < 40; seed++) {
      final d = position(seed);
      final marks = rivalMarks(d);
      final c = d.copy()..current = 1;
      for (final m in c.legalMoves()) {
        final ev = c.copy().play(m);
        final got = ev.any((x) => x.type == EvType.capture)
            ? 2
            : ev.any((x) => x.type == EvType.extraTurn)
                ? 1
                : 0;
        expect(marks[m], got);
      }
    }
  });

  test('a big strike is a quarter of full health or more', () {
    final d = position(1);
    expect(bigStrike(d, 0), isFalse);
    expect(bigStrike(d, 19), isFalse);
    expect(bigStrike(d, 20), isTrue);
  });

  test('a player who heeds the rival\'s rings leaves fewer standing', () {
    var ignored = 0, heeded = 0;
    for (var seed = 0; seed < 300; seed++) {
      for (final (who, add) in [
        (personas[0], (int n) => ignored += n),
        (personas[1], (int n) => heeded += n)
      ]) {
        final d = position(seed);
        d.play(who.move(d, Random(seed)));
        if (d.winner == null) add(rivalMarks(d).fold(0, (a, b) => a + b));
      }
    }
    expect(heeded, lessThan(ignored));
  });

  test('the rival\'s rings are quick to work out', () {
    var worst = 0;
    for (var seed = 0; seed < 200; seed++) {
      final d = position(seed);
      final sw = Stopwatch()..start();
      rivalMarks(d);
      worst = max(worst, sw.elapsedMilliseconds);
    }
    expect(worst, lessThan(50));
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

  test('the tutorial teaches the rival rings with a move that clears one',
      () async {
    final c = RunController(rng: Random(1), speed: 0);
    c.startTutorial();
    expect(c.showsRivalRings, false);
    while (c.lesson! < ringsLesson) {
      c.nextLesson();
    }
    expect(c.showsRivalRings, true);
    expect(rivalMarks(c.duel!), [0, 0, 2, 0, 0, 0]);
    await c.tapPit(0, lessons[ringsLesson].taps.single);
    expect(c.lessonDone, true);
    expect(rivalMarks(c.duel!), [0, 0, 0, 0, 0, 0]);
    c.nextLesson();
    expect(c.showsRivalRings, true);
  });
}
