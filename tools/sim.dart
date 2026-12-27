// Headless simulator: no art, no animation, just the rules, on every core.
//
//   dart run tools/sim.dart levels [games]    AI levels against each other
//   dart run tools/sim.dart report [runs]     whole runs per difficulty, with fun measures
//   dart run tools/sim.dart variants [runs]   rule variants side by side
//   dart run tools/sim.dart combos [games]    every familiar alone and in pairs
//   dart run tools/sim.dart builds [runs]     whole runs by starting familiar
//   dart run tools/sim.dart bosses [games]    each boss against each familiar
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
  print('Mirror duel, equal health, no familiars, standard rules. Row = you, '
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
                rules: standardRules,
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
  final per = List.generate(runLength, (_) => Tally());
  int runs = 0, cleared = 0, feathers = 0, goldLeft = 0, reached = 0;
}

Future<RunStats> runBatch(int difficulty, int player, int n,
    {Rules rules = standardRules, FamiliarId? start}) async {
  final parts = await fanOut(n, (g) {
    final per = List.generate(runLength, (_) => Tally());
    final log = playRun(
        difficulty, player, Random(g * 104729 + player * 17 + difficulty),
        perDuel: per, rules: rules, start: start, measureChoices: true);
    return (log.won, log.feathersUsed, log.goldLeft, per);
  });
  final out = RunStats();
  for (final (won, feathers, gold, per) in parts) {
    out.runs++;
    out.reached += won;
    out.feathers += feathers;
    out.goldLeft += gold;
    if (won == runLength) out.cleared++;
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
  String seat(int i) => s.per[i].games == 0
      ? '  -'
      : '${(100 * s.per[i].winRate).round()}'.padLeft(3);
  return 'run ${pct(s.cleared / s.runs)}'
      '  duels won ${(s.reached / s.runs).toStringAsFixed(1)}'
      ' | ${[
    for (var a = 0; a < acts; a++)
      [for (var k = 0; k < duelsPerAct; k++) seat(a * duelsPerAct + k)].join()
  ].join(' /')}'
      ' | ${all.avgMoves.round().toString().padLeft(2)} moves'
      '  forced ${pct(all.forced / max(1, all.turns))}'
      '  flat ${pct(all.flat / max(1, all.turns))}'
      '  flips ${(all.leadChanges / max(1, all.games)).toStringAsFixed(1)}'
      '  hammered ${pct(all.hammered / max(1, all.games))}'
      ' | gold left ${(s.goldLeft / s.runs).round()}'
      ' | ${[
    for (final k in ['chain', 'capture', 'sweep'])
      (100 * all.bySource[k]! / max(1, dmg)).round()
  ].join('/')}';
}

const legend = '''
run = whole runs won; duels won = average out of $runLength.
Then the win rate of each duel attempt, act by act (the third is the boss).
forced = turns with one legal move; flat = best move barely beats a typical
one. flips = times per duel the health lead changes hands. hammered = duels
with a rival strike of half your full health or more. gold left = unspent at
the end. Last: share of all damage from chains/captures/sweeps.
''';

Future<void> report(int n, List<int> players) async {
  print(legend);
  for (var d = 0; d < difficulties.length; d++) {
    final diff = difficulties[d];
    print('${diff.name}: levels ${diff.levels.join(' ')}, '
        'health x${diff.hpScale}, ${diff.feathers} feather(s)');
    for (final p in players) {
      print('  ${aiLevels[p].name.padRight(8)} '
          '${runLine(await runBatch(d, p, n))}');
    }
  }
}

const variantList = <String, Rules>{
  'plain': Rules(),
  'luck hp 1.0': Rules(coinFlip: true, scatter: 10, wild: 2),
  'luck hp 0.85': Rules(coinFlip: true, scatter: 10, wild: 2, rivalHp: 0.85),
  'luck hp 0.7': Rules(coinFlip: true, scatter: 10, wild: 2, rivalHp: 0.7),
  'luck hp 0.6': Rules(coinFlip: true, scatter: 10, wild: 2, rivalHp: 0.6),
};

/// Each variant at one difficulty, for a weak, a middling and a strong
/// player. A flatter spread means luck is hiding more of the skill gap.
Future<void> variants(int n, int difficulty) async {
  print(legend);
  print('On ${difficulties[difficulty].name}.');
  for (final v in variantList.entries) {
    print(v.key);
    for (final p in [0, 1, 2, 3]) {
      print('  ${aiLevels[p].name.padRight(8)} '
          '${runLine(await runBatch(difficulty, p, n, rules: v.value))}');
    }
  }
}

