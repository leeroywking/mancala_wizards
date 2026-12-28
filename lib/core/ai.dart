/// Move choice for rivals and for simulated players, at graded skill levels.
///
/// The published Kalah programs mostly score a position by store difference
/// and search with minimax. Here damage is the currency, so a move is worth
/// the health swing it causes, following extra-turn chains to their strike.
library;

import 'dart:math';

import 'board.dart';
import 'duel.dart';

class AiLevel {
  final String name;

  /// Chance of playing a random legal move instead of thinking.
  final double blunder;

  /// Plays only by the on-board hints: take an extra turn if one is ringed,
  /// else a capture, else anything. A model of a casual human.
  final bool hints;

  /// How many extra turns ahead it reads its own chains.
  final int chain;

  /// 1 = its own turn only, 2 = also the reply, 3 = also its answer to that.
  final int plies;

  const AiLevel(this.name, this.blunder,
      {this.hints = false, this.chain = 0, this.plies = 1});
}

const aiLevels = <AiLevel>[
  AiLevel('Fumbler', 0.6, hints: true),
  AiLevel('Casual', 0.2, hints: true),
  AiLevel('Greedy', 0.12, chain: 1),
  AiLevel('Planner', 0.04, chain: 4),
  AiLevel('Wary', 0, chain: 4, plies: 2),
  AiLevel('Master', 0, chain: 4, plies: 3),
];

/// Best health swing for the side to move over its whole turn.
double _turn(DuelState s, int chain, int plies) {
  var best = -1e9;
  for (final m in s.legalMoves()) {
    best = max(best, _move(s, m, chain, plies));
  }
  return best == -1e9 ? 0 : best;
}

double _move(DuelState s, int move, int chain, int plies) {
  final side = s.current, foe = 1 - side;
  final c = s.copy();
  final foeBefore = c.hp[foe], meBefore = c.hp[side];
  c.play(move);
  var v = ((foeBefore - c.hp[foe]) - (meBefore - c.hp[side])).toDouble();
  if (c.winner == side) return v + 1000;
  if (c.winner == foe) return v - 1000;
  if (c.current == side) {
    // Still our turn: the bank has not struck yet.
    v += chain > 0
        ? _turn(c, chain - 1, plies)
        : (c.bank * c.currentMult()).toDouble();
  } else if (plies > 1) {
    v -= 0.8 * _turn(c, min(chain, 3), plies - 1);
  }
  return v;
}

/// How good each legal move looks to a Planner (own turn, chains read out).
/// Used by the simulator to judge whether a turn offered a real choice.
List<double> moveValues(DuelState s) =>
    [for (final m in s.legalMoves()) _move(s, m, 4, 1)];

int _byHints(DuelState s, List<int> moves, Random rng) {
  final extra = <int>[], capture = <int>[];
  for (final m in moves) {
    final ev = s.copy().play(m);
    if (ev.any((e) => e.type == EvType.extraTurn)) {
      extra.add(m);
    } else if (ev.any((e) => e.type == EvType.capture)) {
      capture.add(m);
    }
  }
  // The pit nearest the store first, so earlier extra turns stay available.
  if (extra.isNotEmpty) return extra.last;
  if (capture.isNotEmpty) return capture[rng.nextInt(capture.length)];
  return moves[rng.nextInt(moves.length)];
}

/// Pick a pit for the side to move, playing at [level] (index in [aiLevels]).
int chooseMove(DuelState s, int level, Random rng) {
  final ai = aiLevels[level.clamp(0, aiLevels.length - 1)];
  final moves = s.legalMoves();
  if (rng.nextDouble() < ai.blunder) return moves[rng.nextInt(moves.length)];
  if (ai.hints) return _byHints(s, moves, rng);
  var best = moves.first;
  var bestV = -1e9;
  for (final m in moves) {
    final v = _move(s, m, ai.chain, ai.plies) + rng.nextDouble() * 0.1;
    if (v > bestV) {
      bestV = v;
      best = m;
    }
  }
  return best;
}

