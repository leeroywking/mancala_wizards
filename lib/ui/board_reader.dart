/// The board as a screen reader meets it. The board itself is painted, so
/// nothing in it can be read out; this lays a named, tappable node over
/// each pit and store. A node says only what a sighted player can see.
library;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../core/board.dart';
import '../core/content.dart';
import '../game/run_controller.dart';
import 'duel_game.dart';

/// "5 stones, 1 ember": the count, then any special stones among them.
String stonesSaid(List<Stone> stones) {
  final n = stones.length;
  final parts = ['$n ${n == 1 ? 'stone' : 'stones'}'];
  for (final kind in const [StoneKind.ember, StoneKind.star, StoneKind.gold]) {
    final k = stones.where((s) => s.kind == kind).length;
    if (k > 0) parts.add('$k ${kind.name}');
  }
  return parts.join(', ');
}

const _ringSaid = ['', ' Ringed: extra turn.', ' Ringed: capture.'];

/// What is read out for [side]'s pit [i].
String pitSaid(RunController c, DuelGame game, int side, int i) {
  final b = c.view!.board;
  final who = side == 0
      ? 'Your pit ${i + 1}.'
      : "${c.rival.name}'s pit facing your pit ${Board.pitsPerSide - i}.";
  final rune = side == 0 ? c.duel?.runes[i] : null;
  final chosen = side == 0 && c.chosenPit == i ? ' Chosen.' : '';
  return '$who ${stonesSaid(b.pits[side][i])}.'
      '${rune == null ? '' : ' ${runeOf(rune).name}.'}'
      '${_ringSaid[game.board.ringOn(side, i)]}$chosen';
}

/// What is read out for [side]'s store.
String storeSaid(RunController c, int side) =>
    '${side == 0 ? 'Your store.' : "${c.rival.name}'s store."} '
    '${stonesSaid(c.view!.board.stores[side])}.';

class BoardReader extends StatelessWidget {
  const BoardReader(this.game, this.c, {super.key});
  final DuelGame game;
  final RunController c;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: game.placed, builder: (context, _) => _nodes(context));

  Widget _nodes(BuildContext context) {
    if (c.view == null || !game.isLoaded || !game.board.laidOut) {
      return const SizedBox.shrink();
    }
    final board = game.board;
    final r = board.pitRadius;
    Widget node(Offset at, double rx, double ry, String label,
            {VoidCallback? onTap, int order = 0}) =>
        Positioned(
          left: at.dx - rx,
          top: at.dy - ry,
          width: rx * 2,
          height: ry * 2,
          child: Semantics(
            container: true,
            label: label,
            button: onTap != null ? true : null,
            onTap: onTap,
            sortKey: OrdinalSortKey(order.toDouble()),
            child: const SizedBox.expand(),
          ),
        );
    // Nothing here can be hit, so taps fall through to the board beneath.
    return Stack(
      children: [
        // Read in the order stones travel: your pits left to right, your
        // store, then the rival's pits and store.
        for (var i = 0; i < Board.pitsPerSide; i++)
          node(board.centreOf(Spot(0, i)), r, r, pitSaid(c, game, 0, i),
              onTap: c.canTap(i) ? () => c.tapPit(0, i) : null, order: i),
        node(board.centreOf(Spot.store(0)), board.storeRx, board.storeRy,
            storeSaid(c, 0),
            order: 6),
        for (var i = 0; i < Board.pitsPerSide; i++)
          node(board.centreOf(Spot(1, i)), r, r, pitSaid(c, game, 1, i),
              order: 7 + i),
        node(board.centreOf(Spot.store(1)), board.storeRx, board.storeRy,
            storeSaid(c, 1),
            order: 13),
      ],
    );
  }
}
