/// Move choice for rivals and for simulated players, at graded skill levels.
///
/// The published Kalah programs mostly score a position by store difference
/// and search with minimax. Here damage is the currency, so a move is worth
/// the health swing it causes, following extra-turn chains to their strike.
library;

import 'dart:math';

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