/// What the rival is set up to do as the board stands, pit by pit: 1 if
/// sowing it would earn them an extra turn, 2 if it would capture, else 0.
/// The board rings these pits the way it rings the player's own, so the
/// player can see the plan and look for a way to spoil it.
List<int> rivalMarks(DuelState d) {
  if (d.winner != null) return List.filled(Board.pitsPerSide, 0);
  return [
    for (var i = 0; i < Board.pitsPerSide; i++)
      if (d.board.count(1, i) == 0)
        0
      else
        () {
          final c = d.copy()
            ..current = 1
            ..chain = 0
            ..bank = 0
            ..turnBonus = 0;
          final ev = c.play(i);
          if (ev.any((e) => e.type == EvType.capture)) return 2;
          if (ev.any((e) => e.type == EvType.extraTurn)) return 1;
          return 0;
        }()
  ];
}

/// How much of the rival's plan is left standing: captures weigh double.
int _standing(DuelState d) => rivalMarks(d).fold(0, (a, b) => a + b);

/// A strike of this share of full health counts as a big one.
const bigShare = 0.25;

bool bigStrike(DuelState d, int damage) =>
    damage > 0 && damage >= (d.maxHp[0] * bigShare).ceil();

/// Instinct about pile size, before any learning. Moving a big pile feels
/// bold and a small one feels safe; neither is true of the rules.
enum Temper { none, safe, bold }

/// A model of a casual person, for testing what the board teaches. They
/// follow the rings on their own pits (an extra turn, else a capture), slip
/// one move in five, and where the rings leave a choice open their [temper]
/// usually settles it by pile size. If they [heeds] the rings on the
/// rival's pits, then unless their move earns an extra turn they look for
/// the move that leaves the fewest of those rings standing.
class Persona {
  final String name;
  final Temper temper;
  final bool heeds;
  const Persona(this.name, this.temper, this.heeds);

  /// How often the instinct, not chance, settles an open choice.
  static const pull = 0.8;
  static const slip = 0.2;

  int _usual(DuelState d, List<int> moves, Random rng) {
    if (temper == Temper.none) return _byHints(d, moves, rng);
    final extra = <int>[], capture = <int>[];
    for (final m in moves) {
      final ev = d.copy().play(m);
      if (ev.any((e) => e.type == EvType.extraTurn)) {
        extra.add(m);
      } else if (ev.any((e) => e.type == EvType.capture)) {
        capture.add(m);
      }
    }
    if (extra.isNotEmpty) return extra.last;
    final pool = capture.isNotEmpty ? capture : moves;
    if (rng.nextDouble() >= pull) return pool[rng.nextInt(pool.length)];
    int size(int m) => d.board.count(0, m);
    return pool.reduce((a, b) => temper == Temper.safe
        ? (size(a) <= size(b) ? a : b)
        : (size(a) >= size(b) ? a : b));
  }

  int move(DuelState d, Random rng) {
    final moves = d.legalMoves();
    if (rng.nextDouble() < slip) return moves[rng.nextInt(moves.length)];
    final usual = _usual(d, moves, rng);
    if (!heeds || _standing(d) == 0) return usual;
    final left = <int, int>{};
    for (final m in moves) {
      final c = d.copy()..play(m);
      // An extra turn keeps the move: nothing to spoil yet.
      if (m == usual && c.current == 0 && c.winner == null) return usual;
      left[m] = c.winner != null || c.storm != d.storm ? 0 : _standing(c);
    }
    final least = left.values.reduce(min);
    if (left[usual] == least) return usual;
    final best = [
      for (final m in moves)
        if (left[m] == least) m
    ];
    return best[rng.nextInt(best.length)];
  }
}

/// Casual players by instinct, each ignoring and heeding the rival's rings.
const personas = <Persona>[
  Persona('plain, ignores', Temper.none, false),
  Persona('plain, heeds', Temper.none, true),
  Persona('safe, ignores', Temper.safe, false),
  Persona('safe, heeds', Temper.safe, true),
  Persona('bold, ignores', Temper.bold, false),
  Persona('bold, heeds', Temper.bold, true),
];
