// ignore_for_file: avoid_print
// Looks for a run worth filming: prints, seed by seed, the showiest player
// turns when a careful player (Wary) plays the journey.
//   flutter test tools/trailer/scout_test.dart
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/ai.dart';
import 'package:mancala_wizards/core/duel.dart';
import 'package:mancala_wizards/game/run_controller.dart';

import 'pilot.dart';

void main() {
  test('scout', () async {
    for (var seed = 0; seed < 300; seed++) {
      final c = RunController(rng: Random(seed), speed: 0);
      final brain = Random(seed);
      c.newRun();
      c.pickFamiliar(c.picks.first);
      final out = <String>[];
      var score = 0;
      while (c.phase != Phase.victory && c.phase != Phase.defeat) {
        if (c.phase == Phase.intro) {
          c.beginDuel();
          await pumpEventQueue();
        } else if (c.phase == Phase.duel) {
          if (!c.playerCanAct) {
            await pumpEventQueue();
            continue;
          }
          final d = c.duel!;
          final duelNo = c.run.rivalIndex;
          final marks = rivalMarks(d);
          final foe = d.hp[1];
          var taps = 0, caps = 0;
          final old = c.onEvent;
          c.onEvent = (e) {
            if (e.side == 0 && e.type == EvType.capture) caps++;
          };
          final turn = d.turnsDone[0];
          final moves = <int>[];
          while (c.phase == Phase.duel &&
              c.playerCanAct &&
              d.turnsDone[0] == turn &&
              d.winner == null) {
            final m = chooseMove(d, 4, brain);
            moves.add(m);
            taps++;
            await c.tapPit(0, m);
          }
          c.onEvent = old;
          final dmg = foe - d.hp[1];
          final kill = d.winner == 0;
          final ringy = marks.contains(1) && marks.contains(2);
          if (taps >= 4 && dmg >= 20) {
            out.add('d$duelNo t$turn taps$taps caps$caps dmg$dmg'
                '${kill ? ' KILL' : ''} $moves');
            score += taps + caps * 2 + (kill ? 4 : 0) + (duelNo == 0 ? 6 : 0);
          }
          if (ringy && duelNo < 3) out.add('d$duelNo t$turn rings $marks');
        } else if (c.phase == Phase.won) {
          c.afterWin();
        } else {
          pilotBetween(c);
        }
      }
      print('seed $seed ${c.phase.name} at ${c.run.rivalIndex} '
          'score $score\n  ${out.join('\n  ')}');
    }
  }, timeout: const Timeout(Duration(minutes: 20)));
}
