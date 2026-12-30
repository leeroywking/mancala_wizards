import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/ai.dart';
import '../core/board.dart';
import '../core/content.dart';
import '../core/duel.dart';
import '../core/run.dart';
import 'access.dart';
import 'feel.dart';
import 'tutorial.dart';

enum Phase { title, pick, intro, duel, won, boon, shop, victory, defeat }

/// The opening of a duel, before anyone may move: the stones are shuffled
/// and dealt, then a coin is tossed for who moves first.
enum Opening { deal, toss }

/// Where the run in progress is kept between sessions.
abstract class SaveStore {
  String? read();
  void write(String? data);

  /// What outlives a run: which tiers of rivals have been unlocked.
  String? readMeta();
  void writeMeta(String data);
}

class MemoryStore implements SaveStore {
  String? data, meta;
  @override
  String? read() => data;
  @override
  void write(String? d) => data = d;
  @override
  String? readMeta() => meta;
  @override
  void writeMeta(String d) => meta = d;
}

/// The first journey is against this tier of `difficulties`.
const firstTier = 1;

/// Owns the run and plays duel events back to the screen one at a time.
class RunController extends ChangeNotifier {
  RunController(
      {Random? rng,
      this.speed = 1,
      SaveStore? store,
      this.rules = standardRules})
      : _rng = rng ?? Random(),
        store = store ?? MemoryStore() {
    try {
      final m = jsonDecode(this.store.readMeta() ?? '{}') as Map;
      final top = difficulties.length - 1;
      unlocked = ((m['unlocked'] ?? firstTier) as int).clamp(firstTier, top);
      difficulty = ((m['chosen'] ?? unlocked) as int).clamp(0, unlocked);
      lossStreak = (m['streak'] ?? 0) as int;
      finished =
          ((m['finished'] ?? (unlocked > firstTier ? unlocked - 1 : -1)) as int)
              .clamp(-1, top);
    } catch (_) {
      // Unreadable settings: start from the first journey.
    }
  }

  final Random _rng;
  final SaveStore store;

  /// Rules for new runs. Tests pass plain `Rules()` for a fixed board.
  final Rules rules;

  /// Playback speed multiplier for delays. 0 makes everything instant.
  double speed;

  Phase phase = Phase.title;
  RunState run = RunState();
  DuelState? duel;
  Snapshot? view;
  List<FamiliarId> picks = const [];
  bool busy = false;
  int? targeting; // index into run.spellBook

  /// With "Confirm moves" on: the pit tapped once and waiting for its
  /// second tap. It says nothing about what the move would do.
  int? chosenPit;
  String banner = '';
  int bannerSide = 0;
  int lastReward = 0;

  /// The part of the duel's opening now being shown, if any. The board
  /// watches this and plays the matching animation; nobody can move until
  /// it is null again.
  Opening? opening;

  /// How long each part of the opening is given, in ms at speed 1. A rival
  /// who is always first gets a short announcement instead of a toss.
  static const dealMs = 1250, tossMs = 1500, quickMs = 1000;

  /// Whether the rival moves first by a rule rather than by the coin.
  bool get rivalAlwaysFirst {
    final d = duel;
    return d != null && (d.rules.rivalFirst || d.twist(Twist.quick));
  }

  /// Called for each event as it is shown (floating numbers, sparks).
  void Function(DuelEvent e)? onEvent;

  /// Tutorial state: [lesson] is null outside the tutorial, an index into
  /// `lessons` during the scripted steps, and `lessons.length` in the
  /// practice duel that ends it.
  int? lesson;
  int lessonTap = 0;
  bool lessonDone = false;
  String lessonText = '';
  Rival? _tutor;

  /// The tier of rivals the next run is against (index into
  /// `difficulties`). There is no picker for a new player: runs start at
  /// [firstTier], and winning a run at the highest tier reached unlocks
  /// the next.
  int difficulty = firstTier;

