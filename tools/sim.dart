// Headless simulator: no art, no animation, just the rules.
//
//   dart run tools/sim.dart levels [games]   AI levels against each other
//   dart run tools/sim.dart runs [runs]      whole runs per difficulty
//   dart run tools/sim.dart trace [player] [rival] [seed]   one duel, move by move
//
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:mancala_wizards/core/ai.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/core/duel.dart';
import 'package:mancala_wizards/core/sim.dart';

String pct(double v) => '${(100 * v).round()}%'.padLeft(5);

void levels(int games) {
  print('Mirror duel, equal health, no familiars. Row = you (moving first), '
      'column = rival. Cell = your win rate over $games duels.\n');
  print('${''.padLeft(10)}${[
    for (final a in aiLevels) a.name.padLeft(9)
  ].join()}');
  final sw = Stopwatch()..start();
  for (var p = 0; p < aiLevels.length; p++) {
    final cells = <String>[];
    for (var r = 0; r < aiLevels.length; r++) {
      final t = Tally();
      for (var g = 0; g < games; g++) {
        final rng = Random(g * 7919 + p * 31 + r);
        final rival = Rival('Mirror', '', playerMaxHp, 1, r, 0);
        playDuel(
            DuelState(
                playerHp: playerMaxHp,
                rival: rival,
                familiars: const [],
                rng: rng),
            p,
            r,
            rng,
            tally: t);
      }
      cells.add(pct(t.winRate).padLeft(9));
    }
    print('${aiLevels[p].name.padRight(10)}${cells.join()}');
  }
  print('\n${sw.elapsed.inSeconds}s');
}

void runs(int n) {
  print('Whole runs ($n each). Player = a simulated player at that skill, '
      'shopping sensibly, using only Mend.\n');
  for (var d = 0; d < difficulties.length; d++) {
    final diff = difficulties[d];
    print('${diff.name}: rivals ${[
      for (var i = 0; i < rivals.length; i++)
        '${rivals[i].name} ${aiLevels[diff.levels[i]].name} '
            '${rivals[i].tuned(diff.levels[i], diff.hpScale).hp}hp'
    ].join(', ')}');
    for (var p = 0; p < aiLevels.length; p++) {
      final reached = List.filled(rivals.length + 1, 0);
      final per = List.generate(rivals.length, (_) => Tally());
      for (var g = 0; g < n; g++) {
        final r = playRun(d, p, Random(g * 104729 + p * 17 + d), perDuel: per);
        reached[r.duelsWon]++;
      }
      print('  as ${aiLevels[p].name.padRight(8)}'
          ' beat duel 1 ${pct(per[0].winRate)}'
          '  duel 2 ${pct(per[1].winRate)}'
          '  duel 3 ${pct(per[2].winRate)}'
          '  | whole run ${pct(reached[rivals.length] / n)}'
          '  | duel 1 avg ${(per[0].moves / max(1, per[0].games)).round()} moves,'
          ' rival max strike ${per[0].foeBiggest}/${per[1].foeBiggest}/${per[2].foeBiggest}');
    }
  }
}

void trace(int player, int rival, int seed) {
  final rng = Random(seed);
  final r = rivals[1].tuned(rival, 1);
  final d =
      DuelState(playerHp: playerMaxHp, rival: r, familiars: const [], rng: rng);
  print('You: ${aiLevels[player].name}   Rival: ${r.name} '
      '(${aiLevels[rival].name})\n${boardText(d)}\n');
  final won = playDuel(d, player, rival, rng, trace: (s) => print('$s\n'));
  print(won ? 'You win.' : 'Rival wins.');
}

void main(List<String> args) {
  int arg(int i, int d) => args.length > i ? int.parse(args[i]) : d;
  switch (args.isEmpty ? 'levels' : args[0]) {
    case 'levels':
      levels(arg(1, 200));
    case 'runs':
      runs(arg(1, 300));
    case 'trace':
      trace(arg(1, 1), arg(2, 2), arg(3, 1));
    default:
      print('usage: sim.dart levels|runs|trace');
  }
}
