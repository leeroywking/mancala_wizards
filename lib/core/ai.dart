/// Rival move choice. Works on copies of the duel, so it sees your familiars.
library;

import 'dart:math';

import 'duel.dart';

/// Best total damage swing [side] can get from this position, following
/// its own extra-turn chains. With [wary], subtracts the foe's best reply.
double _best(DuelState s, int side, int depth, bool wary) {
  var best = -1e9;
  for (final m in s.legalMoves()) {
    best = max(best, _value(s, m, side, depth, wary));
  }
  return best == -1e9 ? 0 : best;
}

double _value(DuelState s, int move, int side, int depth, bool wary) {
  final c = s.copy();
  final foe = 1 - side;
  final before = c.hp[foe];
  c.play(move);
  var v = (before - c.hp[foe]).toDouble();
  if (c.winner == side) return v + 1000;
  if (c.current == side) {
    v += 0.5 + (depth > 0 ? _best(c, side, depth - 1, wary) : 0);
  } else if (wary) {
    v -= 0.8 * _best(c, foe, 2, false);
  }
  return v;
}

/// Pick a pit for the side to move. [cunning] 0 blunders half the time.
int chooseMove(DuelState s, int cunning, Random rng) {
  final moves = s.legalMoves();
  if (cunning == 0 && rng.nextBool()) return moves[rng.nextInt(moves.length)];
  final side = s.current;
  var best = moves.first;
  var bestV = -1e9;
  for (final m in moves) {
    final v = _value(s, m, side, 3, cunning >= 2) + rng.nextDouble() * 0.1;
    if (v > bestV) {
      bestV = v;
      best = m;
    }
  }
  return best;
}