  /// The highest tier a run may be started at.
  int unlocked = firstTier;

  /// Runs lost in a row. After two, a gentler tier is offered.
  int lossStreak = 0;

  /// The stop the player's marker walks from when the next pre-duel card
  /// opens: set on moving on after a win, null otherwise.
  int? walkFrom;

  /// The highest tier whose journey has been finished, or -1 for none.
  int finished = -1;

  /// The tier just unlocked by the run that ended, for the victory screen.
  int? newlyUnlocked;

  /// Whether the title screen offers a choice of tier at all.
  bool get canChooseTier => unlocked > firstTier || lossStreak >= 2;

  /// Step to the next tier on offer, wrapping round.
  void cycleTier() {
    final lowest = lossStreak >= 2 ? 0 : firstTier;
    difficulty = difficulty >= unlocked ? lowest : difficulty + 1;
    _saveMeta();
    notifyListeners();
  }

  void _saveMeta() => store.writeMeta(jsonEncode({
        'unlocked': unlocked,
        'chosen': difficulty,
        'streak': lossStreak,
        'finished': finished
      }));

  bool _lossPending = false;

  /// A lost duel that was not retried is a lost run.
  void _settleLoss() {
    if (_lossPending) _runEnded(false);
  }

  void _runEnded(bool won) {
    _lossPending = false;
    if (won) {
      lossStreak = 0;
      if (run.difficulty > finished) finished = run.difficulty;
      if (run.difficulty == unlocked && unlocked < difficulties.length - 1) {
        newlyUnlocked = ++unlocked;
        difficulty = unlocked;
      }
    } else {
      lossStreak++;
    }
    _saveMeta();
  }

  Rival get rival => _tutor ?? run.rival;
  bool get inTutorial => lesson != null;
  bool get inLesson => lesson != null && lesson! < lessons.length;

  /// The rival's rings stay off in the tutorial until the lesson that
  /// explains them, and are on from then: in the practice duel and after.
  bool get showsRivalRings => !inLesson || lesson! >= ringsLesson;

  bool get playerCanAct =>
      phase == Phase.duel && !busy && duel != null && duel!.current == 0;

  /// Whether tapping [pit] would sow it right now.
  bool canTap(int pit) {
    if (!playerCanAct) return false;
    if (inLesson) {
      return !lessonDone && lessons[lesson!].taps[lessonTap] == pit;
    }
    return duel!.board.count(0, pit) > 0;
  }

  void newRun([int? difficulty]) {
    _settleLoss();
    this.difficulty = difficulty ?? this.difficulty;
    newlyUnlocked = null;
    walkFrom = null;
    lesson = null;
    _tutor = null;
    run = RunState(_rng, this.difficulty, rules);
    picks = run.startingChoices();
    phase = Phase.pick;
    notifyListeners();
  }

  bool get hasSave => store.read() != null;

  /// Where the saved run stands, e.g. "Lanternmire  ·  duel 5 of 9".
  String? get savedCaption {
    final data = store.read();
    if (data == null) return null;
    try {
      final r = (jsonDecode(data) as Map<String, dynamic>)['run'];
      final at = r['rivalIndex'] as int;
      return '${biomeNames[at ~/ duelsPerAct]}  ·  duel ${at + 1} of '
          '$runLength';
    } catch (_) {
      return null;
    }
  }

  void _save() {
    if (inTutorial) return;
    store.write(jsonEncode({
      'phase': switch (phase) {
        Phase.shop => 'shop',
        Phase.boon => 'boon',
        Phase.won => 'won',
        _ => 'intro',
      },
      'run': run.toJson(),
      // A duel in progress is kept move by move, so leaving one and coming
      // back picks it up where it was, not from a fresh deal.
      if (phase == Phase.duel && duel != null) 'duel': duel!.toJson(),
    }));
  }

