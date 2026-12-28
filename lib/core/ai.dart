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

/// The most health the rival could take from the player with the rest of
/// its turn, extra turns included, if it is the rival's move. It stops at
/// a board reset: the next board has not been dealt yet.
int threat(DuelState s, [int depth = 12]) {
  if (s.winner != null || s.current != 1) return 0;
  var best = 0;
  for (final m in s.legalMoves()) {
    final c = s.copy();
    final hp = c.hp[0];
    c.play(m);
    var d = hp - c.hp[0];
    if (c.winner == null && c.current == 1 && c.storm == s.storm && depth > 0) {
      d += threat(c, depth - 1);
    }
    best = max(best, d);
  }
  return best;
}

/// For each of the player's pits, the most health it could cost before
/// the player moves again: anything lost during the move itself (a sweep)
/// plus the hardest the rival could strike back. 0 for an empty pit. This
/// is the number the board shows as a warning.
List<int> warnings(DuelState d) => [
      for (var i = 0; i < Board.pitsPerSide; i++)
        if (d.winner != null || d.current != 0 || d.board.count(0, i) == 0)
          0
        else
          () {
            final c = d.copy();
            final hp = c.hp[0];
            c.play(i);
            final lost = max(0, hp - c.hp[0]);
            return c.storm == d.storm ? lost + threat(c) : lost;
          }()
    ];

/// A warning is shown once the reply could take this share of full health.
const warnShare = 0.25;

/// Whether a reply of [threat] would put the player out of the duel.
bool knocksOut(DuelState d, int threat) => threat > 0 && threat >= d.hp[0];

/// Whether a reply of [threat] is worth a warning: a quarter of full
/// health, or everything the player has left.
bool warned(DuelState d, int threat) =>
    threat > 0 &&
    (threat >= (d.maxHp[0] * warnShare).ceil() || knocksOut(d, threat));

/// Instinct about pile size, before any learning. Moving a big pile feels
/// bold and a small one feels safe; neither is true of the rules.
enum Temper { none, safe, bold }

/// A model of a casual person, for testing what the board teaches. They
/// follow the rings (an extra turn, else a capture), slip one move in five,
/// and where the rings leave a choice open their [temper] usually settles
/// it by pile size. If they [heeds] the warnings, they will not make a
/// warned move while another is on offer: they switch to the smallest
/// warning.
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
    if (!heeds) return usual;
    final w = warnings(d);
    if (!warned(d, w[usual])) return usual;
    return moves.reduce((a, b) => w[a] <= w[b] ? a : b);
  }
}

/// Casual players by instinct, each ignoring and heeding the warnings.
const personas = <Persona>[
  Persona('plain, ignores', Temper.none, false),
  Persona('plain, heeds', Temper.none, true),
  Persona('safe, ignores', Temper.safe, false),
  Persona('safe, heeds', Temper.safe, true),
  Persona('bold, ignores', Temper.bold, false),
  Persona('bold, heeds', Temper.bold, true),
];
