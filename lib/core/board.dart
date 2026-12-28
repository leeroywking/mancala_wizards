/// Pure rules data: the board and its stones. No Flutter imports in lib/core.
library;

/// Plain stones are 1 chip. Embers are 3. A star adds +1 mult for the turn
/// to whoever stores it. A gold stone pays the player 1 gold when stored.
enum StoneKind { plain, ember, star, gold }

/// A stone. [tint] is cosmetic only (which wash of paint it is drawn with).
class Stone {
  final StoneKind kind;
  final int tint;
  const Stone(this.kind, this.tint);

  int get chips => kind == StoneKind.ember ? 3 : 1;
}

/// A place a stone can rest: a pit (0..5) or a side's store (pit == storePit).
class Spot {
  static const storePit = -1;
  final int side;
  final int pit;
  const Spot(this.side, this.pit);
  const Spot.store(this.side) : pit = storePit;
  bool get isStore => pit == storePit;

  @override
  bool operator ==(Object other) =>
      other is Spot && other.side == side && other.pit == pit;
  @override
  int get hashCode => side * 31 + pit;
  @override
  String toString() => isStore ? 'store$side' : 'pit$side.$pit';
}

/// Kalah-style board. Side 0 is the player, side 1 the rival.
/// Pits are indexed in sowing order, so pit 5 is the one next to that
/// side's store, and pit i faces the other side's pit (5 - i).
class Board {
  static const pitsPerSide = 6;

  final List<List<List<Stone>>> pits;
  final List<List<Stone>> stores;

  Board._(this.pits, this.stores);

  /// [rivalExtra] adds stones to every pit on the rival's side.
  factory Board.fresh({int stonesPerPit = 4, int rivalExtra = 0}) {
    var t = 0;
    return Board._(
      List.generate(
        2,
        (side) => List.generate(
          pitsPerSide,
          (_) => List.generate(stonesPerPit + (side == 1 ? rivalExtra : 0),
              (_) => Stone(StoneKind.plain, t++ % 5)),
        ),
      ),
      [<Stone>[], <Stone>[]],
    );
  }

  /// Build a board from stone counts, for tests.
  factory Board.fromCounts(List<int> mine, List<int> theirs) {
    List<List<Stone>> row(List<int> c) => [
          for (final n in c)
            List.generate(n, (i) => Stone(StoneKind.plain, i % 5))
        ];
    return Board._([row(mine), row(theirs)], [<Stone>[], <Stone>[]]);
  }

  /// Each stone as one number, for saving a duel in progress.
  Map<String, dynamic> toJson() {
    List<int> enc(List<Stone> l) =>
        [for (final s in l) s.kind.index * 8 + s.tint];
    return {
      'pits': [
        for (final side in pits) [for (final p in side) enc(p)]
      ],
      'stores': [for (final s in stores) enc(s)],
    };
  }

  factory Board.fromJson(Map<String, dynamic> j) {
    List<Stone> dec(dynamic l) => [
          for (final n in l as List)
            Stone(StoneKind.values[(n as int) ~/ 8], n % 8)
        ];
    final pits = [
      for (final side in j['pits'] as List)
        [for (final p in side as List) dec(p)]
    ];
    final stores = [for (final s in j['stores'] as List) dec(s)];
    if (pits.length != 2 ||
        stores.length != 2 ||
        pits.any((side) => side.length != pitsPerSide)) {
      throw const FormatException('not a board');
    }
    return Board._(pits, stores);
  }

  Board copy() => Board._(
        [
          for (final side in pits) [for (final p in side) List.of(p)]
        ],
        [for (final s in stores) List.of(s)],
      );

  List<Stone> at(Spot s) => s.isStore ? stores[s.side] : pits[s.side][s.pit];

  int count(int side, int pit) => pits[side][pit].length;

  bool sideEmpty(int side) => pits[side].every((p) => p.isEmpty);

  int stonesOnSide(int side) => pits[side].fold(0, (a, p) => a + p.length);

  /// The next spot counter-clockwise, skipping the store of [mover]'s rival.
  Spot next(Spot s, int mover) {
    if (s.isStore) return Spot(1 - s.side, 0);
    if (s.pit < pitsPerSide - 1) return Spot(s.side, s.pit + 1);
    return s.side == mover ? Spot.store(s.side) : Spot(1 - s.side, 0);
  }

  static Spot opposite(Spot s) => Spot(1 - s.side, pitsPerSide - 1 - s.pit);
}
