/// The duel engine: sowing, captures, scoring, spells. Pure Dart.
library;

import 'dart:math';

import 'board.dart';
import 'content.dart';

enum EvType {
  pickup,
  drop,
  capture,
  score,
  extraTurn,
  turn,
  fade,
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
  const Snapshot(this.board, this.hp, this.current, this.storm, this.chain);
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

  /// The player's familiars (side 0 only).
  final List<FamiliarId> familiars;
  final Random rng;

  int current = 0;

  /// Extra turns taken in a row by the current side.
  int chain = 0;

  /// Times the board has been reset. Each one adds +1 mult to both sides.
  int storm = 0;

  /// Gold earned inside the duel (Coin Cat).
  int bonusGold = 0;
  int? winner;

  DuelState({
    required int playerHp,
    required Rival rival,
    required this.familiars,
    Random? rng,
    Board? board,
  })  : board = board ?? Board.fresh(),
        hp = [playerHp, rival.hp],
        maxHp = [playerMaxHp, rival.hp],
        baseMult = [1, rival.mult],
        rng = rng ?? Random() {
    if (board == null) _kindleSalamander();
  }

  DuelState._copy(DuelState o)
      : board = o.board.copy(),
        hp = List.of(o.hp),
        maxHp = o.maxHp,
        baseMult = o.baseMult,
        familiars = o.familiars,
        rng = Random(7),
        current = o.current,
        chain = o.chain,
        storm = o.storm,
        bonusGold = o.bonusGold,
        winner = o.winner;

  DuelState copy() => DuelState._copy(this);

  bool has(FamiliarId f) => familiars.contains(f);

  Snapshot snap() => Snapshot(board.copy(), List.of(hp), current, storm, chain);

  List<int> legalMoves() => winner != null
      ? const []
      : [
          for (var i = 0; i < Board.pitsPerSide; i++)
            if (board.count(current, i) > 0) i
        ];

  /// Mult the given side would get on its next move, before per-move bonuses.
  int standingMult(int side) {
    var m = baseMult[side] + storm;
    if (side == 0) {
      if (has(FamiliarId.owl) && current == 0) m += chain;
      if (has(FamiliarId.moth) &&
          board.stores[0].length < board.stores[1].length) {
        m += 1;
      }
    }
    return m;
  }

  /// Sow from [pit] for the current side and resolve everything that follows.
  List<DuelEvent> play(int pit) {
    final side = current;
    if (winner != null || board.count(side, pit) == 0) {
      throw StateError('illegal move $pit for side $side');
    }
    final ev = <DuelEvent>[];
    final procs = <String>[];
    var mult = standingMult(side);
    final mothOn = side == 0 &&
        has(FamiliarId.moth) &&
        board.stores[0].length < board.stores[1].length;

    final hand = List.of(board.pits[side][pit]);
    board.pits[side][pit].clear();
    final sown = hand.length;
    ev.add(DuelEvent(EvType.pickup, side, snap(), spot: Spot(side, pit)));

    var chips = 0;
    var stored = false;
    var spot = Spot(side, pit);
    for (final stone in hand) {
      spot = board.next(spot, side);
      board.at(spot).add(stone);
      if (spot.isStore) {
        chips += stone.chips;
        stored = true;
      }
      ev.add(DuelEvent(EvType.drop, side, snap(), spot: spot));
    }

    final extra = spot.isStore;
    if (!spot.isStore && spot.side == side && board.at(spot).length == 1) {
      final opp = Board.opposite(spot);
      if (board.at(opp).isNotEmpty) {
        final loot = [...board.at(opp), ...board.at(spot)];
        board.at(opp).clear();
        board.at(spot).clear();
        board.stores[side].addAll(loot);
        var c = loot.fold(0, (a, s) => a + s.chips);
        if (side == 0 && has(FamiliarId.toad)) {
          c *= 2;
          procs.add('Toad');
        }
        chips += c;
        stored = true;
        if (side == 0 && has(FamiliarId.cat)) {
          bonusGold += 2;
          procs.add('Cat +2g');
        }
        ev.add(DuelEvent(EvType.capture, side, snap(),
            spot: spot, amount: loot.length, text: 'Capture!'));
      }
    }

    if (side == 0) {
      if (has(FamiliarId.fox) && stored) {
        chips += 2;
        procs.add('Fox');
      }
      if (has(FamiliarId.snail) && sown == 1) {
        chips += 4;
        procs.add('Snail');
      }
      if (has(FamiliarId.raven) && sown >= 6) {
        mult += 1;
        procs.add('Raven');
      }
      if (has(FamiliarId.owl) && chain > 0) procs.add('Owl');
      if (mothOn) procs.add('Moth');
    }

    if (chips > 0) _strike(ev, side, chips, mult, procs);
    if (winner != null) return ev;

    if (extra) {
      chain++;
      ev.add(DuelEvent(EvType.extraTurn, side, snap(), text: 'Extra turn!'));
    } else {
      current = 1 - side;
      chain = 0;
    }
    _checkBoardEnd(ev);
    if (!extra) ev.add(DuelEvent(EvType.turn, current, snap()));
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
        ev.add(DuelEvent(EvType.spell, 0, snap(), spot: to, text: name));
        if (to.isStore) {
          _strike(ev, 0, moved.fold(0, (a, s) => a + s.chips), standingMult(0),
              const []);
        }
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
    if (winner == null) _checkBoardEnd(ev);
    return ev;
  }

  void _strike(
      List<DuelEvent> ev, int side, int chips, int mult, List<String> procs) {
    final dmg = chips * mult;
    final foe = 1 - side;
    hp[foe] = max(0, hp[foe] - dmg);
    final tail = procs.isEmpty ? '' : '\n${procs.join(' · ')}';
    ev.add(DuelEvent(EvType.score, side, snap(),
        amount: dmg, text: '$chips × $mult = $dmg$tail'));
    if (hp[foe] == 0) {
      winner = side;
      ev.add(DuelEvent(EvType.win, side, snap()));
    }
  }

  /// When either row is empty the leftover stones fade, the board is set
  /// afresh and the storm grows: +1 mult for both wizards.
  void _checkBoardEnd(List<DuelEvent> ev) {
    if (!board.sideEmpty(0) && !board.sideEmpty(1)) return;
    for (final side in board.pits) {
      for (final p in side) {
        p.clear();
      }
    }
    ev.add(DuelEvent(EvType.fade, current, snap(), text: 'The stones fade…'));
    board = Board.fresh();
    storm++;
    _kindleSalamander();
    ev.add(DuelEvent(EvType.refill, current, snap(),
        text: 'The storm grows: +1 mult for all'));
  }

  void _kindleSalamander() {
    if (!has(FamiliarId.salamander)) return;
    for (var n = 0; n < 3; n++) {
      final pit = board.pits[0][rng.nextInt(Board.pitsPerSide)];
      final i = pit.indexWhere((s) => s.kind == StoneKind.plain);
      if (i >= 0) pit[i] = Stone(StoneKind.ember, pit[i].tint);
    }
  }
}
