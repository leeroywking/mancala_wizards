// ignore_for_file: avoid_print
// Looks for a moment where the rival's rings are up and one move clears them.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/ai.dart';
import 'package:mancala_wizards/core/duel.dart';
import 'package:mancala_wizards/game/run_controller.dart';

void main() {
  test('rings', () async {
    for (var seed = 0; seed < 300; seed++) {
      final c = RunController(rng: Random(seed), speed: 0);
      final brain = Random(seed);
      c.newRun();
      c.pickFamiliar(c.picks.first);
      c.beginDuel();
      await pumpEventQueue();
      var taps = 0;
      while (c.phase == Phase.duel) {
        if (!c.playerCanAct) {
          await pumpEventQueue();
          continue;
        }
        final d = c.duel!;
        final marks = rivalMarks(d);
        final w = marks.fold(0, (a, b) => a + b);
        if (w >= 3 && marks.contains(2) && d.chain == 0) {
          for (final m in d.legalMoves()) {
            final k = d.copy();
            final ev = k.play(m);
            final after = rivalMarks(k).fold(0, (a, b) => a + b);
            final cap = ev.any((e) => e.type == EvType.capture);
            final extra = ev.any((e) => e.type == EvType.extraTurn);
            if (after == 0 && k.winner == null && (cap || extra)) {
              print('seed $seed taps $taps turn ${d.turnsDone} marks $marks '
                  'move $m cap $cap extra $extra hp ${d.hp}');
            }
          }
        }
        taps++;
        await c.tapPit(0, chooseMove(d, 4, brain));
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));
}
