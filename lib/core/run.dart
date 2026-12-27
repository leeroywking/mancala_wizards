/// A run: three acts of rivals ending in bosses, your gold, the shop
/// between duels and the boons bosses leave behind.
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

  Map<String, dynamic> toJson() => {
        'familiars': [for (final f in familiarOffers) f?.name],
        'spells': [for (final s in spellOffers) s?.name],
        'rune': runeOffer?.name,
        'reroll': rerollCost,
      };

  factory Shop.fromJson(Map<String, dynamic> j) => Shop([
        for (final f in j['familiars'])
          f == null ? null : FamiliarId.values.byName(f)
      ], [
        for (final s in j['spells']) s == null ? null : SpellId.values.byName(s)
      ], j['rune'] == null ? null : RuneId.values.byName(j['rune']))
        ..rerollCost = j['reroll'];
}

/// Build the nine rivals of a run: each act crosses one land and meets
/// two of its ordinary wizards and then a boss. Who turns up, and which
/// twists they carry, is drawn from [rng].
List<Rival> buildLadder(Random rng, Difficulty d, [double hpScale = 1]) =>
    _ladder(rng, d, hpScale, (act) {
      final pool = regulars.where((s) => s.biome == act).toList()..shuffle(rng);
      final lair = bosses.where((s) => s.biome == act).toList();
      return [
        pool[0],
        pool[1],
        lair.isEmpty ? finalBoss : lair[rng.nextInt(lair.length)]
      ];
    });

/// The ladder as built before the lands existed, for older saved runs.
List<Rival> buildLadderV1(Random rng, Difficulty d, [double hpScale = 1]) {
  final pool = regularsV1.toList()..shuffle(rng);
  final bossPool = bossesV1.toList()..shuffle(rng);
  return _ladder(
      rng,
      d,
      hpScale,
      (act) => [
            pool[act * 2],
            pool[act * 2 + 1],
            act == acts - 1 ? finalBoss : bossPool[act]
          ]);
}

List<Rival> _ladder(Random rng, Difficulty d, double hpScale,
    List<Sheet> Function(int act) cast) {
  final out = <Rival>[];
  for (var act = 0; act < acts; act++) {
    final sheets = cast(act);
    final boss = sheets.last;
    // One ordinary rival carries a twist in act 2, both in act 3.
    final twisted = act == 0
        ? const <int>[]
        : act == 1
            ? [rng.nextInt(2)]
            : [0, 1];
    for (var k = 0; k < duelsPerAct; k++) {
      final seat = act * duelsPerAct + k;
      final isBoss = k == duelsPerAct - 1;
      final sheet = sheets[k];
      var twists = sheet.twists;
      if (!isBoss && twisted.contains(k)) {
        final options =
            minorTwists.where((t) => !boss.twists.contains(t)).toList();
        twists = [options[rng.nextInt(options.length)]];
      }
      out.add(Rival(
          sheet.name,
          sheet.title,
          (seatHp[seat] * d.hpScale * hpScale / 5).round() * 5,
          1,
          d.levels[seat],
          sheet.hue,
          twists: twists,
          boss: isBoss));
    }
  }
  return out;
}

class RunState {
  /// Everything random in the run comes from this seed, one stream per
  /// stage, so a saved run plays on the same way after a restart.
  final int seed;
  Random rng;
  int gold = 0;
  int rivalIndex = 0;
  final List<FamiliarId> familiars = [];
  final List<SpellId> spellBook = [];

  /// Captures made so far this run (feeds the Pack Rat).
  int captures = 0;

  /// One rune slot per pit on your side.
  final List<RuneId?> runes = List.filled(6, null);
  Shop? shop;

  /// Boons taken, and the ones on offer after a boss falls.
  final List<BoonId> boonsTaken = [];
  List<BoonId>? boonOffer;

  /// Tonics drunk: each is +[tonicHp] maximum health.
  int tonics = 0;
  int feathers;

  /// Times the current duel has been started (after a Phoenix Feather).
  int attempt = 0;

  /// Index into `difficulties`.
  final int difficulty;

  final Rules rules;
  late List<Rival> ladder;

  RunState(
      [Random? rng, this.difficulty = 1, this.rules = standardRules, int? seed])
      : seed = seed ?? (rng ?? Random()).nextInt(1 << 31),
        rng = Random(0),
        feathers = difficulties[difficulty].feathers {
    _stage(0);
    ladder = buildLadder(this.rng, difficulties[difficulty], rules.rivalHp);
  }

  /// Start a fresh random stream for part [n] of the current step.
  void _stage(int n) =>
      rng = Random(seed + 7919 * (rivalIndex * 8 + n) + 104729 * attempt);

  Rival rivalAt(int i) => ladder[i];
  Rival get rival => ladder[rivalIndex];
  bool get lastRival => rivalIndex == ladder.length - 1;
  int get act => rivalIndex ~/ duelsPerAct;

