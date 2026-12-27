// Saves a frame of the move hints (plain, extra turn, capture) to SHOT_DIR.
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/game/run_controller.dart';
import 'package:mancala_wizards/main.dart';
import 'package:mancala_wizards/ui/art.dart';

void main() {
  testWidgets('hint rings frame', (tester) async {
    final outDir = Platform.environment['SHOT_DIR'];
    tester.view.physicalSize = const Size(1640, 760);
    tester.view.devicePixelRatio = 2;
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
    final c = RunController(rng: Random(4), speed: 0, rules: const Rules());
    final key = GlobalKey();
    await tester
        .pumpWidget(RepaintBoundary(key: key, child: MancalaWizardsApp(c)));
    c.newRun();
    c.pickFamiliar(c.picks.first);
    c.beginDuel();
    final b = c.duel!.board;
    // Pit 1 (4 stones) now ends in the emptied pit 5: a capture.
    b.pits[0][0].addAll(b.pits[0][5]);
    b.pits[0][5].clear();
    c.view = c.duel!.snap();
    await tester.pump();
    for (final ms in [100, 400, 700, 1000, 1300]) {
      await tester.pump(const Duration(milliseconds: 300));
      if (outDir == null) continue;
      await tester.runAsync(() async {
        final rb =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await rb.toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$outDir/hint_$ms.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
    expect(c.duel!.current, 0);
  });
}
