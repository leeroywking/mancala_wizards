/// Headless play: whole duels and whole runs with no screen, for brute-force
/// testing of mechanics, balance and AI levels. Pure Dart.
library;

import 'dart:isolate';
import 'dart:math';

import 'ai.dart';
import 'board.dart';
import 'content.dart';
import 'duel.dart';
import 'run.dart';

/// Everything measured over a batch of duels.
class Tally {
  int games = 0, wins = 0, moves = 0;
  int strikes = 0, damage = 0, biggest = 0;
  int foeBiggest = 0, storms = 0, hpLeft = 0;

  /// Player turns by how much the choice mattered (see [measureChoices]).
  int turns = 0, forced = 0, flat = 0, sharp = 0;

  /// Times the health lead changed hands, and duels with a rival strike
  /// of at least half the player's full health.
  int leadChanges = 0, hammered = 0;

  /// Damage dealt by both sides, by what caused it.
  final bySource = <String, int>{'chain': 0, 'capture': 0, 'sweep': 0};

  void add(Tally o) {
    games += o.games;
    wins += o.wins;
    moves += o.moves;
    strikes += o.strikes;
    damage += o.damage;
    biggest = max(biggest, o.biggest);
    foeBiggest = max(foeBiggest, o.foeBiggest);
    storms += o.storms;
    hpLeft += o.hpLeft;
    turns += o.turns;
    forced += o.forced;
    flat += o.flat;
    sharp += o.sharp;
    leadChanges += o.leadChanges;
    hammered += o.hammered;
    for (final k in o.bySource.keys) {
      bySource[k] = bySource[k]! + o.bySource[k]!;
    }
  }

  double get winRate => games == 0 ? 0 : wins / games;
  double get avgStrike => strikes == 0 ? 0 : damage / strikes;
  double get avgMoves => games == 0 ? 0 : moves / games;