  int _count(BoonId b) => boonsTaken.where((x) => x == b).length;
  int get maxHp =>
      playerMaxHp + vigorHp * _count(BoonId.vigor) + tonicHp * tonics;
  int get familiarSlots => maxFamiliars + _count(BoonId.perch);
  int get strikeBonus => focusDamage * _count(BoonId.focus);

  /// Three familiars to choose a free starting companion from.
  List<FamiliarId> startingChoices() {
    _stage(1);
    return (FamiliarId.values.toList()..shuffle(rng)).take(3).toList();
  }

  DuelState startDuel() {
    _stage(2);
    return DuelState(
      playerHp: maxHp,
      playerMax: maxHp,
      rival: rival,
      familiars: List.of(familiars),
      runes: List.of(runes),
      rules: rules,
      captures: captures,
      strikeBonus: strikeBonus,
      rng: rng,
    );
  }

  /// Gold for winning: a purse that grows each act, more for a boss, a
  /// bonus for health left, plus anything earned inside the duel.
  int reward(DuelState d) =>
      6 + 2 * act + (rival.boss ? 4 : 0) + d.hp[0] ~/ 10 + d.bonusGold;

  /// Bank a won duel: keep the capture count, pay the reward. Returns it.
  int finishDuel(DuelState d) {
    captures = d.captures;
    attempt = 0;
    final r = reward(d);
    gold += r;
    if (rival.boss && !lastRival) {
      _stage(3);
      boonOffer = (BoonId.values.toList()..shuffle(rng)).take(3).toList();
    }
    return r;
  }

  /// After a lost duel: burn a feather to fight it again.
  bool useFeather() {
    if (feathers == 0) return false;
    feathers--;
    attempt++;
    return true;
  }

  void takeBoon(BoonId b) {
    if (boonOffer == null) return;
    boonOffer = null;
    if (b == BoonId.purse) gold += purseGold;
    if (b == BoonId.feather) feathers++;
    boonsTaken.add(b);
  }

  void openShop() {
    _stage(4);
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
        familiars.length < familiarSlots;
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

  /// A tonic is always for sale and costs a little more each time.
  int get tonicPrice => 4 + tonics;
  bool get canBuyTonic => shop != null && gold >= tonicPrice;

  void buyTonic() {
    if (!canBuyTonic) return;
    gold -= tonicPrice;
    tonics++;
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

  Map<String, dynamic> toJson() => {
        'v': 2,
        'ladder': [for (final r in ladder) r.toJson()],
        'seed': seed,
        'difficulty': difficulty,
        'gold': gold,
        'rivalIndex': rivalIndex,
        'familiars': [for (final f in familiars) f.name],
        'spells': [for (final s in spellBook) s.name],
        'captures': captures,
        'runes': [for (final r in runes) r?.name],
        'boons': [for (final b in boonsTaken) b.name],
        'boonOffer':
            boonOffer == null ? null : [for (final b in boonOffer!) b.name],
        'tonics': tonics,
        'feathers': feathers,
        'attempt': attempt,
        'shop': shop?.toJson(),
      };

  /// Rebuild a saved run. Saves from before the lands carry no ladder:
  /// theirs comes back from the seed, the way it was built then.
  factory RunState.fromJson(Map<String, dynamic> j) {
    final r = RunState(null, j['difficulty'], standardRules, j['seed'])
      ..gold = j['gold']
      ..rivalIndex = j['rivalIndex']
      ..captures = j['captures']
      ..tonics = j['tonics']
      ..feathers = j['feathers']
      ..attempt = j['attempt'];
    r.familiars
        .addAll([for (final f in j['familiars']) FamiliarId.values.byName(f)]);
    r.spellBook.addAll([for (final s in j['spells']) SpellId.values.byName(s)]);
    final runes = j['runes'] as List;
    for (var i = 0; i < runes.length; i++) {
      r.runes[i] = runes[i] == null ? null : RuneId.values.byName(runes[i]);
    }
    r.boonsTaken.addAll([for (final b in j['boons']) BoonId.values.byName(b)]);
    if (j['boonOffer'] != null) {
      r.boonOffer = [for (final b in j['boonOffer']) BoonId.values.byName(b)];
    }
    if (j['shop'] != null) r.shop = Shop.fromJson(j['shop']);
    final at = r.rivalIndex;
    if (j['ladder'] != null) {
      r.ladder = [for (final x in j['ladder']) Rival.fromJson(x)];
    } else {
      final tries = r.attempt;
      r.rivalIndex = 0;
      r.attempt = 0;
      r._stage(0);
      r.ladder =
          buildLadderV1(r.rng, difficulties[r.difficulty], r.rules.rivalHp);
      r.rivalIndex = at;
      r.attempt = tries;
    }
    return r;
  }
}
