// Headless simulator: no art, no animation, just the rules, on every core.
//
//   dart run tools/sim.dart levels [games]    AI levels against each other
//   dart run tools/sim.dart report [runs]     whole runs per difficulty, with fun measures
//   dart run tools/sim.dart variants [runs]   rule variants side by side
//   dart run tools/sim.dart combos [games]    every familiar alone and in pairs
//   dart run tools/sim.dart builds [runs]     whole runs by starting familiar
//   dart run tools/sim.dart bosses [games]    each boss against each familiar
//   dart run tools/sim.dart verify [--update]   the release gate: 10,000 runs + 10,000 fuzzed runs
//   dart run tools/sim.dart early [runs]      how early rivals win
//   dart run tools/sim.dart trace [player] [rival] [seed]   one duel, move by move
//
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';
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
    {Rules rules = standardRules,
    FamiliarId? start,
    Persona? persona,
    bool choices = true}) async {
  final parts = await fanOut(n, (g) {
    final per = List.generate(runLength, (_) => Tally());
    final log = playRun(
        difficulty, player, Random(g * 104729 + player * 17 + difficulty),
        perDuel: per,
        rules: rules,
        start: start,
        persona: persona,
        measureChoices: choices);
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
        ? const Rival('Dummy', '', 80, 1, 1, 0)
        : const Rival('Dummy', '', 115, 1, 3, 0);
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

/// How early rivals win: by turns the player had begun, per difficulty.
Future<void> early(int n) async {
  for (var d = 0; d < difficulties.length; d++) {
    for (final p in [0, 1, 3]) {
      final s = await runBatch(d, p, n);
      final all = Tally();
      for (final t in s.per) {
        all.add(t);
      }
      final losses = all.games - all.wins;
      print(
          '${difficulties[d].name.padRight(10)} ${aiLevels[p].name.padRight(8)}'
          ' duels ${all.games} lost $losses  by turns begun 0/1/2/3+ '
          '${all.koByTurn.join('/')}  most lost before 2nd turn '
          '${all.openingMax}  first-duel losses '
          '${s.per[0].games - s.per[0].wins}/${s.per[0].games}');
    }
  }
}

const baselinePath = 'tools/verify/baseline.json';
const verifyPlayers = [0, 1, 2, 3];
const verifyRuns = 500;
const fuzzRuns = 10000;

/// Casual people of each instinct, ignoring and heeding the warnings, on
/// the three difficulties a casual player meets.
const personaTiers = [0, 1, 2];
const personaRuns = 250;

/// The release gate. Plays 10,000 whole runs with fixed seeds (every
/// difficulty against four kinds of player), 4,500 runs by casual people
/// of different instincts who heed or ignore the board's warnings, and
/// 10,000 fuzzed runs that check the rules after every action. Seeds are fixed, so the same code
/// always gives the same numbers: any difference from the committed
/// baseline is a real change in how the game plays. Fails on a broken rule,
/// a first-round knockout, a balance target missed, or an unexplained
/// drift. After an intended gameplay change, rerun with --update and commit
/// the new baseline.
Future<bool> verify(bool update) async {
  final problems = <String>[];
  final cells = <String, Map<String, num>>{};
  final rate = <String, double>{};
  var runs = 0, duels = 0, ko = 0, saves = 0;
  // Rival wins by turns the player had begun. Counted from the moves
  // played, not from the ward's own bookkeeping.
  final early = [0, 0, 0, 0];
  print('Whole runs, $verifyRuns per cell: run won, duels won of $runLength, '
      'first duel won');
  for (var d = 0; d < difficulties.length; d++) {
    for (final p in verifyPlayers) {
      final s = await runBatch(d, p, verifyRuns, choices: false);
      final all = Tally();
      for (final t in s.per) {
        all.add(t);
      }
      final key = '${difficulties[d].name}/${aiLevels[p].name}';
      rate[key] = s.cleared / s.runs;
      runs += s.runs;
      duels += all.games;
      ko += all.round1Ko;
      saves += all.wardSaves;
      for (var i = 0; i < early.length; i++) {
        early[i] += all.koByTurn[i];
      }
      cells[key] = {
        'runsWon': s.cleared,
        'duelsWon': s.reached,
        'duels': all.games,
        'firstDuelLost': s.per[0].games - s.per[0].wins,
        'moves': all.moves,
        'damage': all.damage,
        'rivalBiggest': all.foeBiggest,
        'wardSaves': all.wardSaves,
        'round1Ko': all.round1Ko,
      };
      print('  ${key.padRight(20)}${pct(rate[key]!)}'
          '  ${(s.reached / s.runs).toStringAsFixed(1)}'
          '  ${pct(s.per[0].winRate)}');
    }
  }
  // The same casual player with a safe, a bold and no instinct about pile
  // size, ignoring the warnings and heeding them. What the warning is worth
  // to each is the gap between the two.
  print('\nCasual people, $personaRuns runs per cell: run won, duels won, '
      'lost duels with a rival strike of half your health');
  for (final d in personaTiers) {
    for (final who in personas) {
      final s = await runBatch(d, 1, personaRuns, persona: who, choices: false);
      final all = Tally();
      for (final t in s.per) {
        all.add(t);
      }
      final key = '${difficulties[d].name}/${who.name}';
      rate[key] = s.cleared / s.runs;
      runs += s.runs;
      duels += all.games;
      ko += all.round1Ko;
      early[0] += all.koByTurn[0];
      final lost = all.games - all.wins;
      cells[key] = {
        'runsWon': s.cleared,
        'duelsWon': s.reached,
        'duels': all.games,
        'lost': lost,
        'lostToBigStrike': all.hammeredLost,
        'moves': all.moves,
        'damage': all.damage,
      };
      print('  ${key.padRight(28)}${pct(rate[key]!)}'
          '  ${(s.reached / s.runs).toStringAsFixed(1)}'
          '  ${pct(all.hammeredLost / max(1, lost))}');
    }
  }
  // The warning has to be worth heeding, whatever the player's instinct.
  for (final d in personaTiers) {
    final n = difficulties[d].name;
    for (final t in ['plain', 'safe', 'bold']) {
      if (rate['$n/$t, heeds']! < rate['$n/$t, ignores']!) {
        problems.add('$n: heeding the warnings hurts a $t player');
      }
    }
  }
  if (ko > 0) problems.add('$ko rival wins inside the first round');
  if (early[0] > 0) {
    problems.add('${early[0]} rival wins before the player had a turn');
  }

  // Balance targets. Wide on purpose: they catch a broken curve.
  void band(String key, double lo, double hi) {
    final v = rate[key]!;
    if (v < lo || v > hi) {
      problems.add('$key wins ${pct(v).trim()} of runs, '
          'target ${pct(lo).trim()} to ${pct(hi).trim()}');
    }
  }

  band('Novice/Casual', 0.6, 0.97);
  band('Adept/Planner', 0.4, 0.9);
  band('Adept/Casual', 0.12, 0.55);
  for (var d = 0; d < 4; d++) {
    final n = difficulties[d].name;
    if (rate['$n/Planner']! < rate['$n/Fumbler']! + 0.2) {
      problems.add('$n: skill barely matters');
    }
  }

  final parts = await fanOut(fuzzRuns, fuzzRun);
  final fuzz = FuzzLog();
  for (final f in parts) {
    fuzz.add(f);
  }
  print('\nFuzzed runs: ${fuzz.runs} runs, ${fuzz.duels} duels, '
      '${fuzz.moves} moves, ${fuzz.casts} spells, ${fuzz.resets} board '
      'resets, ${fuzz.saveChecks} save round trips, ${fuzz.warnChecks} '
      'warnings checked, ${fuzz.cleared} runs '
      'cleared, ward stepped in ${fuzz.wardSaves} times');
  for (final f in fuzz.failures.take(10)) {
    problems.add('fuzz: $f');
  }
  if (fuzz.failures.length > 10) {
    problems.add('fuzz: ${fuzz.failures.length - 10} more failures');
  }

  final version = RegExp(r'^version: (\S+)', multiLine: true)
      .firstMatch(File('pubspec.yaml').readAsStringSync())![1];
  final result = {
    'runs': runs,
    'duels': duels,
    'round1Ko': ko,
    'wardSaves': saves,
    'rivalWinsByPlayerTurnsBegun': early,
    'cells': cells,
    'fuzz': {
      'runs': fuzz.runs,
      'duels': fuzz.duels,
      'moves': fuzz.moves,
      'spells': fuzz.casts,
      'boardResets': fuzz.resets,
      'saveRoundTrips': fuzz.saveChecks,
      'warningsChecked': fuzz.warnChecks,
      'runsCleared': fuzz.cleared,
      'wardSaves': fuzz.wardSaves,
      'failures': fuzz.failures.length,
    },
  };
  print('Scripted runs: $runs runs, $duels duels, $ko first-round knockouts, '
      'ward stepped in during $saves duels.\n'
      'Rival wins by turns the player had begun (0, 1, 2, 3 or more): '
      '${early.join(', ')}');

  final file = File(baselinePath);
  final old = file.existsSync()
      ? jsonDecode(file.readAsStringSync()) as Map<String, dynamic>
      : null;
  final same = old != null && jsonEncode(old['result']) == jsonEncode(result);
  if (old != null && !same) {
    print('\nChanged since the baseline (${old['version']}):');
    final was = (old['result']['cells'] as Map).cast<String, dynamic>();
    for (final k in cells.keys) {
      final a = was[k]?['runsWon'], b = cells[k]!['runsWon'];
      final n = k.contains(',') ? personaRuns : verifyRuns;
      if (a != b) {
        print('  ${k.padRight(28)} runs won '
            '${a == null ? '-' : pct(a / n).trim()}'
            ' -> ${pct(b! / n).trim()}');
      }
    }
    if (jsonEncode(old['result']['fuzz']) != jsonEncode(result['fuzz'])) {
      print('  fuzz coverage counts differ');
    }
  }
  if (problems.isEmpty && (update || old == null)) {
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert({
          'version': version,
          'result': result
        })}\n');
    print('\nBaseline written to $baselinePath for $version.');
  } else if (problems.isEmpty && !same) {
    problems.add('results differ from the committed baseline. If the change '
        'is intended, rerun with --update and commit the baseline');
  }
  print(problems.isEmpty
      ? '\nVERIFIED: ${runs + fuzz.runs} runs, no broken rules.'
      : '\nFAILED:\n${problems.map((p) => '  - $p').join('\n')}');
  return problems.isEmpty;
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
    case 'verify':
      final ok = await verify(args.contains('--update'));
      print('\n${sw.elapsed.inSeconds}s');
      exit(ok ? 0 : 1);
    case 'early':
      await early(arg(1, 1000));
    case 'trace':
      trace(arg(1, 1), arg(2, 2), arg(3, 1));
    default:
      print(
          'usage: sim.dart levels|report|variants|combos|builds|bosses|trace');
  }
  print('\n${sw.elapsed.inSeconds}s');
}
