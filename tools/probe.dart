// Balance and depth probe. Run: dart run tools/probe.dart
import 'dart:math';

import 'package:mancala_wizards/core/ai.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/core/duel.dart';

class R {
  int wins = 0, games = 0, moves = 0, strikes = 0, dmg = 0, big = 0, storms = 0;
  int foeBig = 0, foeHalf = 0;
  @override
  String toString() =>
      '${(100 * wins / games).round()}% win, ${moves ~/ games} moves, '
      'avg strike ${(dmg / max(1, strikes)).toStringAsFixed(1)}, '
      'max $big, storms ${(storms / games).toStringAsFixed(1)}, '
      'rival max $foeBig, games with a 30+ rival strike '
      '${(100 * foeHalf / games).round()}%';
}

/// skill: -1 random, 0..2 as rival cunning.
R run(Rival rival, List<FamiliarId> fam, int skill,
    {int games = 200, List<RuneId?>? runes}) {
  final r = R();
  for (var g = 0; g < games; g++) {
    final rng = Random(g * 7919 + rival.hp);
    final d = DuelState(
        playerHp: playerMaxHp,
        rival: rival,
        familiars: fam,
        runes: runes,
        rng: rng);
    var halved = false;
    while (d.winner == null) {
      final me = d.current == 0;
      final before = d.hp[1], mine = d.hp[0];
      final m = me && skill < 0
          ? d.legalMoves()[rng.nextInt(d.legalMoves().length)]
          : chooseMove(d, me ? skill : rival.cunning, rng);
      d.play(m);
      r.moves++;
      if (mine - d.hp[0] > r.foeBig) r.foeBig = mine - d.hp[0];
      if (mine - d.hp[0] >= 30) halved = true;
      if (me && d.hp[1] < before) {
        r.strikes++;
        r.dmg += before - d.hp[1];
        r.big = max(r.big, before - d.hp[1]);
      }
    }
    r.games++;
    if (halved) r.foeHalf++;
    r.storms += d.storm;
    if (d.winner == 0) r.wins++;
  }
  return r;
}

void main() {
  const builds = [
    <FamiliarId>[],
    [FamiliarId.toad],
    [FamiliarId.toad, FamiliarId.raven],
    [FamiliarId.toad, FamiliarId.raven, FamiliarId.moth],
  ];
  print('== skill x build, per rival ==');
  for (var i = 0; i < rivals.length; i++) {
    for (final s in [-1, 1, 2]) {
      print('${rivals[i].name} skill $s bare: ${run(rivals[i], const [], s)}');
    }
    print(
        '${rivals[i].name} skill 2 build$i: ${run(rivals[i], builds[i + 1], 2)}');
    print(
        '${rivals[i].name} skill 1 build$i: ${run(rivals[i], builds[i + 1], 1)}');
  }
  print('== runes, greedy bot vs Morwen ==');
  for (final rn in RuneId.values) {
    for (final pit in [0, 5]) {
      final rs = List<RuneId?>.filled(6, null)..[pit] = rn;
      print(
          '${rn.name} on pit ${pit + 1}: ${run(rivals[1], const [], 1, runes: rs)}');
    }
  }
  print('== per-familiar, greedy bot vs Morwen ==');
  print('none: ${run(rivals[1], const [], 1)}');
  for (final f in FamiliarId.values) {
    print('${f.name}: ${run(rivals[1], [f], 1)}');
  }
}
