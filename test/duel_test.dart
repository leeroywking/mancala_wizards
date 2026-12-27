import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/ai.dart';
import 'package:mancala_wizards/core/board.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/core/duel.dart';
import 'package:mancala_wizards/core/run.dart';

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
    final d = duel([0, 0, 0, 0, 0, 1], [4, 4, 4, 4, 4, 4]);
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
    expect(d.hp[1], 100 - (6 + 5 ~/ 2));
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
        rival: const Rival('T', 't', 50, 2, 1, 0, Twist.tempest),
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
        rival: const Rival('T', 't', 50, 1, 1, 0, Twist.brambles),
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

  // Balance probe: a wary bot stands in for the player.
  test('every duel terminates; print win rates', () {
    final builds = <String, List<List<FamiliarId>>>{
      'bare': [[], [], []],
      'typical': [
        [FamiliarId.fox],
        [FamiliarId.fox, FamiliarId.toad],
        [FamiliarId.fox, FamiliarId.toad, FamiliarId.raven]
      ],
    };
    for (final b in builds.entries) {
      for (var ri = 0; ri < rivals.length; ri++) {
        var wins = 0, turns = 0, hpLeft = 0;
        const games = 60;
        for (var g = 0; g < games; g++) {
          final rng = Random(g * 31 + ri);
          final d = DuelState(
              playerHp: playerMaxHp,
              rival: rivals[ri],
              familiars: b.value[ri],
              rng: rng);
          var guard = 0;
          while (d.winner == null) {
            d.play(chooseMove(d, d.current == 0 ? 2 : rivals[ri].level, rng));
            expect(++guard < 2000, isTrue);
          }
          turns += guard;
          if (d.winner == 0) {
            wins++;
            hpLeft += d.hp[0];
          }
        }
        // ignore: avoid_print
        print('${b.key} vs ${rivals[ri].name}: $wins/$games wins, '
            '${turns ~/ games} moves avg, hp left ${wins == 0 ? 0 : hpLeft ~/ wins}');
      }
    }
  });
}
