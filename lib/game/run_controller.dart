import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/ai.dart';
import '../core/content.dart';
import '../core/duel.dart';
import '../core/run.dart';

enum Phase { title, pick, duel, won, shop, victory, defeat }

/// Owns the run and plays duel events back to the screen one at a time.
class RunController extends ChangeNotifier {
  RunController({Random? rng, this.speed = 1}) : _rng = rng ?? Random();

  final Random _rng;

  /// Playback speed multiplier for delays. 0 makes everything instant.
  double speed;

  Phase phase = Phase.title;
  RunState run = RunState();
  DuelState? duel;
  Snapshot? view;
  List<FamiliarId> picks = const [];
  bool busy = false;
  int? targeting; // index into run.spellBook
  String banner = '';
  int bannerSide = 0;
  int lastReward = 0;

  /// Called for each event as it is shown (floating numbers, sparks).
  void Function(DuelEvent e)? onEvent;

  bool get playerCanAct =>
      phase == Phase.duel && !busy && duel != null && duel!.current == 0;

  void newRun() {
    run = RunState(_rng);
    picks = run.startingChoices();
    phase = Phase.pick;
    notifyListeners();
  }

  void pickFamiliar(FamiliarId f) {
    run.familiars.add(f);
    _beginDuel();
  }

  void _beginDuel() {
    duel = run.startDuel();
    view = duel!.snap();
    targeting = null;
    busy = false;
    banner = 'Your move. Tap one of your pits.';
    bannerSide = 0;
    phase = Phase.duel;
    notifyListeners();
  }

  void selectSpell(int index) {
    if (!playerCanAct) return;
    final spell = spellOf(run.spellBook[index]);
    if (targeting == index) {
      if (spell.needsPit) {
        targeting = null;
        banner = 'Your move.';
        notifyListeners();
      } else {
        _cast(index, null);
      }
      return;
    }
    targeting = index;
    banner = spell.needsPit
        ? '${spell.name}: ${spell.text} Tap a pit, or the spell to cancel.'
        : '${spell.name}: ${spell.text} Tap again to cast.';
    bannerSide = 0;
    notifyListeners();
  }

  Future<void> tapPit(int side, int pit) async {
    if (!playerCanAct || side != 0) return;
    final d = duel!;
    if (targeting != null) {
      final id = run.spellBook[targeting!];
      if (spellOf(id).needsPit && d.canCast(id, pit)) {
        await _cast(targeting!, pit);
      }
      return;
    }
    if (d.board.count(0, pit) == 0) return;
    await _act(() => d.play(pit));
  }

  Future<void> _cast(int index, int? pit) async {
    final id = run.spellBook.removeAt(index);
    targeting = null;
    await _act(() => duel!.cast(id, pit));
  }

  /// Show the player's action, then let the rival answer until it is the
  /// player's turn again or the duel is over.
  Future<void> _act(List<DuelEvent> Function() action) async {
    final d = duel!;
    busy = true;
    await _show(action());
    while (d.winner == null && d.current == 1) {
      await _wait(500);
      await _show(d.play(chooseMove(d, run.rival.cunning, _rng)));
    }
    _afterAction();
  }

  void _afterAction() {
    final d = duel!;
    busy = false;
    if (d.winner == 0) {
      lastReward = run.reward(d);
      run.gold += lastReward;
      phase = run.lastRival ? Phase.victory : Phase.won;
    } else if (d.winner == 1) {
      phase = Phase.defeat;
    } else if (banner.isEmpty || bannerSide == 1) {
      banner = 'Your move.';
      bannerSide = 0;
    }
    notifyListeners();
  }

  static const _delays = {
    EvType.pickup: 200,
    EvType.drop: 120,
    EvType.capture: 500,
    EvType.tally: 350,
    EvType.score: 900,
    EvType.extraTurn: 450,
    EvType.turn: 120,
    EvType.sweep: 900,
    EvType.refill: 900,
    EvType.spell: 500,
    EvType.win: 800,
  };

  Future<void> _show(List<DuelEvent> events) async {
    for (final e in events) {
      view = e.snap;
      if (e.text.isNotEmpty) {
        banner = e.type == EvType.score
            ? '${e.side == 0 ? 'You strike' : '${run.rival.name} strikes'}: '
                '${e.text}'
            : e.text;
        bannerSide = e.side;
      }
      notifyListeners();
      onEvent?.call(e);
      await _wait(_delays[e.type]!);
    }
  }

  Future<void> _wait(int ms) => speed == 0
      ? Future<void>.value()
      : Future<void>.delayed(Duration(milliseconds: (ms / speed).round()));

  void toShop() {
    run.openShop();
    phase = Phase.shop;
    notifyListeners();
  }

  void shopAction(void Function(RunState r) f) {
    f(run);
    notifyListeners();
  }

  void nextDuel() {
    run.rivalIndex++;
    run.shop = null;
    _beginDuel();
  }

  void toTitle() {
    phase = Phase.title;
    notifyListeners();
  }
}
