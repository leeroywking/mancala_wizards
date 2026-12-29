// Films the gameplay trailer by playing the real game frame by frame.
//
//   TRAILER_DIR=/some/dir flutter test tools/trailer/film_test.dart
//   python tools/trailer/score.py /some/dir
//
// Writes picture.mp4 (no sound) and sounds.log (frame, name, volume) into
// TRAILER_DIR; score.py lays the game's own sounds and a music bed under
// the picture. Without TRAILER_DIR the test does nothing.
//
// Every shot is the shipped screens under standard rules. The moves come
// from a careful simulated player (see scout_test.dart for how the seeds
// were found); taps go through the same hit-testing a finger does.
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/ai.dart';
import 'package:mancala_wizards/core/board.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/core/duel.dart';
import 'package:mancala_wizards/game/feel.dart';
import 'package:mancala_wizards/game/run_controller.dart';
import 'package:mancala_wizards/main.dart';
import 'package:mancala_wizards/ui/art.dart';
import 'package:mancala_wizards/ui/duel_game.dart';
import 'package:mancala_wizards/ui/watercolor.dart';
import 'package:mancala_wizards/ui/widgets.dart';

import 'pilot.dart';

const fps = 60;
const width = 1920, height = 1080;
const ratio = 2.25; // 853 x 480 logical, a phone held sideways

/// The run that is filmed, and the one borrowed for the rings shot.
const heroSeed = 262, ringSeed = 244, ringTaps = 7, ringMove = 4;

class Recorder implements FeelBackend {
  int frame = 0;
  bool mute = true;
  final log = <String>[];
  @override
  void play(String name, double volume) {
    if (!mute) log.add('$frame $name $volume');
  }

  @override
  void buzz(int strength) {}
}

/// What is laid over the game: a paper card with a line of text, a mark
/// where a finger touches, and a line along the bottom of the last shot.
class Lay extends ChangeNotifier {
  double card = 1, textA = 0, footA = 0, tapT = 1;
  String text = '', foot = '';
  Offset tap = Offset.zero;
  RunController? game;
  void bump() => notifyListeners();
}