  /// Pick up the saved run at the last stall, boon or duel start.
  void continueRun() {
    final data = store.read();
    if (data == null) return;
    try {
      final j = jsonDecode(data) as Map<String, dynamic>;
      run = RunState.fromJson(j['run']);
      difficulty = run.difficulty;
      walkFrom = null;
      lesson = null;
      _tutor = null;
      final saved = j['duel'];
      if (saved != null && _resumeDuel(saved as Map<String, dynamic>)) {
        return;
      }
      if (j['phase'] == 'won') {
        // The duel was already won: go on to its boon or the stall.
        afterWin();
        return;
      }
      phase = j['phase'] == 'shop' && run.shop != null
          ? Phase.shop
          : j['phase'] == 'boon' && run.boonOffer != null
              ? Phase.boon
              : Phase.intro;
    } catch (_) {
      // A save from an older version that no longer fits: drop it.
      store.write(null);
    }
    notifyListeners();
  }

  /// Go back into the duel that was being played when the game was left.
  /// False if the saved duel does not fit; the duel then starts afresh.
  bool _resumeDuel(Map<String, dynamic> saved) {
    final DuelState d;
    try {
      d = run.startDuel()..restore(saved);
    } catch (_) {
      return false;
    }
    duel = d;
    view = d.snap();
    targeting = null;
    chosenPit = null;
    opening = null;
    busy = false;
    banner = 'Your move.';
    bannerSide = 0;
    phase = Phase.duel;
    if (d.winner != null) {
      // Left while the last blow was landing: settle it now.
      _afterAction();
    } else if (d.current == 1) {
      banner = '${rival.name} to move.';
      bannerSide = 1;
      notifyListeners();
      _act(() => const []);
    } else {
      notifyListeners();
    }
    return true;
  }

  /// Give up the run in progress and go back to the title.
  void abandon() {
    final midRun = !inTutorial &&
        const [Phase.intro, Phase.duel, Phase.won, Phase.boon, Phase.shop]
            .contains(phase);
    if (midRun) _lossPending = true;
    _settleLoss();
    store.write(null);
    toTitle();
  }

  void startTutorial() {
    run = RunState(_rng, 0);
    _loadLesson(0);
  }

  void nextLesson() => _loadLesson(lesson! + 1);

  void _loadLesson(int i, [String? practiceText]) {
    lesson = i;
    lessonTap = 0;
    lessonDone = false;
    if (i < lessons.length) {
      final l = lessons[i];
      _tutor = tutor;
      duel = DuelState(
          playerHp: playerMaxHp,
          rival: tutor,
          familiars: const [],
          rng: _rng,
          board: Board.fromCounts(l.mine, l.theirs));
      for (final e in l.special.entries) {
        final pit = duel!.board.pits[0][e.key];
        pit[0] = Stone(e.value, pit[0].tint);
      }
      lessonText = l.intro;
      banner = '';
    } else {
      _tutor = practiceTutor;
      duel = DuelState(
          playerHp: playerMaxHp,
          rival: practiceTutor,
          familiars: const [],
          rng: _rng);
      lessonText = '';
      banner = practiceText ?? practiceIntro;
    }
    bannerSide = 0;
    view = duel!.snap();
    targeting = null;
    chosenPit = null;
    busy = false;
    opening = null;
    phase = Phase.duel;
    notifyListeners();
  }

  void pickFamiliar(FamiliarId f) {
    run.familiars.add(f);
    _toIntro();
  }

  void _toIntro() {
    phase = Phase.intro;
    _save();
    notifyListeners();
  }

  /// Leave the intro card and start the duel against the current rival.
  void beginDuel() {
    final d = duel = run.startDuel();
    view = d.snap();
    targeting = null;
    chosenPit = null;
    busy = false;
    opening = null;
    bannerSide = 0;
    phase = Phase.duel;
    _save();
    _boardReady = Completer<void>();
    // The opening shows where the luck came from, so it is only played
    // when there was some: a fixed board with a fixed first mover (as the
    // tests use) starts at once. So does everything at speed 0.
    final dealt = d.rules.scatter > 0 || d.rules.wild > 0;
    if (speed > 0 && (dealt || d.rules.coinFlip)) {
      busy = true;
      banner = '';
      _open(d, dealt, d.rules.coinFlip);
    } else {
      _firstMove(d);
    }
    notifyListeners();
  }

