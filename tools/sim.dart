// Headless simulator: no art, no animation, just the rules, on every core.
//
//   dart run tools/sim.dart levels [games]    AI levels against each other
//   dart run tools/sim.dart report [runs]     whole runs per difficulty, with fun measures
//   dart run tools/sim.dart variants [runs]   rule variants side by side
//   dart run tools/sim.dart combos [games]    every familiar alone and in pairs
//   dart run tools/sim.dart builds [runs]     whole runs by starting familiar
//   dart run tools/sim.dart trace [player] [rival] [seed]   one duel, move by move
//
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:mancala_wizards/core/ai.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/core/duel.dart';
import 'package:mancala_wizards/core/sim.dart';

String pct(num v) => '${(100 * v).round()}%'.padLeft(4);

Future<void> levels(int games) async {
  print('Mirror duel, equal health, no familiars. Row = you (moving first), '
      'column = rival. Cell = your win rate over $games duels.\n');
  print('${''.padLeft(10)}'
      '${[for (final a in aiLevels) a.name.padLeft(9)].join()}');
  for (var p = 0; p < aiLevels.length; p++) {
    final cells = <String>[];
    for (var r = 0; r < aiLevels.length; r++) {
      final wins = await fanOut(games, (g) {
        final rng = Random(g * 7919 + p * 31 + r);
        return playDuel(
            DuelState(
                playerHp: playerMaxHp,
                rival: Rival('Mirror', '', playerMaxHp, 1, r, 0),
                familiars: const [],
                rng: rng),
            p,
            r,
            rng);
      });
      cells.add(pct(wins.where((w) => w).length / games).padLeft(9));
    }
    print('${aiLevels[p].name.padRight(10)}${cells.join()}');
  }
}

class RunStats {
  final per = List.generate(rivals.length, (_) => Tally());
  int runs = 0, cleared = 0;
}

Future<RunStats> runBatch(int difficulty, int player, int n,
    {Rules rules = const Rules(), FamiliarId? start}) async {
  final parts = await fanOut(n, (g) {
    final per = List.generate(rivals.length, (_) => Tally());
    final won = playRun(
        difficulty, player, Random(g * 104729 + player * 17 + difficulty),
        perDuel: per, rules: rules, start: start, measureChoices: true);
    return (won, per);
  });
  final out = RunStats();
  for (final (won, per) in parts) {
    out.runs++;
    if (won == rivals.length) out.cleared++;
    for (var i = 0; i < per.length; i++) {
      out.per[i].add(per[i]);
    }
  }
  return out;
}

String runLine(RunStats s) {
  final all = Tally();
  for (final t in s.per) {
    all.add(t);
  }
  final dmg = all.bySource.values.fold(0, (a, b) => a + b);
  return 'duels ${[for (final t in s.per) pct(t.winRate)].join(' ')}'
      '  run ${pct(s.cleared / s.runs)}'
      ' | ${all.avgMoves.round().toString().padLeft(2)} moves'
      '  forced ${pct(all.forced / max(1, all.turns))}'
      '  flat ${pct(all.flat / max(1, all.turns))}'
      '  sharp ${pct(all.sharp / max(1, all.turns))}'
      '  lead flips ${(all.leadChanges / max(1, all.games)).toStringAsFixed(1)}'
      '  hammered ${pct(all.hammered / max(1, all.games))}'
      ' | chain/capture/sweep ${[
    for (final k in ['chain', 'capture', 'sweep'])
      (100 * all.bySource[k]! / max(1, dmg)).round()
  ].join('/')}';
}

const legend = '''
duels = win rate in duel 1, 2, 3 (of those reached); run = whole runs won.
forced = turns with one legal move; flat = best move barely beats a typical
one; sharp = best move is 8+ damage better. lead flips = times per duel the
health lead changes hands. hammered = duels with a rival strike of half your
full health or more. Last column: share of all damage by cause.
''';

Future<void> report(int n) async {
  print(legend);
  for (var d = 0; d < difficulties.length; d++) {
    final diff = difficulties[d];
    print('${diff.name}: ${[
      for (var i = 0; i < rivals.length; i++)
        '${rivals[i].name} ${aiLevels[diff.levels[i]].name} '
            '${rivals[i].tuned(diff.levels[i], diff.hpScale).hp}hp'
    ].join(', ')}');
    for (var p = 0; p < aiLevels.length; p++) {
      print('  ${aiLevels[p].name.padRight(8)} '
          '${runLine(await runBatch(d, p, n))}');
    }
  }
}