  @override
  String toString() => '${(100 * winRate).round().toString().padLeft(3)}% win'
      '  ${avgMoves.round()} moves'
      '  strike avg ${avgStrike.toStringAsFixed(1)} max $biggest'
      '  rival max $foeBiggest';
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
/// [rivalLevel]. Returns true if the player won.
bool playDuel(DuelState d, int playerLevel, int rivalLevel, Random rng,
    {Tally? tally,
    List<SpellId>? spellBook,
    bool measureChoices = false,
    void Function(String)? trace}) {
  var guard = 0;
  var lead = 0;
  var hammered = false;
  while (d.winner == null) {
    if (++guard > 5000) throw StateError('duel did not end');
    if (spellBook != null) _maybeMend(d, spellBook);
    final side = d.current;
    final before = [d.hp[0], d.hp[1]];
    if (tally != null && measureChoices && side == 0 && d.chain == 0) {
      // A turn is forced with one legal move, flat when the best move is
      // barely better than the typical one, sharp when it is much better.
      final v = moveValues(d)..sort();
      tally.turns++;
      if (v.length == 1) {
        tally.forced++;
      } else {
        final gap = v.last - v[v.length ~/ 2];
        if (gap < 2) tally.flat++;
        if (gap >= 8) tally.sharp++;
      }
    }
    final move = chooseMove(d, side == 0 ? playerLevel : rivalLevel, rng);
    final ev = d.play(move);
    if (tally != null) {
      tally.moves++;
      final dealt = before[1] - d.hp[1], taken = before[0] - d.hp[0];
      if (dealt > 0) {
        tally.strikes++;
        tally.damage += dealt;
        tally.biggest = max(tally.biggest, dealt);
      }
      tally.foeBiggest = max(tally.foeBiggest, taken);
      if (taken * 2 >= d.maxHp[0]) hammered = true;
      if (dealt + taken > 0) {
        final src = ev.any((e) => e.type == EvType.sweep)
            ? 'sweep'
            : ev.any((e) => e.type == EvType.capture)
                ? 'capture'
                : 'chain';
        tally.bySource[src] = tally.bySource[src]! + dealt + taken;
      }
      final now = (d.hp[0] * d.maxHp[1] - d.hp[1] * d.maxHp[0]).sign.toInt();
      if (now != 0 && lead != 0 && now != lead) tally.leadChanges++;
      if (now != 0) lead = now;
    }
    trace?.call('${side == 0 ? 'You  ' : 'Rival'} sow pit ${move + 1}'
        '   hp ${d.hp[0]} v ${d.hp[1]}\n${boardText(d)}');
  }
  if (tally != null) {
    tally.games++;
    tally.storms += d.storm;
    if (hammered) tally.hammered++;
    if (d.winner == 0) {
      tally.wins++;
      tally.hpLeft += d.hp[0];
    }
  }
  return d.winner == 0;
}

/// The board as text: rival's row on top (right to left), yours below.
String boardText(DuelState d) {
  String cells(Iterable<int> pits, int side) => [
        for (final i in pits) d.board.count(side, i).toString().padLeft(3)
      ].join();
  final all = List.generate(Board.pitsPerSide, (i) => i);
  return '  [${d.board.stores[1].length.toString().padLeft(2)}]'
      '${cells(all.reversed, 1)}\n'
      '      ${cells(all, 0)}  [${d.board.stores[0].length.toString().padLeft(2)}]'
      '   bank ${d.bank} x ${d.currentMult()}';
}

/// Rough worth of each familiar to the simulated shopper, best first.
/// From `tools/sim.dart builds`; only the order matters.
const shopOrder = [
  FamiliarId.owl,
  FamiliarId.fox,
  FamiliarId.drake,
  FamiliarId.rat,
  FamiliarId.hedgehog,
  FamiliarId.moth,
  FamiliarId.snail,
  FamiliarId.magpie,
  FamiliarId.hare,
  FamiliarId.bat,
  FamiliarId.raven,
  FamiliarId.toad,
  FamiliarId.scarab,
  FamiliarId.salamander,
  FamiliarId.cat,
];

/// A simple shopper: the best familiars on offer, then the rune on a
/// sensible pit, then Mend spells, then tonics with what is left.
void shopSensibly(RunState run) {
  final shop = run.shop!;
  final slots = [0, 1, 2]..sort((a, b) {
      int rank(int i) => shop.familiarOffers[i] == null
          ? 99
          : shopOrder.indexOf(shop.familiarOffers[i]!);
      return rank(a) - rank(b);
    });
  for (final i in slots) {
    if (shop.familiarOffers[i] != null) run.buyFamiliar(i);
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
  // Keep a little back for the next stall while there is still room to grow.
  final reserve = run.familiars.length < run.familiarSlots ? 6 : 0;
  while (run.gold - run.tonicPrice >= reserve) {
    run.buyTonic();
  }
}

/// Which boon the simulated player takes.
const boonOrder = [
  BoonId.perch,
  BoonId.focus,
  BoonId.vigor,
  BoonId.feather,
  BoonId.purse
];

class RunLog {
  /// Duels won (runLength = the whole run), feathers burnt, gold left over.
  int won = 0, feathersUsed = 0, goldLeft = 0;
}

/// Play a whole run: take a starting familiar, duel, shop, repeat.
RunLog playRun(int difficulty, int playerLevel, Random rng,
    {List<Tally>? perDuel,
    Rules rules = standardRules,
    FamiliarId? start,
    bool measureChoices = false}) {
  final run = RunState(rng, difficulty, rules);
  final log = RunLog();
  run.familiars.add(start ?? run.startingChoices().first);
  while (true) {
    final i = run.rivalIndex;
    final d = run.startDuel();
    final won = playDuel(d, playerLevel, run.rival.level, run.rng,
        tally: perDuel?[i],
        spellBook: run.spellBook,
        measureChoices: measureChoices);
    if (!won) {
      if (run.useFeather()) {
        log.feathersUsed++;
        continue;
      }
      break;
    }
    log.won = i + 1;
    run.finishDuel(d);
    if (run.lastRival) break;
    if (run.boonOffer != null) {
      run.takeBoon(boonOrder.firstWhere((b) => run.boonOffer!.contains(b)));
    }
    run.openShop();
    shopSensibly(run);
    run.rivalIndex++;
    run.shop = null;
  }
  log.goldLeft = run.gold;
  return log;
}

/// Run [job] for seeds 0..n-1 spread over [workers] isolates and merge.
/// [job] must be a top-level or static function, or a closure over plain data.
Future<List<T>> fanOut<T>(int n, T Function(int seed) job,
    {int workers = 8}) async {
  final chunks = [
    for (var w = 0; w < workers; w++) [for (var s = w; s < n; s += workers) s]
  ];
  final parts = await Future.wait([
    for (final c in chunks) Isolate.run(() => [for (final s in c) (s, job(s))])
  ]);
  final out = [for (final p in parts) ...p]..sort((a, b) => a.$1 - b.$1);
  return [for (final r in out) r.$2];
}