Future<double> duelRate(
    Rival rival, List<FamiliarId> fam, int player, int games) async {
  final wins = await fanOut(games, (g) {
    final rng = Random(g * 7919 + player);
    return playDuel(
        DuelState(
            playerHp: playerMaxHp,
            rival: rival,
            familiars: fam,
            rules: standardRules,
            rng: rng),
        player,
        rival.level,
        rng);
  });
  return wins.where((w) => w).length / games;
}

Future<void> combos(int games) async {
  for (final player in [1, 3]) {
    // A rival the bare player beats about a third of the time.
    final rival = player == 1
        ? const Rival('Dummy', '', 110, 1, 1, 0)
        : const Rival('Dummy', '', 170, 1, 3, 0);
    print('\nAs ${aiLevels[player].name} against a '
        '${aiLevels[rival.level].name} with ${rival.hp}hp, $games duels each');
    final none = await duelRate(rival, const [], player, games);
    print('  no familiar ${pct(none)}');
    final single = <FamiliarId, double>{};
    for (final f in FamiliarId.values) {
      single[f] = await duelRate(rival, [f], player, games);
      print('  ${f.name.padRight(11)}${pct(single[f]!)}');
    }
    final pairs = <(String, double, double)>[];
    for (var a = 0; a < FamiliarId.values.length; a++) {
      for (var b = a + 1; b < FamiliarId.values.length; b++) {
        final fa = FamiliarId.values[a], fb = FamiliarId.values[b];
        final r = await duelRate(rival, [fa, fb], player, games);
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
  }
}

/// Whole runs by starting familiar: the only place run-long effects
/// (Pack Rat's hoard, Coin Cat's gold) show up.
Future<void> builds(int n, [List<FamiliarId>? only]) async {
  for (final p in [1, 3]) {
    print('As ${aiLevels[p].name} on ${difficulties[2].name}, '
        '$n runs each: whole runs won, average duels won');
    for (final f in only ?? FamiliarId.values) {
      final s = await runBatch(2, p, n, start: f);
      print('  ${f.name.padRight(11)}${pct(s.cleared / s.runs)}'
          '  ${(s.reached / s.runs).toStringAsFixed(1)}');
    }
  }
}

/// Does each boss change which familiars are best? One duel as a Planner
/// with a single familiar against each boss twist at equal health.
Future<void> bossTable(int games) async {
  final cols = <String, List<Twist>>{
    'none': const [],
    for (final b in [...bosses, finalBoss]) b.name: b.twists,
  };
  print('Planner with one familiar against a Planner boss with 150hp. '
      'Win rate over $games duels.\n');
  print(
      '${''.padRight(11)}${[for (final c in cols.keys) c.padLeft(9)].join()}');
  for (final f in <FamiliarId?>[null, ...FamiliarId.values]) {
    final cells = <String>[];
    for (final t in cols.values) {
      final r = await duelRate(Rival('Boss', '', 150, 1, 3, 0, twists: t),
          [if (f != null) f], 3, games);
      cells.add(pct(r).padLeft(9));
    }
    print('${(f?.name ?? '(none)').padRight(11)}${cells.join()}');
  }
}

void trace(int player, int rival, int seed) {
  final rng = Random(seed);
  final r = Rival('Rival', '', 100, 1, rival, 0);
  final d = DuelState(
      playerHp: playerMaxHp,
      rival: r,
      familiars: const [],
      rules: standardRules,
      rng: rng);
  print('You: ${aiLevels[player].name}   Rival: ${aiLevels[rival].name}\n'
      '${boardText(d)}\n');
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
      await report(
          arg(1, 600),
          args.length > 2
              ? [for (final a in args.skip(2)) int.parse(a)]
              : [0, 1, 2, 3, 4]);
    case 'variants':
      await variants(arg(1, 400), arg(2, 2));
    case 'combos':
      await combos(arg(1, 800));
    case 'builds':
      await builds(arg(1, 400),
          args.length > 2 ? [FamiliarId.values.byName(args[2])] : null);
    case 'bosses':
      await bossTable(arg(1, 600));
    case 'trace':
      trace(arg(1, 1), arg(2, 2), arg(3, 1));
    default:
      print(
          'usage: sim.dart levels|report|variants|combos|builds|bosses|trace');
  }
  print('\n${sw.elapsed.inSeconds}s');
}
