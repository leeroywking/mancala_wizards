import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/ai.dart';
import 'package:mancala_wizards/core/board.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/core/duel.dart';
import 'package:mancala_wizards/core/run.dart';
import 'package:mancala_wizards/core/sim.dart';

const dummy = Rival('Test', 'the Dummy', 100, 1, 1, 0);

DuelState duel(List<int> mine, List<int> theirs,
        [List<FamiliarId> fam = const []]) =>
    DuelState(
        playerHp: 40,
        rival: dummy,
        familiars: fam,
        rng: Random(1),
        board: Board.fromCounts(mine, theirs));

int total(Board b) =>
    b.stonesOnSide(0) +
    b.stonesOnSide(1) +
    b.stores[0].length +
    b.stores[1].length;

void main() {
  test('sowing passes own store, skips rival store, keeps 48 stones', () {
    final d = duel([4, 4, 4, 4, 4, 14], [4, 4, 4, 4, 4, 4]);
    final n = total(d.board);
    d.play(5);
    expect(total(d.board), n);
    expect(d.board.stores[0].length, 2); // lapped once
    expect(d.board.stores[1].length, 0);
  });

  test('extra turn banks chips and adds mult; the strike lands on passing', () {
    final d = duel([4, 4, 4, 4, 4, 4], [4, 4, 4, 4, 4, 4]);
    d.play(2);
    expect(d.current, 0);
    expect(d.chain, 1);
    expect(d.bank, 1);
    expect(d.currentMult(), 2);
    expect(d.hp[1], 100);
    d.play(0);
    expect(d.hp[1], 98);
    expect(d.current, 1);
    expect(d.bank, 0);
  });

  test('capture takes both pits and scores them', () {
    final d = duel([1, 0, 4, 4, 4, 4], [4, 4, 4, 4, 5, 4]);
    d.play(0); // lands in empty pit 1, facing rival pit 4 (5 stones)
    expect(d.board.stores[0].length, 6);
    expect(d.hp[1], 94);
    expect(d.current, 1);
  });

  test('no capture when the facing pit is empty', () {
    final d = duel([1, 0, 4, 4, 4, 4], [4, 4, 4, 4, 0, 4]);
    d.play(0);
    expect(d.board.stores[0].length, 0);
    expect(d.board.count(0, 1), 1);
  });

  test('familiars: toad, fox, snail, cat stack on a capture', () {
    final d = duel([1, 0, 4, 4, 4, 4], [4, 4, 4, 4, 5, 4],
        [FamiliarId.toad, FamiliarId.fox, FamiliarId.snail, FamiliarId.cat]);
    d.play(0);
    expect(d.hp[1], 100 - (6 * 2 + 1 + 3));
    expect(d.bonusGold, 2);
  });

  test('a dry row sweeps both sides home, strikes, and raises the storm', () {
    // Past the first round, so the opening ward does not soften the sweep.
    final d = duel([0, 0, 0, 0, 0, 1], [4, 4, 4, 4, 4, 4])
      ..turnsDone[0] = 1
      ..turnsDone[1] = 1;
    final ev = d.play(5);
    expect(d.hp[1], 98); // 1 chip x (1 + 1 extra turn)
    expect(d.hp[0], 40 - 24); // rival sweeps 24 stones at x1
    expect(d.storm, 1);
    expect(total(d.board), 48);
    expect(d.board.stores[0], isEmpty);
    expect(d.current, 1);
    expect(ev.any((e) => e.type == EvType.refill), isTrue);
    expect(d.currentMult(), 2);
  });

  test('owl doubles chain mult; raven adds mult for a big pit', () {
    final d = duel([0, 0, 0, 0, 2, 1], [4, 4, 4, 4, 4, 4], [FamiliarId.owl]);
    d.play(5);
    d.play(4);
    expect(d.bank, 2);
    expect(d.currentMult(), 5);
    d.play(5); // third extra turn empties the row: 3 chips x 7
    expect(d.hp[1], 100 - 21);
    final r = duel([0, 0, 0, 0, 0, 6], [4, 4, 4, 4, 4, 4], [FamiliarId.raven]);
    r.play(5);
    expect(r.hp[1], 97); // 1 chip x (1 + 2)
  });

  test('pack rat adds past captures; storm drake doubles long chains', () {
    final d = DuelState(
        playerHp: 40,
        rival: dummy,
        familiars: const [FamiliarId.rat],
        captures: 4,
        board: Board.fromCounts([1, 0, 4, 4, 4, 4], [4, 4, 4, 4, 5, 4]));
    d.play(0); // captures 6, now 5 captures this run
    expect(d.captures, 5);
    expect(d.hp[1], 100 - (6 + 5 ~/ 3));
    final k = duel([0, 0, 0, 3, 2, 1], [4, 4, 4, 4, 4, 4], [FamiliarId.drake]);
    k.play(5);
    expect(k.currentMult(), 2);
    k.play(4);
    expect(k.currentMult(), 6); // (1 + 2 extra turns) doubled
  });

  test('moth counts empty pits', () {
    final d = duel([0, 0, 0, 0, 3, 3], [4, 4, 4, 4, 4, 4], [FamiliarId.moth]);
    expect(d.currentMult(), 3);
  });

  test('rival scoring uses its own mult and twists', () {
    final d = DuelState(
        playerHp: 40,
        rival: const Rival('T', 't', 50, 2, 1, 0, twists: [Twist.tempest]),
        familiars: const [],
        board: Board.fromCounts([4, 4, 4, 4, 4, 4], [4, 4, 4, 4, 4, 4]));
    d.play(0);
    expect(d.current, 1);
    d.play(2); // extra turn, tempest: +2 mult
    expect(d.currentMult(), 4);
    d.play(0);
    expect(d.hp[0], 36);

    final b = DuelState(
        playerHp: 40,
        rival: const Rival('T', 't', 50, 1, 1, 0, twists: [Twist.brambles]),
        familiars: const [],
        board: Board.fromCounts([4, 4, 4, 4, 5, 4], [1, 0, 4, 4, 4, 4]));
    b.current = 1;
    b.play(0);
    expect(b.hp[0], 40 - 12);
  });

  test('runes: power, plenty, ward', () {
    List<RuneId?> at2(RuneId r) => [null, null, r, null, null, null];
    DuelState with_(RuneId r) => DuelState(
        playerHp: 40,
        rival: dummy,
        familiars: const [],
        runes: at2(r),
        board: Board.fromCounts([4, 4, 4, 4, 4, 4], [4, 4, 4, 4, 4, 4]));
    final p = with_(RuneId.power)..play(2);
    expect(p.currentMult(), 3);
    final g = with_(RuneId.plenty)..play(2);
    expect(g.board.count(0, 2), 1);
    // Plenty beside the store must not allow an endless chain.
    final loop = DuelState(
        playerHp: 40,
        rival: dummy,
        familiars: const [],
        runes: [null, null, null, null, null, RuneId.plenty],
        board: Board.fromCounts([4, 4, 4, 4, 4, 1], [4, 4, 4, 4, 4, 4]));
    loop.play(5);
    expect(loop.board.count(0, 5), 1);
    loop.play(5);
    expect(loop.board.count(0, 5), 0);
    // A warded pit cannot be captured by the rival.
    final w = DuelState(
        playerHp: 40,
        rival: dummy,
        familiars: const [],
        runes: [null, null, null, null, RuneId.ward, null],
        board: Board.fromCounts([4, 4, 4, 4, 5, 4], [1, 0, 4, 4, 4, 4]));
    w.current = 1;
    w.play(0);
    expect(w.hp[0], 40);
    expect(w.board.count(0, 4), 5);
  });

  test('spells', () {
    final d = duel([3, 0, 0, 0, 0, 2], [1, 1, 1, 1, 1, 7]);
    d.cast(SpellId.gust, 0);
    expect(d.board.count(0, 1), 3);
    d.cast(SpellId.gust, 5);
    expect(d.bank, 2);
    expect(d.hp[1], 100);
    d.cast(SpellId.kindle, 2);
    expect(d.board.pits[0][2].every((s) => s.kind == StoneKind.ember), isTrue);
    d.cast(SpellId.mirror, 0);
    expect(d.board.count(0, 0), 7);
    expect(d.board.count(1, 5), 0);
    d.hp[0] = 10;
    d.cast(SpellId.mend);
    expect(d.hp[0], 22);
    expect(d.current, 0);
    d.play(1); // lands in empty pit 4 and captures 1: bank 2 + 2
    expect(d.hp[1], 96);
  });

  test('salamander kindles embers on the player side', () {
    final d = DuelState(
        playerHp: 40,
        rival: dummy,
        familiars: const [FamiliarId.salamander],
        rng: Random(3));
    final embers = d.board.pits[0]
        .expand((p) => p)
        .where((s) => s.kind == StoneKind.ember)
        .length;
    expect(embers, 6);
  });

  test('shop: buy, sell, reroll, carve a rune', () {
    final r = RunState(Random(5))..gold = 30;
    r.openShop();
    final f = r.shop!.familiarOffers[0]!;
    r.buyFamiliar(0);
    expect(r.familiars, [f]);
    expect(r.gold, 30 - familiarOf(f).price);
    r.buySpell(0);
    expect(r.spellBook.length, 1);
    final rune = r.shop!.runeOffer!;
    r.buyRune(3);
    expect(r.runes[3], rune);
    expect(r.shop!.runeOffer, isNull);
    expect(r.startDuel().runes[3], rune);
    final g = r.gold;
    r.reroll();
    expect(r.gold, g - 2);
    expect(r.shop!.rerollCost, 3);
    expect(r.shop!.familiarOffers.contains(f), isFalse);
    r.sellFamiliar(f);
    expect(r.familiars, isEmpty);
  });

  DuelState versus(List<Twist> twists,
          {List<int> mine = const [4, 4, 4, 4, 4, 4],
          List<int> theirs = const [4, 4, 4, 4, 4, 4],
          List<FamiliarId> fam = const [],
          int hp = 100,
          int bonus = 0}) =>
      DuelState(
          playerHp: 80,
          rival: Rival('T', 't', hp, 1, 1, 0, twists: twists),
          familiars: fam,
          strikeBonus: bonus,
          rng: Random(2),
          board: Board.fromCounts(mine, theirs));

  test('stoneskin shrugs off small strikes; focus adds flat damage', () {
    final d = versus([Twist.stoneskin]);
    d.play(2);
    d.play(5); // 2 chips x 2 = 4: shrugged off
    expect(d.hp[1], 100);
    final f = versus([Twist.stoneskin], bonus: 3);
    f.play(2);
    f.play(5); // 4 + 3 = 7 gets through
    expect(f.hp[1], 93);
  });

  test('leech heals the rival for half its damage', () {
    final d = versus([Twist.leech], theirs: [1, 0, 4, 4, 4, 4], hp: 100);
    d.hp[1] = 50;
    d.current = 1;
    d.play(0); // captures 4 + 1 = 5 damage, heals 2
    expect(d.hp[0], 75);
    expect(d.hp[1], 52);
  });

  test('fury adds mult below half health', () {
    final d = versus([Twist.fury]);
    d.current = 1;
    expect(d.currentMult(), 1);
    d.hp[1] = 50;
    expect(d.currentMult(), 1 + furyMult);
  });

  test('quick moves first; hoard starts with more stones', () {
    final q = DuelState(
        playerHp: 80,
        rival: const Rival('T', 't', 50, 1, 1, 0, twists: [Twist.quick]),
        familiars: const [],
        rng: Random(1));
    expect(q.current, 1);
    final h = DuelState(
        playerHp: 80,
        rival: const Rival('T', 't', 50, 1, 1, 0, twists: [Twist.hoard]),
        familiars: const [],
        rng: Random(1));
    expect(h.board.stonesOnSide(1), 30);
    expect(h.board.stonesOnSide(0), 24);
  });

  test('lullaby puts one familiar to sleep each board', () {
    final d = DuelState(
        playerHp: 80,
        rival: const Rival('T', 't', 50, 1, 1, 0, twists: [Twist.lullaby]),
        familiars: const [FamiliarId.owl, FamiliarId.fox],
        rng: Random(1));
    expect(d.asleep, isNotNull);
    expect(d.has(d.asleep!), isFalse);
    expect(d.familiars.where(d.has).length, 1);
    expect(d.snap().asleep, d.asleep);
    expect(d.copy().asleep, d.asleep);
  });

  test('star stones add mult, gold stones pay gold, magpie loves both', () {
    final d = versus([], fam: [FamiliarId.magpie]);
    d.board.pits[0][5]
      ..clear()
      ..addAll(const [Stone(StoneKind.star, 0)]);
    d.board.pits[0][4]
      ..clear()
      ..addAll(const [Stone(StoneKind.plain, 0), Stone(StoneKind.gold, 0)]);
    d.play(5); // star stored: +1 mult, magpie +3, extra turn
    expect(d.bank, 4);
    expect(d.currentMult(), 3);
    d.play(4); // gold stored: +1 gold, magpie +3, extra turn
    expect(d.bonusGold, 1);
    expect(d.bank, 8);
  });

  test('hedgehog blunts, bat heals, scarab counts runes', () {
    final h =
        versus([], theirs: [1, 0, 4, 4, 4, 4], fam: [FamiliarId.hedgehog]);
    h.current = 1;
    h.play(0); // 5 damage less 2
    expect(h.hp[0], 77);
    final b = versus([], mine: [1, 0, 4, 4, 4, 4], fam: [FamiliarId.bat]);
    b.hp[0] = 50;
    b.play(0);
    expect(b.hp[0], 55);
    final s = DuelState(
        playerHp: 80,
        rival: dummy,
        familiars: const [FamiliarId.scarab],
        runes: [
          RuneId.ward,
          RuneId.ward,
          null,
          RuneId.power,
          RuneId.ward,
          null
        ],
        board: Board.fromCounts([4, 4, 4, 4, 4, 4], [4, 4, 4, 4, 4, 4]));
    expect(s.currentMult(), 3);
  });

  test('standard rules lay out an uneven board with special stones', () {
    var uneven = 0, special = 0, rivalFirst = 0;
    for (var g = 0; g < 40; g++) {
      final d = DuelState(
          playerHp: 80,
          rival: dummy,
          familiars: const [],
          rules: standardRules,
          rng: Random(g));
      expect(d.board.stonesOnSide(0), 24);
      expect(d.board.stonesOnSide(1), 24);
      for (final row in d.board.pits) {
        for (final p in row) {
          expect(p, isNotEmpty);
        }
      }
      if (d.board.pits[0].any((p) => p.length != 4)) uneven++;
      special += d.board.pits
          .expand((r) => r)
          .expand((p) => p)
          .where((s) => s.kind != StoneKind.plain)
          .length;
      if (d.current == 1) rivalFirst++;
    }
    expect(uneven, greaterThan(35));
    expect(special, greaterThan(100));
    expect(rivalFirst, inInclusiveRange(10, 30));
  });

  test('a run is three acts ending in bosses, the last the Archmage', () {
    for (var seed = 0; seed < 30; seed++) {
      final r = RunState(Random(seed), 2);
      expect(r.ladder.length, runLength);
      expect({for (final x in r.ladder) x.name}.length, runLength);
      for (var i = 0; i < runLength; i++) {
        expect(r.ladder[i].boss, i % duelsPerAct == duelsPerAct - 1);
        if (i > 0) expect(r.ladder[i].hp, greaterThan(r.ladder[i - 1].hp));
        if (i < duelsPerAct) {
          expect(r.ladder[i].boss || r.ladder[i].twists.isEmpty, isTrue);
        }
      }
      expect(r.ladder.last.name, finalBoss.name);
      expect(r.ladder.last.twists, finalBoss.twists);
    }
  });

  test('each act meets the wizards of its own land', () {
    final seen = <String>{};
    for (var seed = 0; seed < 60; seed++) {
      final r = RunState(Random(seed), 2);
      for (var i = 0; i < runLength; i++) {
        final x = r.ladder[i];
        seen.add(x.name);
        final sheet = [...regulars, ...bosses, finalBoss]
            .singleWhere((s) => s.name == x.name);
        expect(sheet.biome, i ~/ duelsPerAct, reason: x.name);
        expect(x.title, sheet.title);
      }
    }
    // Everyone on the roster turns up sooner or later.
    expect(seen.length, regulars.length + bosses.length + 1);
  });

  test('a run saved before the lands keeps its old rivals', () {
    final r = RunState(Random(9), 3)
      ..rivalIndex = 5
      ..attempt = 1;
    final old = r.toJson()..remove('ladder');
    final back = RunState.fromJson(old);
    final was =
        buildLadderV1(Random(r.seed), difficulties[3], standardRules.rivalHp);
    expect(
        [for (final x in back.ladder) x.name], [for (final x in was) x.name]);
    expect(back.rivalIndex, 5);
    expect(back.attempt, 1);
  });

  test('boons, tonics and feathers', () {
    final r = RunState(Random(1), 2)..gold = 20;
    expect(r.feathers, 1);
    r.rivalIndex = 2;
    final d = r.startDuel();
    d.winner = 0;
    r.finishDuel(d);
    expect(r.boonOffer!.length, 3);
    r.boonOffer = [BoonId.vigor, BoonId.perch, BoonId.focus];
    r.takeBoon(BoonId.vigor);
    expect(r.boonOffer, isNull);
    expect(r.maxHp, playerMaxHp + vigorHp);
    r.openShop();
    r.buyTonic();
    expect(r.maxHp, playerMaxHp + vigorHp + tonicHp);
    expect(r.gold > 20, isTrue); // reward, less the tonic
    expect(r.tonicPrice, 5);
    expect(r.startDuel().maxHp[0], r.maxHp);
    r.boonOffer = [BoonId.perch, BoonId.focus, BoonId.feather];
    r.takeBoon(BoonId.perch);
    expect(r.familiarSlots, maxFamiliars + 1);
    expect(r.useFeather(), isTrue);
    expect(r.useFeather(), isFalse);
  });

  test('a saved run comes back the same', () {
    final r = RunState(Random(9), 3)..gold = 40;
    r.familiars.addAll([FamiliarId.owl, FamiliarId.hare]);
    r.rivalIndex = 4;
    r.runes[2] = RuneId.ward;
    r.boonsTaken.add(BoonId.focus);
    r.tonics = 2;
    r.captures = 7;
    r.openShop();
    r.buySpell(0);
    final back = RunState.fromJson(r.toJson());
    expect(back.toJson(), r.toJson());
    expect([for (final x in back.ladder) x.toJson()],
        [for (final x in r.ladder) x.toJson()]);
    // The same duel is dealt after a restart.
    expect(boardCounts(back.startDuel()), boardCounts(r.startDuel()));
  });

  // Every twist against every familiar must reach an end.
  test('every duel terminates under the standard rules', () {
    for (final t in <Twist?>[null, ...Twist.values]) {
      for (final f in FamiliarId.values) {
        for (var g = 0; g < 4; g++) {
          final rng = Random(g * 31 + f.index);
          final d = DuelState(
              playerHp: playerMaxHp,
              rival: Rival('T', 't', 150, 1, 2, 0, twists: [if (t != null) t]),
              familiars: [f, FamiliarId.owl],
              runes: [RuneId.plenty, null, null, RuneId.power, null, null],
              rules: standardRules,
              rng: rng);
          var guard = 0;
          while (d.winner == null) {
            d.play(chooseMove(d, d.current == 0 ? 3 : 2, rng));
            expect(++guard < 3000, isTrue, reason: '$t $f');
          }
        }
      }
    }
  });

  group('opening ward', () {
    // A rival who hits far harder than any real one, about to chain an
    // extra turn into a capture: 6 chips at mult 31.
    DuelState brute() => DuelState(
        playerHp: 80,
        rival: const Rival('Test', 'the Brute', 100, 30, 1, 0),
        familiars: const [],
        rng: Random(1),
        board: Board.fromCounts([4, 4, 4, 4, 4, 4], [4, 4, 4, 1, 1, 1]))
      ..current = 1;

    test('no rival strike can beat you in the first round', () {
      final d = brute();
      expect(d.openingWard, isTrue);
      d.play(5);
      final ev = d.play(4);
      expect(d.winner, isNull);
      expect(d.hp[0], (80 * openingFloor).ceil());
      final strike = ev.firstWhere((e) => e.type == EvType.score);
      expect(strike.text, contains('ward holds'));
      expect(strike.amount, 60);
      // The ward lasts until both wizards have had a turn.
      expect(d.openingWard, isTrue);
      d.play(1);
      expect(d.openingWard, isFalse);
    });

    test('the same strike lands in full once the first round is over', () {
      final d = brute()
        ..turnsDone[0] = 1
        ..turnsDone[1] = 1;
      d.play(5);
      d.play(4);
      expect(d.winner, 1);
    });

    test('the ward covers the rival\'s first turn when you move first', () {
      final d = brute()..current = 0;
      d.play(0);
      expect(d.current, 1);
      expect(d.openingWard, isTrue);
    });

    test('a rival planning ahead knows the ward is there', () {
      final d = brute();
      d.play(5);
      final c = d.copy()..play(4);
      expect(c.winner, isNull);
    });

    test('a duel saved before the ward existed comes back without it', () {
      final d = brute();
      final old = d.toJson()..remove('turnsDone');
      final again = brute()
        ..restore(jsonDecode(jsonEncode(old)) as Map<String, dynamic>);
      expect(again.openingWard, isFalse);
    });

    test('a duel saved in the first round comes back still warded', () {
      final d = brute();
      final again = brute()
        ..restore(jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>);
      expect(again.openingWard, isTrue);
    });
  });

  test('fuzzed runs break no rules', () {
    final log = FuzzLog();
    for (var seed = 0; seed < 150; seed++) {
      log.add(fuzzRun(seed));
    }
    expect(log.failures, isEmpty);
    expect(log.moves, greaterThan(5000));
    expect(log.casts, greaterThan(20));
    expect(log.saveChecks, greaterThan(1000));
  });
}

List<List<int>> boardCounts(DuelState d) => [
      for (final row in d.board.pits) [for (final p in row) p.length]
    ];
