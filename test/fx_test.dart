// Effects grow with the size of the moment, and always settle.
// With SHOT_DIR set, frames of the small and big versions are saved there.
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/board.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/core/duel.dart';
import 'package:mancala_wizards/game/run_controller.dart';
import 'package:mancala_wizards/main.dart';
import 'package:mancala_wizards/ui/art.dart';
import 'package:mancala_wizards/ui/duel_game.dart';
import 'package:mancala_wizards/ui/fx/juice.dart';

final outDir = Platform.environment['SHOT_DIR'];

/// What one event put on the board, watched for [watch] ms.
class Seen {
  int particles = 0; // most alive at once
  double shake = 0; // deepest shake pending or under way
  String? caption;
}

void main() {
  test('tiers follow damage and the share of the health bar', () {
    expect(Haul(3).tier, HaulTier.plain);
    expect(Haul(9).tier, HaulTier.fine);
    expect(Haul(12).tier, HaulTier.trove);
    expect(Haul(12).heft, greaterThan(Haul(4).heft));

    // Small change against a boss, a third of an early rival's bar.
    expect(Blow(12, 240).tier, StrikeTier.plain);
    expect(Blow(12, 35).tier, StrikeTier.bold);
    expect(Blow(11, 30).tier, StrikeTier.plain);
    expect(Blow(20, 35).tier, StrikeTier.master);
    expect(Blow(45, 120).tier, StrikeTier.master);
    expect(Blow(45, 270).tier, StrikeTier.bold);
    expect(Blow(3, 30, lethal: true).tier, StrikeTier.finale);
    expect(Blow(0, 30).tier, StrikeTier.plain);
    // The same damage lands harder on a smaller bar.
    expect(Blow(12, 35).power, greaterThan(Blow(12, 240).power));
    expect(Blow(80, 270).power, greaterThan(Blow(20, 270).power));
    expect(multHeat(0), 0);
    expect(multHeat(5), greaterThan(multHeat(2)));
    expect(multHeat(40), 1);
  });

  testWidgets('bigger moments get bigger effects, and all of them settle',
      (tester) async {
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final game = tester
        .widget<GameWidget<DuelGame>>(find.byType(GameWidget<DuelGame>))
        .game!;
    final fx = game.board.fx;
    final d = c.duel!;
    // A rival with a long health bar, so damage can be told from share.
    d.maxHp[1] = 200;
    d.hp[1] = 200;

    Future<void> shot(String name) async {
      if (outDir == null) return;
      await tester.runAsync(() async {
        final rb =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await rb.toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$outDir/fx_$name.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    /// Show [e] the way playback would, watch it for 1.2 s (saving frames
    /// at [shots] ms), then wait for the board to be still again.
    Future<Seen> show(String name, DuelEvent e,
        {List<int> shots = const []}) async {
      final seen = Seen();
      c.view = e.snap;
      c.onEvent!(e);
      for (var ms = 0; ms < 1200; ms += 50) {
        await tester.pump(const Duration(milliseconds: 50));
        seen.particles = max(seen.particles, fx.liveCount);
        seen.shake = max(seen.shake, fx.shakeDepth);
        seen.caption ??= game.board.captionText;
        if (shots.contains(ms + 50)) await shot('${name}_${ms + 50}');
      }
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(fx.liveCount, 0, reason: '$name: particles left over');
      expect(fx.shakeDepth, 0, reason: '$name: still shaking');
      expect(fx.shake, Offset.zero);
      expect(game.board.captionText, isNull, reason: '$name: caption stuck');
      return seen;
    }

    /// The player lands in pit 2 and takes [n] stones in all.
    DuelEvent capture(int n) {
      final b = d.board;
      final spot = const Spot(0, 2);
      b.at(spot)
        ..clear()
        ..add(const Stone(StoneKind.plain, 1));
      b.at(Board.opposite(spot))
        ..clear()
        ..addAll(List.filled(n - 1, const Stone(StoneKind.plain, 1)));
      final loot = [...b.at(Board.opposite(spot)), ...b.at(spot)];
      b.at(spot).clear();
      b.at(Board.opposite(spot)).clear();
      b.stores[0].addAll(loot);
      return DuelEvent(EvType.capture, 0, d.snap(),
          spot: spot, amount: n, text: 'Capture!');
    }

    DuelEvent strike(int chips, int mult,
        {int side = 0, int bonus = 0, String note = ''}) {
      final dmg = chips * mult + bonus, foe = 1 - side;
      d.hp[foe] = max(0, d.hp[foe] - dmg);
      return DuelEvent(EvType.score, side, d.snap(),
          amount: dmg,
          text: '$chips × $mult${bonus > 0 ? ' + $bonus' : ''} = $dmg$note');
    }

    DuelEvent extra(int chain) {
      d.chain = chain;
      final e =
          DuelEvent(EvType.extraTurn, 0, d.snap(), text: 'Extra turn! +1 mult');
      d.chain = 0;
      return e;
    }

    const capShots = [150, 450, 750];
    const hitShots = [250, 450, 600, 800, 1100];

    final smallCap = await show('cap_small', capture(3), shots: capShots);
    final bigCap = await show('cap_big', capture(13), shots: capShots);
    expect(bigCap.particles, greaterThan(smallCap.particles + 10));
    expect(smallCap.shake, 0);
    expect(bigCap.shake, greaterThan(0));
    expect(smallCap.caption, isNull);
    expect(bigCap.caption, HaulTier.trove.caption);

    final turn1 = await show('chain_1', extra(1), shots: [400]);
    final turn4 = await show('chain_4', extra(4), shots: [400]);
    expect(turn4.particles, greaterThan(turn1.particles));
    expect(turn1.caption, isNull);
    expect(turn4.caption, 'Chain of 4!');

    final small = await show('hit_small', strike(3, 2), shots: hitShots);
    final huge = await show('hit_huge', strike(18, 5), shots: hitShots);
    expect(huge.particles, greaterThan(small.particles + 10));
    expect(small.shake, 0);
    expect(huge.shake, greaterThan(3));
    expect(small.caption, isNull);
    expect(huge.caption, StrikeTier.master.caption);

    // A big capture paying straight into a big strike, at playback's pace:
    // the pool of particles is never exhausted and it all still settles.
    final loot = capture(13);
    c.view = loot.snap;
    c.onEvent!(loot);
    var most = 0;
    for (var ms = 0; ms < 850; ms += 50) {
      await tester.pump(const Duration(milliseconds: 50));
      most = max(most, fx.liveCount);
    }
    await shot('run_850');
    final run = await show('run', strike(15, 4), shots: [100, 600, 900]);
    expect(max(most, run.particles), lessThan(240));
    expect(run.caption, isNotNull);

    // The longest sums still fit between the stores.
    d.maxHp[1] = 400;
    d.hp[1] = 400;
    await show('long', strike(18, 12, bonus: 3), shots: [700]);
    await show('long_rival', strike(9, 8, side: 1, note: ' · leeches 36'),
        shots: [700]);
    d.maxHp[1] = 200;
    d.hp[1] = 200;
    d.hp[0] = d.maxHp[0];

    // The rival's big strikes are just as heavy, but nobody cheers.
    final theirs =
        await show('hit_rival', strike(10, 4, side: 1), shots: [600]);
    expect(theirs.shake, greaterThan(small.shake));
    expect(theirs.caption, isNull);

    // The same damage is a bigger event against a short health bar.
    d.maxHp[1] = 36;
    d.hp[1] = 36;
    final third = await show('hit_third', strike(4, 3));
    expect(third.shake, greaterThan(small.shake));
    expect(third.caption, StrikeTier.bold.caption);

    // The strike that ends the duel.
    final last = await show('hit_last', strike(6, 4), shots: hitShots);
    expect(d.hp[1], 0);
    expect(last.caption, StrikeTier.finale.caption);
    expect(last.particles, greaterThan(small.particles + 10));
  });
}
