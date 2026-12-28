// The journey trail: it is on the pre-duel card, the marker walks after a
// win and stands still otherwise, and saved runs know where they are.
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/ai.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/game/run_controller.dart';
import 'package:mancala_wizards/game/feel.dart';
import 'package:mancala_wizards/main.dart';
import 'package:mancala_wizards/ui/art.dart';
import 'package:mancala_wizards/ui/journey.dart';
import 'package:mancala_wizards/ui/opening.dart';

Future<void> finish(RunController c, {required bool win}) async {
  c.beginDuel();
  c.duel!.hp[win ? 1 : 0] = 1;
  c.duel!.hp[win ? 0 : 1] = 9999;
  var guard = 0;
  while (c.phase == Phase.duel && guard++ < 500) {
    final legal = [
      for (var i = 0; i < 6; i++)
        if (c.duel!.board.count(0, i) > 0) i
    ];
    // To lose, play badly; to win, play well.
    await c.tapPit(
        0, win ? chooseMove(c.duel!, 3, Random(guard)) : legal.first);
  }
}

void main() {
  setUpAll(() async {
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
  });

  testWidgets('the trail shows on the pre-duel card and walks after a win',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 720); // 640 x 360 dp
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = MemoryStore();
    final c = RunController(rng: Random(2), speed: 0, store: store);
    await tester.pumpWidget(MancalaWizardsApp(c));
    c.newRun();
    c.pickFamiliar(c.picks.first);
    await tester.pump();
    expect(c.phase, Phase.intro);
    expect(find.byType(TrailStrip), findsOneWidget);
    expect(find.text('Russetwood  ·  duel 1 of 9'), findsOneWidget);
    expect(find.text(biomeFlavour[0]), findsOneWidget);
    expect(c.walkFrom, isNull);
    // Standing still: nothing is animating.
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);

    // Third duel won, boon skipped: on to the next land.
    c.run.rivalIndex = 2;
    c.run.openShop();
    c.nextDuel();
    await tester.pump();
    expect(c.walkFrom, 2);
    expect(c.run.act, 1);
    expect(find.text('Lanternmire  ·  duel 4 of 9'), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);

    // The title knows where the saved run stands.
    c.toTitle();
    await tester.pump();
    expect(find.text('Lanternmire  ·  duel 4 of 9'), findsOneWidget);
    c.continueRun();
    await tester.pump();
    expect(c.walkFrom, isNull);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the opening plays, can be skipped, and lands on the title',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(Art.load);
    final rec = _Rec();
    feel.backend = rec;
    addTearDown(() => feel.backend = null);
    final key = GlobalKey();
    Widget app() => RepaintBoundary(
        key: key,
        child: MancalaWizardsApp(RunController(rng: Random(1)),
            key: UniqueKey(), opening: true));

    // Left alone, it runs its length and then shows the title.
    await tester.pumpWidget(app());
    expect(find.byType(OpeningScene), findsOneWidget);
    expect(find.text('Begin a run'), findsNothing);
    var n = 0;
    for (final ms in [1200, 1700, 1400, 1700]) {
      await tester.pump(Duration(milliseconds: ms));
      await shot(tester, key, 'opening_${n++}');
    }
    expect(find.byType(OpeningScene), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump();
    expect(find.byType(OpeningScene), findsNothing);
    expect(find.text('Begin a run'), findsOneWidget);
    expect(rec.played, containsAll(['tap', 'spell', 'extra']));
    expect(tester.hasRunningAnimations, isFalse);
    expect(OpeningScene.length.inSeconds, inInclusiveRange(3, 10));

    // A tap skips straight to the title.
    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('opening')));
    await tester.pump();
    expect(find.text('Begin a run'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small screen: tier switch on the title, defeat with a feather',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 720); // 640 x 360 dp
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(Art.load);
    final c = RunController(
        rng: Random(3),
        speed: 0,
        store: MemoryStore()..meta = '{"unlocked":3,"chosen":3}');
    final key = GlobalKey();
    await tester
        .pumpWidget(RepaintBoundary(key: key, child: MancalaWizardsApp(c)));
    expect(find.text('Errand: The Empty Seat'), findsOneWidget);
    await shot(tester, key, 'small_title_tier');
    await tester.tap(find.byKey(const Key('tier')));
    await tester.pump();
    expect(c.difficulty, firstTier);
    expect(find.text('Errand: The Letter'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The fullest pre-duel card: a new land, a quote and a twist.
    c.newRun();
    c.pickFamiliar(c.picks.first);
    for (final at in [6, 7, 8]) {
      c.run.rivalIndex = at;
      c.notifyListeners();
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      await shot(tester, key, 'small_intro_$at');
      final r = tester.getRect(find.text('Duel!'));
      expect(r.bottom, lessThanOrEqualTo(360), reason: 'stop $at');
    }

    c.newRun();
    c.pickFamiliar(c.picks.first);
    c.beginDuel();
    c.duel!.hp[0] = 1;
    c.duel!.hp[1] = 9999;
    var guard = 0;
    while (c.phase == Phase.duel && guard++ < 500) {
      await c.tapPit(
          0,
          [for (var i = 0; i < 6; i++) i]
              .firstWhere((i) => c.duel!.board.count(0, i) > 0));
    }
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(c.phase, Phase.defeat);
    expect(tester.takeException(), isNull);
    await shot(tester, key, 'small_defeat_feather');
    // Every button is on screen without scrolling.
    for (final f in [find.byKey(const Key('retry')), find.text('New run')]) {
      final r = tester.getRect(f);
      expect(r.bottom, lessThanOrEqualTo(360));
      expect(r.top, greaterThanOrEqualTo(0));
    }
  });

  testWidgets('small screen: the ending names the next errand', (tester) async {
    tester.view.physicalSize = const Size(1280, 720); // 640 x 360 dp
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(Art.load);
    final c = RunController(
        rng: Random(5),
        speed: 0,
        store: MemoryStore()..meta = '{"unlocked":2,"chosen":2}');
    final key = GlobalKey();
    await tester
        .pumpWidget(RepaintBoundary(key: key, child: MancalaWizardsApp(c)));
    expect(find.text(errands[2].tagline), findsOneWidget);
    c.newRun();
    c.pickFamiliar(c.picks.first);
    c.run.rivalIndex = runLength - 1;
    await tester.runAsync(() => finish(c, win: true));
    expect(c.phase, Phase.victory);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
    await shot(tester, key, 'small_victory');
    expect(find.text('Stone returned'), findsOneWidget);
    expect(find.textContaining('The Empty Seat'), findsOneWidget);
    expect(tester.getRect(find.text('New run')).bottom, lessThanOrEqualTo(360));
  });

  testWidgets('small screen: the story lists errands and replays cutscenes',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 720); // 640 x 360 dp
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(Art.load);
    final c = RunController(
        rng: Random(3),
        speed: 0,
        store: MemoryStore()..meta = '{"unlocked":3,"chosen":3}');
    expect(c.finished, 2);
    final key = GlobalKey();
    await tester.pumpWidget(
        RepaintBoundary(key: key, child: MancalaWizardsApp(c, opening: true)));
    // The launch cutscene belongs to the errand in hand.
    expect(tester.widget<OpeningScene>(find.byType(OpeningScene)).scene,
        errands[3].intro);
    await tester.pump(const Duration(seconds: 4));
    await shot(tester, key, 'small_scene');
    await tester.tap(find.byKey(const Key('opening')));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await shot(tester, key, 'small_title_story');

    await tester.tap(find.byKey(const Key('story')));
    await tester.pumpAndSettle();
    expect(find.text('1. The Letter'), findsOneWidget);
    expect(find.text('2. The Wandering Stone'), findsOneWidget);
    expect(find.byKey(const Key('watchEnd2')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shot(tester, key, 'small_story');
    await tester.tap(find.byKey(const Key('watchEnd1')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<OpeningScene>(find.byType(OpeningScene)).scene,
        errands[1].outro);
    await tester.tap(find.byKey(const Key('opening')));
    await tester.pumpAndSettle();
    expect(find.byType(OpeningScene), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('3. The Empty Seat'), findsOneWidget);
    expect(find.byKey(const Key('watchEnd3')), findsNothing);
    expect(find.text('4. ? ? ?'), findsOneWidget);
    await shot(tester, key, 'small_story_2');
    await tester.tap(find.byKey(const Key('storyBack')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('story')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a won journey ends with its cutscene, and the next begins '
      'with one', (tester) async {
    await tester.runAsync(Art.load);
    final c = RunController(rng: Random(5), speed: 0, store: MemoryStore());
    c.newRun();
    c.pickFamiliar(c.picks.first);
    c.run.rivalIndex = runLength - 1;
    await tester.runAsync(() => finish(c, win: true));
    expect(c.phase, Phase.victory);
    expect(c.finished, firstTier);
    c.speed = 1;
    await tester.pumpWidget(MancalaWizardsApp(c));
    expect(tester.widget<OpeningScene>(find.byType(OpeningScene)).scene,
        errands[1].outro);
    await tester.pump(errands[1].outro.length + const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Letter delivered'), findsOneWidget);
    await tester.tap(find.text('New run'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.widget<OpeningScene>(find.byType(OpeningScene)).scene,
        errands[2].intro);
    await tester.tap(find.byKey(const Key('opening')));
    await tester.pumpAndSettle();
    expect(c.phase, Phase.pick);
    expect(c.difficulty, 2);
    expect(tester.takeException(), isNull);
  });
}

class _Rec implements FeelBackend {
  final played = <String>[];
  @override
  void play(String name, double volume) => played.add(name);
  @override
  void buzz(int strength) {}
}

final _outDir = Platform.environment['SHOT_DIR'];

Future<void> shot(WidgetTester tester, GlobalKey key, String name) async {
  if (_outDir == null) return;
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$_outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