  /// Say who moves first and, if it is the rival, let them.
  void _firstMove(DuelState d) {
    if (d.current == 1) {
      banner = '${rival.name} moves first.';
      bannerSide = 1;
      _act(() => const []);
    } else {
      banner = 'You move first. Tap one of your pits.';
      bannerSide = 0;
    }
  }

  Completer<void>? _boardReady;

  /// Called by the board once it is loaded and drawing.
  void boardReady() {
    final r = _boardReady;
    if (r != null && !r.isCompleted) r.complete();
  }

  /// Play the opening, then hand over to whoever moves first. [busy] is
  /// set throughout, so taps and spells are ignored.
  Future<void> _open(DuelState d, bool dealt, bool tossed) async {
    // Wait for the board to be on screen, so a slow start does not eat
    // into the deal. Not for long: the duel must start regardless.
    await Future.any([_boardReady!.future, _wait(2500)]);
    if (!_live(d)) return;
    if (dealt) {
      opening = Opening.deal;
      banner = 'The stones are shuffled and dealt…';
      await _wait(dealMs);
      if (!_live(d)) return;
    }
    if (tossed) {
      opening = Opening.toss;
      banner = rivalAlwaysFirst ? '${rival.name} is always first.' : '';
      bannerSide = 1;
      notifyListeners();
      await _wait(rivalAlwaysFirst ? quickMs : tossMs);
      if (!_live(d)) return;
    }
    opening = null;
    busy = false;
    _firstMove(d);
    notifyListeners();
  }

