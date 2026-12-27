/// The duel engine: sowing, captures, scoring, spells. Pure Dart.
///
/// Scoring works per turn, not per sow. Chips from every stone you store
/// pile up in a bank while your turn lasts; each extra turn adds mult; when
/// the turn finally passes, the bank strikes for chips x mult.
library;

import 'dart:math';

import 'board.dart';
import 'content.dart';

enum EvType {
  pickup,
  drop,
  capture,
  tally,
  score,
  extraTurn,
  turn,
  sweep,
  refill,
  spell,
  win
}

/// What the screen should show after an event.
class Snapshot {
  final Board board;
  final List<int> hp;
  final int current;
  final int storm;
  final int chain;

  /// Chips banked so far this turn, and the mult they would strike with.
  final int bank;
  final int mult;
  const Snapshot(this.board, this.hp, this.current, this.storm, this.chain,
      this.bank, this.mult);
}

class DuelEvent {
  final EvType type;
  final int side;
  final Spot? spot;
  final String text;
  final int amount;
  final Snapshot snap;
  const DuelEvent(this.type, this.side, this.snap,
      {this.spot, this.text = '', this.amount = 0});
}

class DuelState {
  Board board;
  final List<int> hp;
  final List<int> maxHp;
  final List<int> baseMult;
  final Twist twist;
  final Rules rules;

  /// The player's familiars and pit runes (side 0 only).
  final List<FamiliarId> familiars;
  final List<RuneId?> runes;
  final Random rng;

  int current = 0;

  /// Extra turns taken in a row by the current side.
  int chain = 0;

  /// Chips banked this turn and mult earned this turn from one-off effects.
  int bank = 0;
  int turnBonus = 0;

  /// Pits whose Rune of Plenty has already regrown a stone this turn.
  final Set<int> plentyUsed = {};

  /// Times the board has been reset. Each one adds +1 mult to both sides.
  int storm = 0;

  /// Captures the player has made this run, this duel included (Pack Rat).
  int captures;

  /// Gold earned inside the duel (Coin Cat).
  int bonusGold = 0;
  int? winner;

  DuelState({
    required int playerHp,
    required Rival rival,
    required this.familiars,
    List<RuneId?>? runes,
    Random? rng,
    Board? board,
    this.rules = const Rules(),
    this.captures = 0,
  })  : board = board ?? Board.fresh(stonesPerPit: rules.stonesPerPit),
        hp = [playerHp, rival.hp],
        maxHp = [playerMaxHp, rival.hp],
        baseMult = [1, rival.mult],
        twist = rival.twist,
        runes = runes ?? List.filled(Board.pitsPerSide, null),
        rng = rng ?? Random() {
    if (rules.rivalFirst) current = 1;
    if (board == null) _dressBoard();
  }

  DuelState._copy(DuelState o)
      : board = o.board.copy(),
        hp = List.of(o.hp),
        maxHp = o.maxHp,
        baseMult = o.baseMult,
        twist = o.twist,
        rules = o.rules,
        familiars = o.familiars,
        runes = o.runes,
        rng = Random(7),
        current = o.current,
        chain = o.chain,
        bank = o.bank,
        turnBonus = o.turnBonus,
        storm = o.storm,
        captures = o.captures,
        bonusGold = o.bonusGold,
        winner = o.winner {
    plentyUsed.addAll(o.plentyUsed);
  }

  DuelState copy() => DuelState._copy(this);

  bool has(FamiliarId f) => familiars.contains(f);

  Snapshot snap() => Snapshot(board.copy(), List.of(hp), current, storm, chain,
      strikeChips(), currentMult());

  List<int> legalMoves() => winner != null
      ? const []
      : [
          for (var i = 0; i < Board.pitsPerSide; i++)
            if (board.count(current, i) > 0) i
        ];

  /// Mult per extra turn in a row.
  int chainStep(int side) => (side == 0 && has(FamiliarId.owl)) ||
          (side == 1 && twist == Twist.tempest)
      ? 2
      : 1;

  int _multFor(int side, int chain, int bonus) {
    var m = baseMult[side] + storm + chain * chainStep(side) + bonus;
    if (side == 0 && has(FamiliarId.moth)) {
      m += board.pits[0].where((p) => p.isEmpty).length ~/ 2;
    }
    if (side == 0 && has(FamiliarId.drake) && chain >= 2) m *= 2;
    return m;
  }

