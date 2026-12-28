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
  final FamiliarId? asleep;
  const Snapshot(this.board, this.hp, this.current, this.storm, this.chain,
      this.bank, this.mult,
      [this.asleep]);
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
  final List<Twist> twists;
  final Rules rules;

  /// Flat damage added to every strike the player lands (Focus boon).
  final int strikeBonus;

  /// The familiar a Lullaby has put to sleep until the next board.
  FamiliarId? asleep;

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

  /// Turns each side has finished. The first round lasts until both have
  /// had one, and while it lasts the player is under the opening ward.
  final List<int> turnsDone = [0, 0];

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
    this.strikeBonus = 0,
    int? playerMax,
  })  : board = board ?? Board.fresh(),
        hp = [playerHp, rival.hp],
        maxHp = [playerMax ?? max(playerHp, playerMaxHp), rival.hp],
        baseMult = [1, rival.mult],
        twists = rival.twists,
        runes = runes ?? List.filled(Board.pitsPerSide, null),
        rng = rng ?? Random() {
    if (rules.coinFlip && this.rng.nextBool()) current = 1;
    if (rules.rivalFirst || twists.contains(Twist.quick)) current = 1;
    if (board == null) _setBoard();
  }

  DuelState._copy(DuelState o)
      : board = o.board.copy(),
        hp = List.of(o.hp),
        maxHp = o.maxHp,
        baseMult = o.baseMult,
        twists = o.twists,
        rules = o.rules,
        strikeBonus = o.strikeBonus,
        asleep = o.asleep,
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
    turnsDone
      ..[0] = o.turnsDone[0]
      ..[1] = o.turnsDone[1];
  }

  /// True in the first round. No rival strike can take the player under
  /// [openingFloor] of their health until both wizards have had a turn, so
  /// nobody is beaten before they have played.
  bool get openingWard =>
      turnsDone[0] < wardRounds || turnsDone[1] < wardRounds;

  DuelState copy() => DuelState._copy(this);

  /// Everything that changes during a duel, for saving one in progress.
  Map<String, dynamic> toJson() => {
        'board': board.toJson(),
        'hp': hp,
        'current': current,
        'chain': chain,
        'bank': bank,
        'turnBonus': turnBonus,
        'plenty': plentyUsed.toList(),
        'storm': storm,
        'turnsDone': turnsDone,
        'captures': captures,
        'bonusGold': bonusGold,
        'asleep': asleep?.name,
        'winner': winner,
      };

  /// Put a saved duel back onto a freshly started one against the same
  /// rival. Throws if the save does not fit.
  void restore(Map<String, dynamic> j) {
    final b = Board.fromJson(j['board'] as Map<String, dynamic>);
    final h = (j['hp'] as List).cast<int>();
    if (h.length != 2) throw const FormatException('not a duel');
    board = b;
    hp
      ..[0] = h[0].clamp(0, maxHp[0])
      ..[1] = h[1].clamp(0, maxHp[1]);
    current = (j['current'] as int).clamp(0, 1);
    chain = j['chain'] as int;
    bank = j['bank'] as int;
    turnBonus = j['turnBonus'] as int;
    plentyUsed
      ..clear()
      ..addAll((j['plenty'] as List).cast<int>());
    storm = j['storm'] as int;
    // Saves from before the opening ward carry no count: treat it as over.
    final t = (j['turnsDone'] as List?)?.cast<int>() ??
        const [wardRounds, wardRounds];
    turnsDone
      ..[0] = t[0]
      ..[1] = t[1];
    captures = j['captures'] as int;
    bonusGold = j['bonusGold'] as int;
    final a = j['asleep'];
    asleep = a == null ? null : FamiliarId.values.byName(a as String);
    winner = j['winner'] as int?;
  }

  bool has(FamiliarId f) => f != asleep && familiars.contains(f);
  bool twist(Twist t) => twists.contains(t);

  Snapshot snap() => Snapshot(board.copy(), List.of(hp), current, storm, chain,
      strikeChips(), currentMult(), asleep);

  List<int> legalMoves() => winner != null
      ? const []
      : [
          for (var i = 0; i < Board.pitsPerSide; i++)
            if (board.count(current, i) > 0) i
        ];

  /// Mult per extra turn in a row.
  int chainStep(int side) =>
      (side == 0 && has(FamiliarId.owl)) || (side == 1 && twist(Twist.tempest))
          ? 2
          : 1;

  int _multFor(int side, int chain, int bonus) {
    var m = baseMult[side] + storm + chain * chainStep(side) + bonus;
    if (side == 0 && has(FamiliarId.moth)) {
      m += board.pits[0].where((p) => p.isEmpty).length ~/ 2;
    }
    if (side == 0 && has(FamiliarId.scarab)) {
      m += runes.where((r) => r != null).length ~/ 2;
    }
    if (side == 1 && twist(Twist.fury) && hp[1] * 2 <= maxHp[1]) m += furyMult;
    if (rules.lastStand > 0 && hp[side] * 3 < maxHp[side]) {
      m += rules.lastStand;
    }
    if (side == 0 && has(FamiliarId.drake) && chain >= 2) m *= 2;
    return m;
  }

  /// Chips the side to move would strike with right now.
  int strikeChips([int extra = 0]) {
    final chips = bank + extra;
    return chips > 0 && current == 0 && has(FamiliarId.rat)
        ? chips + captures ~/ 3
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
        final c = stone.chips + _special(stone, side, procs);
        chips += c;
        bank += c;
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
        for (final st in loot) {
          c += _special(st, side, procs);
        }
        if (side == 0 && has(FamiliarId.toad)) {
          c *= 2;
          procs.add('Toad');
        }
        if (side == 1 && twist(Twist.brambles)) {
          c *= 2;
          procs.add('Brambles');
        }
        chips += c;
        bank += c;
        stored = true;
        if (side == 0) captures++;
        if (side == 0 && has(FamiliarId.bat)) {
          hp[0] = min(maxHp[0], hp[0] + 5);
          procs.add('Bat +5 health');
        }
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

  /// Side effects of a special stone reaching [side]'s store. Returns any
  /// extra chips it earns.
  int _special(Stone stone, int side, List<String> procs) {
    if (stone.kind == StoneKind.plain) return 0;
    if (stone.kind == StoneKind.star) {
      final m = side == 0 && has(FamiliarId.hare) ? 2 : 1;
      turnBonus += m;
      procs.add('Star +$m mult');
    }
    if (stone.kind == StoneKind.gold && side == 0) {
      bonusGold += 1;
      procs.add('+1 gold');
    }
    var extra = 0;
    if (stone.kind == StoneKind.ember &&
        side == 0 &&
        has(FamiliarId.salamander)) {
      extra += 3;
    }
    if (side == 0 && has(FamiliarId.magpie)) {
      if (!procs.contains('Magpie')) procs.add('Magpie');
      extra += 3;
    }
    return extra;
  }

  void _pass(int from) {
    turnsDone[from]++;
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
    storm += rules.stormStep;
    _pass(mover);
    _setBoard();
    ev.add(DuelEvent(EvType.refill, current, snap(),
        text: 'The storm grows: +1 mult for all'
            '${asleep == null ? '' : ' · ${familiarOf(asleep!).name} sleeps'}'));
  }

  void _hit(List<DuelEvent> ev, int side, int chips, int mult) {
    var dmg = chips * mult;
    var note = '';
    if (side == 0) {
      dmg += strikeBonus;
      if (twist(Twist.stoneskin) && dmg <= stoneskinLimit) {
        dmg = 0;
        note = ' · shrugged off';
      }
    } else if (has(FamiliarId.hedgehog)) {
      dmg = max(0, dmg - 2);
    }
    final foe = 1 - side;
    final raw = dmg;
    var warded = false;
    if (side == 1 && openingWard) {
      final floor = (maxHp[0] * openingFloor).ceil();
      if (hp[0] - dmg < floor) {
        dmg = max(0, hp[0] - floor);
        warded = true;
      }
    }
    hp[foe] = max(0, hp[foe] - dmg);
    if (side == 1 && twist(Twist.leech) && dmg > 0) {
      hp[1] = min(maxHp[1], hp[1] + dmg ~/ 2);
      note = '$note · leeches ${dmg ~/ 2}';
    }
    final plus = side == 0 && strikeBonus > 0 ? ' + $strikeBonus' : '';
    ev.add(DuelEvent(EvType.score, side, snap(),
        amount: dmg,
        text: warded
            ? '$chips × $mult = $raw · your ward holds: $dmg$note'
            : '$chips × $mult$plus = $dmg$note'));
    if (hp[foe] == 0) {
      winner = side;
      ev.add(DuelEvent(EvType.win, side, snap()));
    }
  }

  /// Lay out a fresh board and apply everything that happens when one is set.
  void _setBoard() {
    board = Board.fresh(
        stonesPerPit: rules.stonesPerPit,
        rivalExtra: twist(Twist.hoard) ? 1 : 0);
    for (var side = 0; side < 2; side++) {
      final row = board.pits[side];
      for (var n = 0; n < rules.scatter; n++) {
        final from = row[rng.nextInt(row.length)];
        final to = row[rng.nextInt(row.length)];
        if (from.length > 1) to.add(from.removeLast());
      }
      for (var n = 0; n < rules.wild; n++) {
        final roll = rng.nextInt(5);
        _turnStones(
            side,
            1,
            roll < 2
                ? StoneKind.ember
                : roll < 4
                    ? StoneKind.star
                    : StoneKind.gold);
      }
    }
    asleep = null;
    if (twist(Twist.lullaby) && familiars.isNotEmpty) {
      asleep = familiars[rng.nextInt(familiars.length)];
    }
    if (has(FamiliarId.salamander)) _turnStones(0, 6, StoneKind.ember);
    if (has(FamiliarId.hare)) {
      // At the front of the pit beside the store, so sowing it stores it.
      board.pits[0][Board.pitsPerSide - 1]
          .insert(0, const Stone(StoneKind.star, 0));
    }
  }

  /// Turn up to [n] plain stones on [side] into [kind], in random pits.
  void _turnStones(int side, int n, StoneKind kind) {
    for (var k = 0; k < n; k++) {
      final pit = board.pits[side][rng.nextInt(Board.pitsPerSide)];
      final i = pit.indexWhere((s) => s.kind == StoneKind.plain);
      if (i >= 0) pit[i] = Stone(kind, pit[i].tint);
    }
  }
}
