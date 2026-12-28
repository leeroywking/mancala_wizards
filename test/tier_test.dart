// Rival tiers: no picker for a new player, a win unlocks the next tier,
// and two losses in a row offer a gentler one.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/ai.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/game/run_controller.dart';

/// Plays the current duel to its end with one side's health set to 1.
Future<void> finish(RunController c, {required bool win}) async {
  c.beginDuel();
  c.duel!.hp[win ? 1 : 0] = 1;
  c.duel!.hp[win ? 0 : 1] = 9999;
  var guard = 0;
  while (c.phase == Phase.duel && guard++ < 500) {
    final legal = [
      for (var i = 0; i < 6; i++)
        if (c.duel!.board.count(0, i) > 0) i
    ];
    // To lose, play badly; to win, play well.
    await c.tapPit(
        0, win ? chooseMove(c.duel!, 3, Random(guard)) : legal.first);
  }
}

void main() {
  test('a win at the top tier unlocks the next, and it is remembered',
      () async {
    final store = MemoryStore();
    final c = RunController(rng: Random(5), speed: 0, store: store);
    expect(c.difficulty, firstTier);
    expect(c.canChooseTier, isFalse);

    c.newRun();
    c.pickFamiliar(c.picks.first);
    c.run.rivalIndex = runLength - 1;
    await finish(c, win: true);
    expect(c.phase, Phase.victory);
    expect(c.unlocked, firstTier + 1);
    expect(c.newlyUnlocked, firstTier + 1);
    expect(c.difficulty, firstTier + 1);
    expect(c.canChooseTier, isTrue);

    // A new session reads the same tiers back; the choice cycles within them.
    final again = RunController(rng: Random(6), speed: 0, store: store);
    expect(again.unlocked, firstTier + 1);
    expect(again.difficulty, firstTier + 1);
    again.cycleTier();
    expect(again.difficulty, firstTier);
    again.cycleTier();
    expect(again.difficulty, firstTier + 1);

    // Winning below the top tier unlocks nothing new.
    again.newRun(firstTier);
    again.pickFamiliar(again.picks.first);
    again.run.rivalIndex = runLength - 1;
    await finish(again, win: true);
    expect(again.phase, Phase.victory);
    expect(again.unlocked, firstTier + 1);
    expect(again.newlyUnlocked, isNull);
  });

  test('two lost runs in a row offer the gentlest tier', () async {
    final c = RunController(rng: Random(7), speed: 0);
    for (var n = 0; n < 2; n++) {
      expect(c.canChooseTier, isFalse);
      c.newRun();
      c.pickFamiliar(c.picks.first);
      await finish(c, win: false);
      c.retryDuel();
      await finish(c, win: false);
      expect(c.phase, Phase.defeat);
    }
    expect(c.lossStreak, 2);
    expect(c.canChooseTier, isTrue);
    c.cycleTier();
    expect(c.difficulty, 0);
  });

  test('a duel lost and retried with a feather is not a lost run', () async {
    final c = RunController(rng: Random(8), speed: 0);
    c.newRun();
    c.pickFamiliar(c.picks.first);
    await finish(c, win: false);
    expect(c.phase, Phase.defeat);
    expect(c.run.feathers, 1);
    expect(c.lossStreak, 0);
    c.retryDuel();
    await finish(c, win: false);
    expect(c.phase, Phase.defeat);
    // Only now, with no feather left, is the run over: one loss, not two.
    expect(c.lossStreak, 1);
    expect(c.canChooseTier, isFalse);

    // Walking away from a feather counts the run as lost, once.
    c.newRun();
    c.pickFamiliar(c.picks.first);
    await finish(c, win: false);
    expect(c.lossStreak, 1);
    c.newRun();
    expect(c.lossStreak, 2);
    // Giving up mid-run is a loss too; leaving after a win is not.
    c.pickFamiliar(c.picks.first);
    c.abandon();
    expect(c.lossStreak, 3);
    c.abandon();
    expect(c.lossStreak, 3);
  });

  test('garbled saved tiers fall back to the first journey', () {
    final c = RunController(store: MemoryStore()..meta = '{"unlocked": 99}');
    expect(c.unlocked, difficulties.length - 1);
    final d = RunController(store: MemoryStore()..meta = 'nonsense');
    expect(d.unlocked, firstTier);
    expect(d.difficulty, firstTier);
  });

  test('a duel left half way is picked up where it was', () async {
    final store = MemoryStore();
    final c = RunController(rng: Random(8), speed: 0, store: store);
    c.newRun();
    c.pickFamiliar(c.picks.first);
    c.beginDuel();
    await Future<void>.delayed(Duration.zero); // a rival who moves first
    // Play two of our own moves, then note how things stand.
    for (var n = 0; n < 2 && c.phase == Phase.duel; n++) {
      final legal = [
        for (var i = 0; i < 6; i++)
          if (c.duel!.board.count(0, i) > 0) i
      ];
      await c.tapPit(0, legal.first);
    }
    await Future<void>.delayed(Duration.zero);
    expect(c.phase, Phase.duel);
    expect(c.playerCanAct, isTrue);
    final before = c.duel!.toJson().toString();
    final hp = List.of(c.duel!.hp);

    final back = RunController(rng: Random(1), speed: 0, store: store);
    back.continueRun();
    expect(back.phase, Phase.duel);
    expect(back.duel!.toJson().toString(), before);
    expect(back.duel!.hp, hp);
    expect(back.playerCanAct, isTrue);

    // A beaten player with a feather cannot dodge the loss by leaving.
    c.duel!.hp[0] = 1;
    c.duel!.hp[1] = 9999;
    var guard = 0;
    while (c.phase == Phase.duel && guard++ < 300) {
      final legal = [
        for (var i = 0; i < 6; i++)
          if (c.duel!.board.count(0, i) > 0) i
      ];
      await c.tapPit(0, legal.first);
    }
    expect(c.phase, Phase.defeat);
    expect(c.run.feathers, greaterThan(0));
    final again = RunController(rng: Random(2), speed: 0, store: store);
    again.continueRun();
    expect(again.phase, Phase.defeat);

    // A save that does not fit starts the duel afresh instead of failing.
    store.write(
        store.read()!.replaceFirst('"board":{', '"board":{"x":1,"pits":3,'));
    final odd = RunController(rng: Random(2), speed: 0, store: store);
    odd.continueRun();
    expect(odd.phase, anyOf(Phase.intro, Phase.defeat, Phase.duel));
  });
}