  void selectSpell(int index) {
    if (!playerCanAct) return;
    final spell = spellOf(run.spellBook[index]);
    if (targeting == index) {
      if (spell.needsPit) {
        targeting = null;
        chosenPit = null;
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
    if (!canTap(pit)) return;
    if (access.confirmMoves && chosenPit != pit) {
      chosenPit = pit;
      banner = 'Pit ${pit + 1} chosen. Tap it again to sow.';
      bannerSide = 0;
      notifyListeners();
      return;
    }
    chosenPit = null;
    if (inLesson) {
      // Scripted step: show the sow, then explain it. The rival never moves.
      final l = lessons[lesson!];
      busy = true;
      await _show(d.play(pit));
      if (!_live(d)) return;
      busy = false;
      lessonText = l.after[lessonTap];
      lessonTap++;
      lessonDone = lessonTap == l.taps.length;
      notifyListeners();
      return;
    }
    await _act(() => d.play(pit));
  }

  Future<void> _cast(int index, int? pit) async {
    final id = run.spellBook.removeAt(index);
    targeting = null;
    chosenPit = null;
    await _act(() => duel!.cast(id, pit));
  }

  /// Show the player's action, then let the rival answer until it is the
  /// player's turn again or the duel is over.
  Future<void> _act(List<DuelEvent> Function() action) async {
    final d = duel!;
    busy = true;
    _extras = _taken = 0;
    // The move is saved as soon as it is made, before it is shown.
    final mine = action();
    if (!inTutorial) _save();
    await _show(mine);
    while (_live(d) && d.winner == null && d.current == 1) {
      await _wait(500);
      if (!_live(d)) return;
      final theirs = d.play(chooseMove(d, rival.level, _rng));
      if (!inTutorial) _save();
      _extras += theirs.where((e) => e.type == EvType.extraTurn).length;
      for (final e in theirs.where((e) => e.type == EvType.capture)) {
        _taken += e.amount;
      }
      await _show(theirs);
      if (d.current == 0) _extras = _taken = 0;
    }
    if (!_live(d)) return;
    _afterAction();
  }

  /// What the rival's turn has been made of so far, to explain a big hit.
  int _extras = 0, _taken = 0;

  /// A rival strike of a quarter of the player's health or more is told as
  /// what caused it, so it reads as something that could have been stopped.
  String _strikeBanner(DuelEvent e) {
    final d = duel;
    final plain = '${rival.name} strikes: ${e.text}';
    if (d == null || e.text.contains('ward') || !bigStrike(d, e.amount)) {
      return plain;
    }
    final why = [
      if (_extras > 0) '$_extras extra turn${_extras == 1 ? '' : 's'}',
      if (_taken > 0) 'a capture of $_taken',
    ];
    if (why.isEmpty) return plain;
    return '${rival.name} strikes for ${e.amount}: ${why.join(' and ')}';
  }

  /// Whether [d] is still the duel on screen. The player can leave through
  /// the menu while a turn is playing back; that playback must then stop.
  bool _live(DuelState d) => identical(d, duel) && phase == Phase.duel;

  void _afterAction() {
    final d = duel!;
    busy = false;
    if (inTutorial && d.winner == 0) {
      phase = Phase.won;
    } else if (inTutorial && d.winner == 1) {
      _loadLesson(lessons.length, 'So close. Let us try that again.');
      return;
    } else if (d.winner == 0) {
      lastReward = run.finishDuel(d);
      phase = run.lastRival ? Phase.victory : Phase.won;
      if (run.lastRival) {
        store.write(null);
        _runEnded(true);
      } else {
        _save();
      }
    } else if (d.winner == 1) {
      phase = Phase.defeat;
      // With a feather left the run is not lost yet: that is settled when
      // the player retries or walks away.
      if (run.feathers == 0) {
        store.write(null);
        _runEnded(false);
      } else {
        _lossPending = true;
      }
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
    final d = duel;
    for (final e in events) {
      if (d == null || !_live(d)) return;
      view = e.snap;
      if (e.text.isNotEmpty) {
        banner = e.type != EvType.score
            ? e.text
            : e.side == 0
                ? 'You strike: ${e.text}'
                : _strikeBanner(e);
        bannerSide = e.side;
      }
      notifyListeners();
      onEvent?.call(e);
      await _wait(_delays[e.type]!);
    }
  }

  /// How long a pause of [ms] lasts at the controller's speed and the
  /// player's chosen pace. Speed 0 means no waiting at all.
  int waitFor(int ms) => speed == 0 ? 0 : (ms / (speed * access.pace)).round();

  Future<void> _wait(int ms) => speed == 0
      ? Future<void>.value()
      : Future<void>.delayed(Duration(milliseconds: waitFor(ms)));

  /// After a won duel: a boon first if a boss just fell, else the stall.
  void afterWin() {
    if (run.boonOffer != null) {
      phase = Phase.boon;
      _save();
      notifyListeners();
    } else {
      toShop();
    }
  }

  void takeBoon(BoonId b) {
    run.takeBoon(b);
    feel.play('boon');
    toShop();
  }

  void toShop() {
    run.openShop();
    phase = Phase.shop;
    _save();
    notifyListeners();
  }

  void shopAction(void Function(RunState r) f) {
    final before = run.gold;
    f(run);
    if (run.gold != before) feel.play('coin');
    _save();
    notifyListeners();
  }

  void nextDuel() {
    walkFrom = run.rivalIndex;
    run.rivalIndex++;
    run.shop = null;
    _toIntro();
  }

  /// Burn a Phoenix Feather after a defeat and fight the same rival again.
  void retryDuel() {
    if (!run.useFeather()) return;
    _lossPending = false;
    walkFrom = null;
    _toIntro();
  }

  void toTitle() {
    lesson = null;
    _tutor = null;
    duel = null;
    view = null;
    busy = false;
    opening = null;
    targeting = null;
    chosenPit = null;
    phase = Phase.title;
    notifyListeners();
  }
}