  /// Chips the side to move would strike with right now.
  int strikeChips([int extra = 0]) {
    final chips = bank + extra;
    return chips > 0 && current == 0 && has(FamiliarId.rat)
        ? chips + captures ~/ 2
        : chips;
  }

  /// The mult the side to move would strike with right now.
  int currentMult() => _multFor(current, chain, turnBonus);

  /// Sow from [pit] for the current side and resolve everything that follows.
  List<DuelEvent> play(int pit) {
    final side = current;
    if (winner != null || board.count(side, pit) == 0) {
      throw StateError('illegal move $pit for side $side');
    }
    final ev = <DuelEvent>[];
    final procs = <String>[];

    final hand = List.of(board.pits[side][pit]);
    board.pits[side][pit].clear();
    final sown = hand.length;
    if (side == 0) {
      if (runes[pit] == RuneId.power) {
        turnBonus += 1;
        procs.add('Power rune');
      }
      if (has(FamiliarId.raven) && sown >= 6) {
        turnBonus += 2;
        procs.add('Raven');
      }
    }
    ev.add(DuelEvent(EvType.pickup, side, snap(), spot: Spot(side, pit)));

    var chips = 0;
    var stored = false;
    var spot = Spot(side, pit);
    for (final stone in hand) {
      spot = board.next(spot, side);
      board.at(spot).add(stone);
      if (spot.isStore) {
        chips += stone.chips;
        bank += stone.chips;
        stored = true;
      }
      ev.add(DuelEvent(EvType.drop, side, snap(), spot: spot));
    }

    final extra = spot.isStore;
    if (!spot.isStore && spot.side == side && board.at(spot).length == 1) {
      final opp = Board.opposite(spot);
      final warded = side == 1 && runes[opp.pit] == RuneId.ward;
      if (board.at(opp).isNotEmpty && !warded) {
        final loot = [...board.at(opp), ...board.at(spot)];
        board.at(opp).clear();
        board.at(spot).clear();
        board.stores[side].addAll(loot);
        var c = loot.fold(0, (a, s) => a + s.chips);
        if (side == 0 && has(FamiliarId.toad)) {
          c *= 2;
          procs.add('Toad');
        }
        if (side == 1 && twist == Twist.brambles) {
          c *= 2;
          procs.add('Brambles');
        }
        chips += c;
        bank += c;
        stored = true;
        if (side == 0) captures++;
        if (side == 0 && has(FamiliarId.cat)) {
          bonusGold += 2;
          procs.add('Cat +2 gold');
        }
        ev.add(DuelEvent(EvType.capture, side, snap(),
            spot: spot, amount: loot.length, text: 'Capture!'));
      }
    }

    if (side == 0) {
      var add = 0;
      if (has(FamiliarId.fox) && stored) {
        add += 1;
        procs.add('Fox');
      }
      if (has(FamiliarId.snail) && sown == 1) {
        add += 3;
        procs.add('Snail');
      }
      chips += add;
      bank += add;
      // Once per turn, or a lone stone beside the store would loop for ever.
      if (runes[pit] == RuneId.plenty && plentyUsed.add(pit)) {
        board.pits[0][pit].add(const Stone(StoneKind.plain, 2));
        procs.add('Plenty rune');
      }
    }
    if (chips > 0 || procs.isNotEmpty) {
      ev.add(DuelEvent(EvType.tally, side, snap(),
          amount: chips,
          spot: spot,
          text: [if (chips > 0) '+$chips', ...procs].join(' · ')));
    }

    final boardOver = board.sideEmpty(0) || board.sideEmpty(1);
    if (extra) chain++;
    if (extra && !boardOver) {
      ev.add(DuelEvent(EvType.extraTurn, side, snap(),
          text: 'Extra turn! +${chainStep(side)} mult'));
      return ev;
    }
    if (boardOver) {
      _endBoard(ev, side);
    } else {
      if (bank > 0) {
        final chips = strikeChips();
        bank = 0;
        _hit(ev, side, chips, currentMult());
      }
      if (winner != null) return ev;
      _pass(side);
    }
    if (winner == null) ev.add(DuelEvent(EvType.turn, current, snap()));
    return ev;
  }

  bool canCast(SpellId id, [int? pit]) {
    if (winner != null || current != 0) return false;
    if (!spellOf(id).needsPit) return true;
    if (pit == null) return false;
    switch (id) {
      case SpellId.gust:
        return board.count(0, pit) > 0;
      case SpellId.mirror:
        return board.count(0, pit) > 0 ||
            board.at(Board.opposite(Spot(0, pit))).isNotEmpty;
      default:
        return true;
    }
  }

