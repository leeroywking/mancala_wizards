// The journey trail: it is on the pre-duel card, the marker walks after a
// win and stands still otherwise, and saved runs know where they are.
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/game/run_controller.dart';
import 'package:mancala_wizards/main.dart';
import 'package:mancala_wizards/ui/journey.dart';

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
}