class Stage extends StatelessWidget {
  const Stage(this.lay, {super.key});
  final Lay lay;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: ListenableBuilder(
          listenable: lay,
          builder: (context, _) => Stack(
            fit: StackFit.expand,
            children: [
              if (lay.game != null)
                MancalaWizardsApp(lay.game!, key: ObjectKey(lay.game)),
              if (lay.footA > 0)
                Align(
                  alignment: const Alignment(0, 0.9),
                  child: Opacity(
                    opacity: lay.footA,
                    child: Text(lay.foot, style: ink(26, title: true)),
                  ),
                ),
              if (lay.tapT < 1)
                Positioned(
                  left: lay.tap.dx - 40,
                  top: lay.tap.dy - 40,
                  width: 80,
                  height: 80,
                  child: IgnorePointer(
                      child: CustomPaint(painter: _Touch(lay.tapT))),
                ),
              if (lay.card > 0)
                IgnorePointer(
                  child: Opacity(
                    opacity: lay.card,
                    child: Paper(
                      child: Center(
                        child: Opacity(
                          opacity: lay.textA,
                          child: Text(lay.text,
                              textAlign: TextAlign.center,
                              style: ink(40, title: true)),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _Touch extends CustomPainter {
  _Touch(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final a = (1 - t).clamp(0.0, 1.0);
    final r = 12 + 22 * Curves.easeOut.transform(t);
    canvas.drawCircle(
        c, r, Paint()..color = Colors.white.withValues(alpha: 0.35 * a));
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Pal.ink.withValues(alpha: 0.55 * a));
  }

  @override
  bool shouldRepaint(_Touch old) => old.t != t;
}

void main() {
  final out = Platform.environment['TRAILER_DIR'];

  testWidgets('film the trailer', (tester) async {
    if (out == null) return;
    tester.view.physicalSize = Size(width.toDouble(), height.toDouble());
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    for (final f in {
      'IMFeENrm28P': 'Fell',
      'IMFeENit28P': 'Fell',
      'PatrickHand-Regular': 'Hand'
    }.entries) {
      final data = File('assets/fonts/${f.key}.ttf').readAsBytesSync();
      await (FontLoader(f.value)
            ..addFont(Future.value(ByteData.view(data.buffer))))
          .load();
    }
    await tester.runAsync(Art.load);

    final rec = Recorder();
    feel.backend = rec;
    final lay = Lay();
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: Stage(lay)));

    late final Process ffmpeg;
    await tester.runAsync(() async {
      ffmpeg = await Process.start('ffmpeg', [
        '-y', '-loglevel', 'error',
        '-f', 'rawvideo', '-pix_fmt', 'rgba', //
        '-s', '${width}x$height', '-r', '$fps', '-i', '-',
        '-c:v', 'libx264', '-preset', 'slow', '-crf', '15',
        '-pix_fmt', 'yuv420p', '$out/picture.mp4',
      ]);
      ffmpeg.stderr.listen(stderr.add);
      ffmpeg.stdout.drain<void>();
    });

    const dt = Duration(microseconds: 1000000 ~/ fps);
    final marks = <String>[];
    void mark(String name) => marks.add('${rec.frame} $name');

    /// One frame of film.
    Future<void> shoot() async {
      if (lay.tapT < 1) lay.tapT += 1 / (0.45 * fps);
      lay.bump();
      await tester.pump(dt);
      await tester.runAsync(() async {
        final rb =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await rb.toImage(pixelRatio: ratio);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
        img.dispose();
        ffmpeg.stdin.add(bytes!.buffer.asUint8List());
        await ffmpeg.stdin.flush();
      });
      rec.frame++;
    }

    Future<void> roll(double seconds) async {
      for (var i = 0; i < (seconds * fps).round(); i++) {
        await shoot();
      }
    }

    /// Film until [done], for at most [limit] seconds.
    Future<void> rollUntil(bool Function() done, {double limit = 30}) async {
      for (var i = 0; i < limit * fps && !done(); i++) {
        await shoot();
      }
      expect(done(), true, reason: 'the shot never got there');
    }

    /// Move a value of the overlay from where it is to [to] over [seconds].
    Future<void> ease(double Function() get, void Function(double) set,
        double to, double seconds) async {
      final from = get(), n = (seconds * fps).round();
      for (var i = 1; i <= n; i++) {
        set(from + (to - from) * Curves.easeInOut.transform(i / n));
        await shoot();
      }
    }

    Future<void> cardIn([double s = 0.35]) =>
        ease(() => lay.card, (v) => lay.card = v, 1, s);
    Future<void> cardOut([double s = 0.4]) async {
      rec.mute = false;
      await ease(() => lay.card, (v) => lay.card = v, 0, s);
      lay.textA = 0;
    }

    /// Show [text] on the card, which must already be up.
    Future<void> say(String text, double hold) async {
      if (lay.textA > 0) {
        await ease(() => lay.textA, (v) => lay.textA = v, 0, 0.2);
      }
      lay.text = text;
      await ease(() => lay.textA, (v) => lay.textA = v, 1, 0.25);
      await roll(hold);
    }

    /// Work done out of sight: nothing is filmed, nothing is heard.
    Future<void> offstage(RunController c, Future<void> Function() work) async {
      rec.mute = true;
      c.speed = 0;
      await work();
      for (var i = 0; i < 45; i++) {
        await tester.pump(dt);
      }
      c.speed = 1;
    }

    Future<void> touch(Offset at) async {
      lay
        ..tap = at
        ..tapT = 0;
      await roll(0.12);
      await tester.tapAt(at);
    }

    Future<void> touchPit(int pit) async {
      final f = find.byType(GameWidget<DuelGame>);
      final board = tester.widget<GameWidget<DuelGame>>(f).game!.board;
      await touch(tester.getTopLeft(f) +
          board.position.toOffset() +
          board.centreOf(Spot(0, pit)));
    }

    Future<void> touchLabel(Finder f) => touch(tester.getCenter(f));

    /// Play the careful player's whole turn on screen.
    Future<void> playTurn(RunController c, Random brain,
        {List<int>? expected}) async {
      final d = c.duel!, turn = d.turnsDone[0];
      final played = <int>[];
      while (c.phase == Phase.duel &&
          c.playerCanAct &&
          d.turnsDone[0] == turn &&
          d.winner == null) {
        final m = chooseMove(d, 4, brain);
        played.add(m);
        await roll(0.2);
        await touchPit(m);
        await rollUntil(() => c.playerCanAct || c.phase != Phase.duel);
      }
      if (expected != null) expect(played, expected);
    }

    /// Play on out of sight until [stop] says the next thing is worth
    /// filming. Must make exactly the choices scout_test.dart makes.
    Future<void> playOn(
        RunController c, Random brain, bool Function() stop) async {
      for (var guard = 0; guard < 5000 && !stop(); guard++) {
        switch (c.phase) {
          case Phase.intro:
            c.beginDuel();
            await tester.pump(dt);
          case Phase.duel:
            if (c.playerCanAct) {
              await c.tapPit(0, chooseMove(c.duel!, 4, brain));
            } else {
              await tester.pump(dt);
            }
          case Phase.won:
            c.afterWin();
          case Phase.boon || Phase.shop:
            pilotBetween(c);
          default:
            fail('the filmed run ended early, in ${c.phase}');
        }
      }
      expect(stop(), true);
    }

    // 1. Two lines on paper, with the first duel being dealt behind them.
    final a = RunController(rng: Random(heroSeed), speed: 1);
    final brainA = Random(heroSeed);
    a.newRun();
    a.pickFamiliar(a.picks.first);
    lay.game = a;
    await tester.pump(dt);
    mark('open');
    a.beginDuel(); // dealt and tossed for behind the card
    await say('Most folk play mancala.', 1.3);
    await say('Wizards play it differently.', 1.3);
    await cardOut();
    mark('hero');
    await rollUntil(() => a.playerCanAct);
    await roll(0.5);
    await playTurn(a, brainA, expected: [4, 2, 3, 4, 1]);
    expect(a.phase, Phase.won);
    await roll(1.5);

    // 2. The rival's rings, from another run: one move clears both.
    await cardIn();
    final b = RunController(rng: Random(ringSeed), speed: 0);
    final brainB = Random(ringSeed);
    b.newRun();
    b.pickFamiliar(b.picks.first);
    await offstage(b, () async {
      b.beginDuel();
      for (var n = 0; n < ringTaps;) {
        if (b.playerCanAct) {
          await b.tapPit(0, chooseMove(b.duel!, 4, brainB));
          n++;
        } else {
          await tester.pump(dt);
        }
      }
      lay.game = b;
    });
    expect(rivalMarks(b.duel!), [0, 0, 0, 0, 2, 1]);
    await say('Read your rival\u2019s rings, and spoil the plan.', 1.2);
    await cardOut();
    mark('rings');
    await roll(1.5);
    await touchPit(ringMove);
    await rollUntil(() => b.view!.current == 1 || b.playerCanAct);
    await roll(0.5);

    // 3. The stall, two duels in.
    await cardIn();
    lay.game = a;
    await offstage(a,
        () => playOn(a, brainA, () => a.phase == Phase.shop && a.run.rivalIndex == 1));
    await say('Gather charms, runes and familiars.', 1.1);
    await cardOut();
    mark('stall');
    await roll(0.8);
    final price = RegExp(r'^\d+g$');
    final buttons = find.byWidgetPredicate(
        (w) => w is InkButton && price.hasMatch(w.label),
        description: 'price buttons');
    for (var i = 0; i < 3; i++) {
      final shop = a.run.shop!;
      if (i >= shop.familiarOffers.length || !a.run.canBuyFamiliar(i)) continue;
      final before =
          shop.familiarOffers.take(i).where((f) => f != null).length;
      await touchLabel(buttons.at(before));
      await roll(0.6);
    }
    for (var i = 0; i < 3; i++) {
      final shop = a.run.shop!;
      if (i >= shop.spellOffers.length || !a.run.canBuySpell(i)) continue;
      final before =
          shop.familiarOffers.where((f) => f != null).length +
              (shop.runeOffer == null ? 0 : 1) +
              shop.spellOffers.take(i).where((s) => s != null).length;
      await touchLabel(buttons.at(before));
      await roll(0.6);
    }
    await roll(0.4);

    // 4. The road: the marker walks on to the first land's boss.
    await cardIn();
    await say('Cross three lands. Meet their wizards.', 1.1);
    a.nextDuel();
    rec.mute = true;
    await tester.pump(dt);
    await cardOut();
    mark('road');
    expect(a.run.rival.boss, true);
    await roll(2.5);

    // 5. The last duel of the journey, and the biggest spell of the run.
    await cardIn();
    await offstage(
        a,
        () => playOn(
            a,
            brainA,
            () =>
                a.phase == Phase.duel &&
                a.run.rivalIndex == runLength - 1 &&
                a.playerCanAct &&
                a.duel!.turnsDone[0] == 1));
    int? won;
    final inner = a.onEvent;
    a.onEvent = (e) {
      if (e.type == EvType.win) won = rec.frame;
      inner?.call(e);
    };
    await say('Then cast something enormous.', 1.0);
    await cardOut();
    mark('finale');
    await roll(0.6);
    final d = a.duel!, foe = d.hp[1];
    final turn = d.turnsDone[0];
    while (a.playerCanAct && d.turnsDone[0] == turn && d.winner == null) {
      await roll(0.2);
      await touchPit(chooseMove(d, 4, brainA));
      await rollUntil(() => a.playerCanAct || won != null);
    }
    expect(d.winner, 0);
    expect(foe - d.hp[1], greaterThan(200));
    await roll(0.25);

    // 6. The title, with one line under it.
    await cardIn(0.5);
    rec.mute = true;
    for (var i = 0; i < 90; i++) {
      await tester.pump(dt);
    }
    lay
      ..game = RunController(rng: Random(1), speed: 1)
      ..text = ''
      ..foot = 'Free.  No ads.  Plays offline.';
    await tester.pump(dt);
    mark('title');
    await ease(() => lay.card, (v) => lay.card = v, 0, 0.6);
    await roll(0.2);
    await ease(() => lay.footA, (v) => lay.footA = v, 1, 0.5);
    await roll(2.4);
    await ease(() => lay.card, (v) => lay.card = v, 1, 0.6);
    await roll(0.2);
    mark('end');

    await tester.runAsync(() async {
      await ffmpeg.stdin.close();
      expect(await ffmpeg.exitCode, 0);
    });
    File('$out/sounds.log').writeAsStringSync('${rec.log.join('\n')}\n');
    File('$out/marks.log').writeAsStringSync('${marks.join('\n')}\n');

    // Let the game's own timers run out before the test ends.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  }, timeout: const Timeout(Duration(minutes: 40)));
}
