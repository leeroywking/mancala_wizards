/// Headless play: whole duels and whole runs with no screen, for brute-force
/// testing of mechanics, balance and AI levels. Pure Dart.
library;

import 'dart:math';

import 'ai.dart';
import 'board.dart';
import 'content.dart';
import 'duel.dart';
import 'run.dart';

class Tally {
  int games = 0, wins = 0, moves = 0;
  int strikes = 0, damage = 0, biggest = 0;
  int foeBiggest = 0, storms = 0, hpLeft = 0;

  double get winRate => games == 0 ? 0 : wins / games;
  double get avgStrike => strikes == 0 ? 0 : damage / strikes;

  @override
  String toString() => '${(100 * winRate).round().toString().padLeft(3)}% win'
      '  ${(moves / max(1, games)).round()} moves'
      '  strike avg ${avgStrike.toStringAsFixed(1)} max $biggest'
      '  rival max $foeBiggest'
      '  hp left ${wins == 0 ? 0 : hpLeft ~/ wins}';
}

/// Cast Mend when hurt. The only spell the simulated player uses, so its
/// results slightly understate a human who uses the others well.
void _maybeMend(DuelState d, List<SpellId> book) {
  if (d.current != 0 || d.winner != null) return;
  if (d.hp[0] <= d.maxHp[0] - 12 &&
      d.hp[0] < d.maxHp[0] ~/ 2 &&
      book.remove(SpellId.mend)) {
    d.cast(SpellId.mend);
  }
}

/// Play one duel to the end. Side 0 plays at [playerLevel]; the rival at
/// its own level. Returns true if the player won.
bool playDuel(DuelState d, int playerLevel, int rivalLevel, Random rng,
    {Tally? tally, List<SpellId>? spellBook, void Function(String)? trace}) {
  var guard = 0;
  while (d.winner == null) {
    if (++guard > 5000) throw StateError('duel did not end');
    if (spellBook != null) _maybeMend(d, spellBook);
    final side = d.current;
    final before = [d.hp[0], d.hp[1]];
    final move = chooseMove(d, side == 0 ? playerLevel : rivalLevel, rng);
    d.play(move);
    if (tally != null) {
      tally.moves++;
      final dealt = before[1] - d.hp[1], taken = before[0] - d.hp[0];
      if (dealt > 0) {
        tally.strikes++;
        tally.damage += dealt;
        tally.biggest = max(tally.biggest, dealt);
      }
      tally.foeBiggest = max(tally.foeBiggest, taken);
    }
    trace?.call('${side == 0 ? 'You  ' : 'Rival'} sow pit ${move + 1}'
        '   hp ${d.hp[0]} v ${d.hp[1]}\n${boardText(d)}');
  }
  if (tally != null) {
    tally.games++;
    tally.storms += d.storm;
    if (d.winner == 0) {
      tally.wins++;
      tally.hpLeft += d.hp[0];
    }
  }
  return d.winner == 0;
}

/// The board as text: rival's row on top (right to left), yours below.
String boardText(DuelState d) {
  String row(int side) => [
        for (var i = 0; i < Board.pitsPerSide; i++)
          d.board.count(side, i).toString().padLeft(3)
      ].join();
  final top = row(1).split('').reversed.join();
  return '  [${d.board.stores[1].length.toString().padLeft(2)}]$top\n'
      '      ${row(0)}  [${d.board.stores[0].length.toString().padLeft(2)}]'
      '   bank ${d.bank} x ${d.currentMult()}';
}

/// A simple shopper: familiars first, then the rune on a sensible pit,
/// then Mend spells. Keeps what is left.
void shopSensibly(RunState run) {
  final shop = run.shop!;
  for (var i = 0; i < shop.familiarOffers.length; i++) {
    final f = shop.familiarOffers[i];
    if (f != null && f != FamiliarId.cat) run.buyFamiliar(i);
  }
  final rune = shop.runeOffer;
  if (rune != null && run.canBuyRune) {
    // Power and Plenty pay most beside the store; Warding far from it.
    final order = rune == RuneId.ward ? [0, 1, 2, 3, 4, 5] : [5, 4, 3, 2, 1, 0];
    final pit = order.firstWhere((p) => run.runes[p] == null, orElse: () => -1);
    if (pit >= 0) run.buyRune(pit);
  }
  for (var i = 0; i < shop.spellOffers.length; i++) {
    if (shop.spellOffers[i] == SpellId.mend) run.buySpell(i);
  }
}

class RunResult {
  /// Duels won before the run ended (3 = the whole run).
  final int duelsWon;
  const RunResult(this.duelsWon);
}

/// Play a whole run: pick a starting familiar, duel, shop, repeat.
RunResult playRun(int difficulty, int playerLevel, Random rng,
    {List<Tally>? perDuel}) {
  final run = RunState(rng, difficulty);
  run.familiars.add(run.startingChoices().first);
  for (var i = 0; i < rivals.length; i++) {
    run.rivalIndex = i;
    final d = run.startDuel();
    final won = playDuel(d, playerLevel, run.rival.level, rng,
        tally: perDuel?[i], spellBook: run.spellBook);
    if (!won) return RunResult(i);
    run.gold += run.reward(d);
    if (i < rivals.length - 1) {
      run.openShop();
      shopSensibly(run);
    }
  }
  return RunResult(rivals.length);
}