Future<void> variants(int n) async {
  print(legend);
  const vs = <String, Rules>{
    'baseline': Rules(),
    'sweep half': Rules(sweepScale: 0.5),
    'no sweep strike': Rules(sweepScale: 0),
    '3 stones a pit': Rules(stonesPerPit: 3),
    '5 stones a pit': Rules(stonesPerPit: 5),
    'storm +2': Rules(stormStep: 2),
    'rival first': Rules(rivalFirst: true),
  };
  for (final v in vs.entries) {
    print(v.key);
    for (final p in [1, 3]) {
      print('  ${aiLevels[p].name.padRight(8)} '
          '${runLine(await runBatch(1, p, n, rules: v.value))}');
    }
  }
}

Future<void> combos(int games) async {
  // One duel against a rival that the bare player beats about a third of
  // the time, so there is room to see familiars help.
  var rival = rivals[1].tuned(1, 1);
  Future<double> rate(List<FamiliarId> fam, int player) async {
    final wins = await fanOut(games, (g) {
      final rng = Random(g * 7919 + player);
      return playDuel(
          DuelState(
              playerHp: playerMaxHp, rival: rival, familiars: fam, rng: rng),
          player,
          rival.level,
          rng);
    });
    return wins.where((w) => w).length / games;
  }

  for (final player in [1, 3]) {
    rival = player == 1 ? rivals[1].tuned(1, 1.3) : rivals[2].tuned(3, 1.3);
    print('\nAs ${aiLevels[player].name} against ${rival.name} '
        '(${aiLevels[rival.level].name}, ${rival.hp}hp), $games duels each');
    final none = await rate(const [], player);
    print('  no familiar ${pct(none)}');
    final single = <FamiliarId, double>{};
    for (final f in FamiliarId.values) {
      single[f] = await rate([f], player);
      print('  ${f.name.padRight(11)}${pct(single[f]!)}');
    }
    final pairs = <(String, double, double)>[];
    for (var a = 0; a < FamiliarId.values.length; a++) {
      for (var b = a + 1; b < FamiliarId.values.length; b++) {
        final fa = FamiliarId.values[a], fb = FamiliarId.values[b];
        final r = await rate([fa, fb], player);
        // Synergy: how far the pair beats what the two would add separately.
        final expect = none + (single[fa]! - none) + (single[fb]! - none);
        pairs.add(('${fa.name}+${fb.name}', r, r - expect));
      }
    }
    pairs.sort((x, y) => y.$3.compareTo(x.$3));
    print('  best synergies (win rate, gain over the two separately):');
    for (final p in pairs.take(8)) {
      print('    ${p.$1.padRight(20)}${pct(p.$2)}  ${p.$3 >= 0 ? '+' : ''}'
          '${(100 * p.$3).round()}');
    }
    print('  worst:');
    for (final p in pairs.reversed.take(3)) {
      print('    ${p.$1.padRight(20)}${pct(p.$2)}  ${(100 * p.$3).round()}');
    }
  }
}

/// Whole runs on Adept by starting familiar: the only place run-long
/// effects (Pack Rat's hoard, Coin Cat's gold) show up.
Future<void> builds(int n, [List<FamiliarId>? only]) async {
  for (final p in [1, 3]) {
    print('As ${aiLevels[p].name} on ${difficulties[2].name}, '
        '$n runs each: duel win rates, then whole runs won');
    for (final f in only ?? FamiliarId.values) {
      final s = await runBatch(2, p, n, start: f);
      print('  ${f.name.padRight(11)}'
          '${[for (final t in s.per) pct(t.winRate)].join(' ')}'
          '  run ${pct(s.cleared / s.runs)}');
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

Future<void> main(List<String> args) async {
  int arg(int i, int d) => args.length > i ? int.parse(args[i]) : d;
  final sw = Stopwatch()..start();
  switch (args.isEmpty ? 'report' : args[0]) {
    case 'levels':
      await levels(arg(1, 1000));
    case 'report':
      await report(arg(1, 1000));
    case 'variants':
      await variants(arg(1, 1000));
    case 'combos':
      await combos(arg(1, 1000));
    case 'builds':
      await builds(arg(1, 600),
          args.length > 2 ? [FamiliarId.values.byName(args[2])] : null);
    case 'trace':
      trace(arg(1, 1), arg(2, 2), arg(3, 1));
    default:
      print('usage: sim.dart levels|report|variants|combos|trace');
  }
  print('\n${sw.elapsed.inSeconds}s');
}
