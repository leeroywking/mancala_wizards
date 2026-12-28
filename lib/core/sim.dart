/// Headless play: whole duels and whole runs with no screen, for brute-force
/// testing of mechanics, balance and AI levels. Pure Dart.
library;

import 'dart:convert';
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

  /// Lost duels that had such a strike.
  int hammeredLost = 0;

  /// Rival wins by how many turns the player had begun (3 = three or more),
  /// and the most health lost before the player's second turn began.
  final koByTurn = [0, 0, 0, 0];
  int openingMax = 0;

  /// Rival wins inside the first round (the opening ward forbids them),
  /// and duels in which the ward stepped in.
  int round1Ko = 0, wardSaves = 0;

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
    hammeredLost += o.hammeredLost;
    openingMax = max(openingMax, o.openingMax);
    round1Ko += o.round1Ko;
    wardSaves += o.wardSaves;
    for (var i = 0; i < koByTurn.length; i++) {
      koByTurn[i] += o.koByTurn[i];
    }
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
    Persona? persona,
    List<SpellId>? spellBook,
    bool measureChoices = false,
    void Function(String)? trace}) {
  var guard = 0;
  var lead = 0;
  var hammered = false;
  var myTurns = 0;
  var warded = false;
  while (d.winner == null) {
    if (++guard > 5000) throw StateError('duel did not end');
    if (spellBook != null) _maybeMend(d, spellBook);
    final side = d.current;
    final before = [d.hp[0], d.hp[1]];
    if (side == 0 && d.chain == 0) myTurns++;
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
    final move = side == 0 && persona != null
        ? persona.move(d, rng)
        : chooseMove(d, side == 0 ? playerLevel : rivalLevel, rng);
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
      if (ev.any((e) => e.text.contains('ward holds'))) warded = true;
      if (myTurns <= 1) {
        tally.openingMax = max(tally.openingMax, d.maxHp[0] - d.hp[0]);
      }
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
    if (hammered && d.winner == 1) tally.hammeredLost++;
    if (d.winner == 1) tally.koByTurn[min(myTurns, 3)]++;
    if (d.winner == 1 && d.openingWard) tally.round1Ko++;
    if (warded) tally.wardSaves++;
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
    Persona? persona,
    bool measureChoices = false}) {
  final run = RunState(rng, difficulty, rules);
  final log = RunLog();
  run.familiars.add(start ?? run.startingChoices().first);
  while (true) {
    final i = run.rivalIndex;
    final d = run.startDuel();
    final won = playDuel(d, playerLevel, run.rival.level, run.rng,
        tally: perDuel?[i],
        persona: persona,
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

/// What a batch of fuzzed runs covered.
class FuzzLog {
  int runs = 0, duels = 0, moves = 0, casts = 0, cleared = 0;
  int resets = 0, wardSaves = 0, saveChecks = 0, warnChecks = 0;

  /// Broken rules found, with the seed that reproduces each.
  final failures = <String>[];

  void add(FuzzLog o) {
    runs += o.runs;
    duels += o.duels;
    moves += o.moves;
    casts += o.casts;
    cleared += o.cleared;
    resets += o.resets;
    wardSaves += o.wardSaves;
    saveChecks += o.saveChecks;
    warnChecks += o.warnChecks;
    failures.addAll(o.failures);
  }
}

int _stones(Board b) =>
    b.pits.fold(0, (a, row) => a + row.fold(0, (x, p) => x + p.length)) +
    b.stores[0].length +
    b.stores[1].length;

/// Play one whole run badly on purpose and check after every single action
/// that the rules still hold. The player is a mix of random legal moves and
/// an AI level, casts any spell at any pit it is allowed to, and shops at
/// random. Nothing here knows how to play well: it is looking for states
/// the engine should never reach, not for balance.
FuzzLog fuzzRun(int seed) {
  final rng = Random(seed);
  final log = FuzzLog()..runs = 1;
  final tier = seed % difficulties.length;
  // A third of runs are pure noise, a third mostly sensible (so later lands
  // and bosses get reached), the rest in between.
  final wild = const [1.0, 0.1, 0.5][(seed ~/ 5) % 3];
  final level = rng.nextInt(aiLevels.length - 1);
  void fail(String what) {
    if (log.failures.length < 5) log.failures.add('seed $seed: $what');
  }

  try {
    final run = RunState(rng, tier);
    final picks = run.startingChoices();
    run.familiars.add(picks[rng.nextInt(picks.length)]);
    while (true) {
      final d = run.startDuel();
      log.duels++;
      // A set board: the standard stones, a Hoard rival's extras, and the
      // Hare's star unless a Lullaby has put the Hare to sleep.
      int full() =>
          d.rules.stonesPerPit * Board.pitsPerSide * 2 +
          (d.twist(Twist.hoard) ? Board.pitsPerSide : 0) +
          (d.has(FamiliarId.hare) ? 1 : 0);
      if (_stones(d.board) != full()) fail('fresh board has wrong count');
      var guard = 0;
      // A warning being held to account: the number shown, and the health
      // the player had when it was shown.
      (int, int)? watch;
      while (d.winner == null) {
        if (++guard > 5000) {
          fail('duel did not end');
          return log;
        }
        final wasWarded = d.openingWard;
        final before = _stones(d.board);
        final storm = d.storm;
        final hp0 = d.hp[0];
        List<DuelEvent> ev;
        var grown = 0;
        if (d.current == 0 && run.spellBook.isNotEmpty && rng.nextInt(5) == 0) {
          final i = rng.nextInt(run.spellBook.length);
          final id = run.spellBook[i];
          final pit =
              spellOf(id).needsPit ? rng.nextInt(Board.pitsPerSide) : null;
          if (!d.canCast(id, pit)) continue;
          run.spellBook.removeAt(i);
          // A spell changes the board: the last warning no longer applies.
          watch = null;
          ev = d.cast(id, pit);
          log.casts++;
          if (id == SpellId.kindle) grown = 2;
        } else {
          final moves = d.legalMoves();
          if (moves.isEmpty) {
            fail('no legal move in a live duel');
            return log;
          }
          final side = d.current;
          if (side == 0) watch = null;
          final move = side == 0 && rng.nextDouble() < wild
              ? moves[rng.nextInt(moves.length)]
              : chooseMove(d, side == 0 ? level : run.rival.level, rng);
          if (side == 0 && log.moves % 5 == 0) {
            watch = (warnings(d)[move], d.hp[0]);
            log.warnChecks++;
          }
          ev = d.play(move);
          log.moves++;
          if (ev.any((e) => e.text.contains('Plenty rune'))) grown = 1;
        }
        // Health stays in range and a duel ends exactly when someone is out.
        for (var s = 0; s < 2; s++) {
          if (d.hp[s] < 0 || d.hp[s] > d.maxHp[s]) fail('health out of range');
        }
        final out = d.hp[0] == 0 ? 1 : (d.hp[1] == 0 ? 0 : null);
        if (d.winner != out) fail('winner ${d.winner} but health ${d.hp}');
        if (d.hp[0] == 0 && d.hp[1] == 0) fail('both wizards out');
        // The opening ward: nobody is beaten in the first round.
        if (wasWarded) {
          if (d.winner == 1) fail('rival won in the first round');
          final floor = (d.maxHp[0] * openingFloor).ceil();
          if (d.hp[0] < min(hp0, floor)) fail('ward let health under floor');
          if (ev.any((e) => e.text.contains('ward holds'))) log.wardSaves++;
        } else if (ev.any((e) => e.text.contains('ward holds'))) {
          fail('ward acted after the first round');
        }
        // Stones are never lost or made, except by the things that say so.
        if (d.storm != storm) {
          log.resets++;
          if (_stones(d.board) != full()) fail('reset board has wrong count');
        } else if (d.winner == null && _stones(d.board) != before + grown) {
          fail('stones changed from $before to ${_stones(d.board)}');
        }
        if (d.bank < 0 || d.chain < 0) fail('negative bank or chain');
        // The warning shown for a move is never less than what follows it.
        if (watch != null) {
          final (shown, had) = watch;
          if (had - d.hp[0] > shown) {
            fail('warned $shown but lost ${had - d.hp[0]}');
          }
          if (d.storm != storm) watch = null;
        }
        // A duel saved here comes back the same.
        if (rng.nextInt(4) == 0) {
          log.saveChecks++;
          final saved = jsonEncode(d.toJson());
          final again = run.startDuel()
            ..restore(jsonDecode(saved) as Map<String, dynamic>);
          if (jsonEncode(again.toJson()) != saved) fail('save changed a duel');
          if (again.openingWard != d.openingWard ||
              again.currentMult() != d.currentMult() ||
              '${again.legalMoves()}' != '${d.legalMoves()}') {
            fail('restored duel plays differently');
          }
        }
      }
      if (d.winner != 0) {
        if (run.useFeather()) continue;
        break;
      }
      run.finishDuel(d);
      if (run.lastRival) {
        log.cleared++;
        break;
      }
      if (run.boonOffer != null) {
        run.takeBoon(run.boonOffer![rng.nextInt(run.boonOffer!.length)]);
      }
      run.openShop();
      for (var n = rng.nextInt(12); n > 0; n--) {
        switch (rng.nextInt(7)) {
          case 0:
            run.buyFamiliar(rng.nextInt(3));
          case 1:
            run.buySpell(rng.nextInt(2));
          case 2:
            run.buyRune(rng.nextInt(Board.pitsPerSide));
          case 3:
            run.buyTonic();
          case 4:
            run.reroll();
          case 5:
            if (run.familiars.length > 1 && rng.nextInt(4) == 0) {
              run.sellFamiliar(
                  run.familiars[rng.nextInt(run.familiars.length)]);
            }
          default:
            shopSensibly(run);
        }
        if (run.gold < 0) fail('gold went negative');
        if (run.familiars.length > run.familiarSlots) fail('too many pets');
        if (run.spellBook.length > maxSpells) fail('too many spells');
      }
      // A run saved in the shop comes back the same.
      final saved = jsonEncode(run.toJson());
      final back = RunState.fromJson(jsonDecode(saved) as Map<String, dynamic>);
      if (jsonEncode(back.toJson()) != saved) fail('save changed a run');
      run.rivalIndex++;
      run.shop = null;
    }
  } catch (e, st) {
    fail('threw $e\n${st.toString().split('\n').take(4).join('\n')}');
  }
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