  /// Cast a spell as the player. Spells do not use up the turn.
  List<DuelEvent> cast(SpellId id, [int? pit]) {
    if (!canCast(id, pit)) throw StateError('cannot cast $id on $pit');
    final ev = <DuelEvent>[];
    final name = spellOf(id).name;
    switch (id) {
      case SpellId.gust:
        final from = Spot(0, pit!);
        final to = board.next(from, 0);
        final moved = List.of(board.at(from));
        board.at(from).clear();
        board.at(to).addAll(moved);
        if (to.isStore) bank += moved.fold(0, (a, s) => a + s.chips);
        ev.add(DuelEvent(EvType.spell, 0, snap(), spot: to, text: name));
      case SpellId.kindle:
        board.pits[0][pit!].addAll(
            const [Stone(StoneKind.ember, 0), Stone(StoneKind.ember, 1)]);
        ev.add(
            DuelEvent(EvType.spell, 0, snap(), spot: Spot(0, pit), text: name));
      case SpellId.mend:
        hp[0] = min(maxHp[0], hp[0] + 12);
        ev.add(DuelEvent(EvType.spell, 0, snap(), text: '$name +12'));
      case SpellId.mirror:
        final a = Spot(0, pit!);
        final b = Board.opposite(a);
        final mine = List.of(board.at(a));
        board.at(a)
          ..clear()
          ..addAll(board.at(b));
        board.at(b)
          ..clear()
          ..addAll(mine);
        ev.add(DuelEvent(EvType.spell, 0, snap(), spot: a, text: name));
    }
    if (board.sideEmpty(0) || board.sideEmpty(1)) {
      _endBoard(ev, 0);
      if (winner == null) ev.add(DuelEvent(EvType.turn, current, snap()));
    }
    return ev;
  }

  void _pass(int from) {
    current = 1 - from;
    chain = 0;
    bank = 0;
    turnBonus = 0;
    plentyUsed.clear();
  }

  /// A row has run dry. As in Kalah, each wizard sweeps the stones left on
  /// their own row into their store, and those stones strike too. Then the
  /// board is set afresh and the storm grows: +1 mult for both wizards.
  void _endBoard(List<DuelEvent> ev, int mover) {
    final left = [0, 0];
    final moverMult = currentMult();
    for (var s = 0; s < 2; s++) {
      for (final p in board.pits[s]) {
        left[s] += p.fold(0, (a, st) => a + st.chips);
        board.stores[s].addAll(p);
        p.clear();
      }
    }
    for (var i = 0; i < 2; i++) {
      left[i] = (left[i] * rules.sweepScale).round();
    }
    final chips = strikeChips(left[mover]);
    bank = 0;
    ev.add(DuelEvent(EvType.sweep, mover, snap(),
        text: 'A row runs dry: leftover stones are swept home'));
    // The mover strikes first, with the mult earned this turn.
    if (chips > 0) _hit(ev, mover, chips, moverMult);
    final other = 1 - mover;
    if (winner == null && left[other] > 0) {
      _hit(ev, other, left[other], baseMult[other] + storm);
    }
    if (winner != null) return;
    board = Board.fresh(stonesPerPit: rules.stonesPerPit);
    storm += rules.stormStep;
    _pass(mover);
    _dressBoard();
    ev.add(DuelEvent(EvType.refill, current, snap(),
        text: 'The storm grows: +1 mult for all'));
  }

  void _hit(List<DuelEvent> ev, int side, int chips, int mult) {
    final dmg = chips * mult;
    final foe = 1 - side;
    hp[foe] = max(0, hp[foe] - dmg);
    ev.add(DuelEvent(EvType.score, side, snap(),
        amount: dmg, text: '$chips × $mult = $dmg'));
    if (hp[foe] == 0) {
      winner = side;
      ev.add(DuelEvent(EvType.win, side, snap()));
    }
  }

  /// Apply the player's board-set effects.
  void _dressBoard() {
    if (!has(FamiliarId.salamander)) return;
    for (var n = 0; n < 6; n++) {
      final pit = board.pits[0][rng.nextInt(Board.pitsPerSide)];
      final i = pit.indexWhere((s) => s.kind == StoneKind.plain);
      if (i >= 0) pit[i] = Stone(StoneKind.ember, pit[i].tint);
    }
  }
}
