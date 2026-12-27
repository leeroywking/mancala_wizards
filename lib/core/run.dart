/// A run: the ladder of rivals, your gold, and the shop between duels.
library;

import 'dart:math';

import 'content.dart';
import 'duel.dart';

class Shop {
  final List<FamiliarId?> familiarOffers;
  final List<SpellId?> spellOffers;
  RuneId? runeOffer;
  int rerollCost = 2;
  Shop(this.familiarOffers, this.spellOffers, this.runeOffer);
}

class RunState {
  final Random rng;
  int gold = 0;
  int rivalIndex = 0;
  final List<FamiliarId> familiars = [];
  final List<SpellId> spellBook = [];

  /// Captures made so far this run (feeds the Pack Rat).
  int captures = 0;

  /// One rune slot per pit on your side.
  final List<RuneId?> runes = List.filled(6, null);
  Shop? shop;

  /// Index into `difficulties`.
  final int difficulty;

  final Rules rules;

  RunState([Random? rng, this.difficulty = 1, this.rules = const Rules()])
      : rng = rng ?? Random();

  Rival rivalAt(int i) => rivals[i].tuned(
      difficulties[difficulty].levels[i], difficulties[difficulty].hpScale);

  Rival get rival => rivalAt(rivalIndex);
  bool get lastRival => rivalIndex == rivals.length - 1;

  /// Three familiars to choose a free starting companion from.
  List<FamiliarId> startingChoices() =>
      (FamiliarId.values.toList()..shuffle(rng)).take(3).toList();

  DuelState startDuel() => DuelState(
        playerHp: playerMaxHp,
        rival: rival,
        familiars: List.of(familiars),
        runes: List.of(runes),
        rules: rules,
        captures: captures,
        rng: rng,
      );

  /// Gold for winning: a flat purse, a bonus for health left, plus
  /// anything earned inside the duel.
  int reward(DuelState d) => 7 + d.hp[0] ~/ 10 + d.bonusGold;

  /// Bank a won duel: keep the capture count, pay the reward. Returns it.
  int finishDuel(DuelState d) {
    captures = d.captures;
    final r = reward(d);
    gold += r;
    return r;
  }

  void openShop() {
    shop = Shop(_rollFamiliars(), _rollSpells(), _rollRune());
  }

  List<FamiliarId?> _rollFamiliars() {
    final pool = FamiliarId.values.where((f) => !familiars.contains(f)).toList()
      ..shuffle(rng);
    return List<FamiliarId?>.of(pool.take(3));
  }

  List<SpellId?> _rollSpells() => List.generate(
      2, (_) => SpellId.values[rng.nextInt(SpellId.values.length)]);

  RuneId _rollRune() => RuneId.values[rng.nextInt(RuneId.values.length)];

  bool get canBuyRune =>
      shop?.runeOffer != null && gold >= runeOf(shop!.runeOffer!).price;

  /// Carve the offered rune into [pit], replacing any rune already there.
  void buyRune(int pit) {
    if (!canBuyRune) return;
    final r = shop!.runeOffer!;
    gold -= runeOf(r).price;
    runes[pit] = r;
    shop!.runeOffer = null;
  }

  bool canBuyFamiliar(int slot) {
    final f = shop?.familiarOffers[slot];
    return f != null &&
        gold >= familiarOf(f).price &&
        familiars.length < maxFamiliars;
  }

  void buyFamiliar(int slot) {
    if (!canBuyFamiliar(slot)) return;
    final f = shop!.familiarOffers[slot]!;
    gold -= familiarOf(f).price;
    familiars.add(f);
    shop!.familiarOffers[slot] = null;
  }

  bool canBuySpell(int slot) {
    final s = shop?.spellOffers[slot];
    return s != null &&
        gold >= spellOf(s).price &&
        spellBook.length < maxSpells;
  }

  void buySpell(int slot) {
    if (!canBuySpell(slot)) return;
    final s = shop!.spellOffers[slot]!;
    gold -= spellOf(s).price;
    spellBook.add(s);
    shop!.spellOffers[slot] = null;
  }

  int sellValue(FamiliarId f) => familiarOf(f).price ~/ 2;

  void sellFamiliar(FamiliarId f) {
    if (familiars.remove(f)) gold += sellValue(f);
  }

  bool get canReroll => shop != null && gold >= shop!.rerollCost;

  void reroll() {
    if (!canReroll) return;
    final s = shop!;
    gold -= s.rerollCost;
    s.rerollCost++;
    s.familiarOffers
      ..clear()
      ..addAll(_rollFamiliars());
    s.spellOffers
      ..clear()
      ..addAll(_rollSpells());
    s.runeOffer = _rollRune();
  }
}
