// Plays a whole run through the real widgets and saves screenshots.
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
import 'package:mancala_wizards/game/tutorial.dart';
import 'package:mancala_wizards/main.dart';
import 'package:mancala_wizards/ui/art.dart';
import 'package:shared_preferences/shared_preferences.dart';

final outDir = Platform.environment['SHOT_DIR'];

Future<void> shot(WidgetTester tester, GlobalKey? key, String name) async {
  if (outDir == null) return;
  await tester.runAsync(() async {
    final b = (key == null
        ? tester.renderObject(find.byKey(const ValueKey('root')))
        : key.currentContext!.findRenderObject()!) as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('full run through the UI', (tester) async {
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
    tester.view.physicalSize = const Size(1640, 760);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(Art.load);

    final c = RunController(rng: Random(4));
    final key = GlobalKey();
    await tester
        .pumpWidget(RepaintBoundary(key: key, child: MancalaWizardsApp(c)));
    await shot(tester, key, '1_title');

    // No difficulty picker for a new player: the run just begins.
    expect(find.byKey(const Key('tier')), findsNothing);
    expect(c.difficulty, firstTier);
    c.difficulty = 0; // a gentle tier, so the scripted player gets through
    await tester.tap(find.text('Begin a run'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.difficulty, 0);
    expect(c.run.rival.level, difficulties[0].levels[0]);
    await shot(tester, key, '2_pick');
    await tester.tap(find.text('Choose').first);
    await tester.pump();
    expect(c.phase, Phase.intro);
    expect(c.hasSave, isTrue);
    await shot(tester, key, '3_intro');
    await tester.tap(find.text('Duel!'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.phase, Phase.duel);
    await shot(tester, key, '3_duel_start');

    c.speed = 4;
    var shots = 0;
    c.run.gold = 30; // enough to exercise the shop
    c.run.spellBook.addAll([SpellId.kindle, SpellId.mend]);
    var guard = 0;
    while (c.phase != Phase.victory && c.phase != Phase.defeat) {
      expect(++guard < 9000, isTrue);
      if (c.phase == Phase.defeat && c.run.feathers == 0) break;
      switch (c.phase) {
        case Phase.duel:
          if (c.playerCanAct) {
            final move = chooseMove(c.duel!, 4, Random(guard));
            c.tapPit(0, move);
          }
          await tester.pump(const Duration(milliseconds: 60));
          if (guard % 40 == 20 && shots < 4) {
            await shot(tester, key, '4_duel_mid_${shots++}');
          }
        case Phase.won:
          await tester.pump(const Duration(milliseconds: 300));
          await shot(tester, key, '5_won_${c.run.rivalIndex}');
          await tester.tap(find.text(
              c.run.boonOffer != null ? 'Claim a boon' : 'Visit the stall'));
          await tester.pump();
        case Phase.boon:
          expect(tester.takeException(), isNull);
          await shot(tester, key, '5_boon_${c.run.rivalIndex}');
          await tester.tap(find.text('Take').first);
          await tester.pump();
          expect(c.run.boonsTaken.length, c.run.act + 1);
        case Phase.intro:
          expect(tester.takeException(), isNull);
          await shot(tester, key, '3_intro_${c.run.rivalIndex}');
          await tester.tap(find.text('Duel!'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
        case Phase.defeat:
          await shot(tester, key, '8_defeat_${c.run.rivalIndex}');
          await tester.tap(find.byKey(const Key('retry')));
          await tester.pump();
        case Phase.shop:
          await shot(tester, key, '6_shop_${c.run.rivalIndex}');
          c.shopAction((r) {
            r.buyFamiliar(0);
            r.buySpell(0);
            r.buyRune(2);
            r.buyTonic();
          });
          await tester.pump();
          await shot(tester, key, '7_shop_bought_${c.run.rivalIndex}');
          await tester.tap(find.text('To the duel'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
        default:
          fail('unexpected phase ${c.phase}');
      }
    }
    await tester.pump(const Duration(seconds: 2));
    await shot(tester, key, '8_end');
    // ignore: avoid_print
    print('run ended in ${c.phase} at duel ${c.run.rivalIndex + 1}');
  });

  testWidgets('tutorial: every lesson, then the practice duel', (tester) async {
    tester.view.physicalSize = const Size(1280, 720); // 640 x 360 dp
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(Art.load);
    final c = RunController(rng: Random(3), speed: 0);
    await tester.pumpWidget(RepaintBoundary(
        key: const ValueKey('root'), child: MancalaWizardsApp(c)));
    await tester.tap(find.text('Tutorial'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    Future<void> tapPit(int i, double top) async {
      final h = 360.0 - top - 64;
      const bodyW = 640.0 - 12, storeW = bodyW * 0.125;
      const colW = (bodyW - 2 * storeW) / 6;
      await tester.tapAt(
          Offset(6 + storeW + colW * (i + 0.5), top + 4 + (h - 8) * 0.71));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
    }

    String said() =>
        tester.widget<Text>(find.byKey(const Key('lessonText'))).data!;

    for (var i = 0; i < lessons.length; i++) {
      expect(c.lesson, i);
      expect(said(), lessons[i].intro);
      expect(tester.takeException(), isNull);
      await shot(tester, null, 'tut_${i}_a');
      // A pit that is not the taught one does nothing.
      final wrong = (lessons[i].taps.first + 1) % 6;
      final before = c.duel!.board.count(0, wrong);
      await tapPit(wrong, 92);
      expect(c.duel!.board.count(0, wrong), before);
      for (var t = 0; t < lessons[i].taps.length; t++) {
        expect(find.text('Next'), findsNothing);
        await tapPit(lessons[i].taps[t], 92);
        expect(said(), lessons[i].after[t]);
      }
      expect(tester.takeException(), isNull);
      await shot(tester, null, 'tut_${i}_b');
      // What the teacher says must match what the rules did.
      final d = c.duel!;
      switch (i) {
        case 0:
          expect(d.hp[1], 100);
          expect(d.board.stores[0].length, 0);
        case 1:
          expect(d.hp[1], 100 - 4);
        case 2:
          expect(d.hp[1], 100 - 7);
        case 3:
          expect(d.hp[1], 100 - 24);
        case 4:
          expect(d.hp[1], 100 - 1);
          expect(rivalMarks(d), everyElement(0));
        case 5:
          expect(d.hp[1], 100 - 2);
          expect(d.hp[0], playerMaxHp - 5);
          expect(d.storm, 1);
      }
      await tester
          .tap(find.text(i == lessons.length - 1 ? 'Practice' : 'Next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Practice duel: a real, short duel against the teacher.
    expect(c.inLesson, false);
    expect(c.inTutorial, true);
    expect(c.rival.hp, 30);
    expect(tester.takeException(), isNull);
    await shot(tester, null, 'tut_practice');
    var guard = 0;
    while (c.phase == Phase.duel && guard++ < 400) {
      await c.tapPit(0, chooseMove(c.duel!, 3, Random(guard)));
      await tester.pump();
    }
    expect(c.phase, Phase.won);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await shot(tester, null, 'tut_done');
    await tester.tap(find.text('Begin a run'));
    await tester.pump();
    expect(c.phase, Phase.pick);
    expect(c.inTutorial, false);
    expect(c.difficulty, firstTier);
  });

  testWidgets('tapping a pit on the board sows it', (tester) async {
    tester.view.physicalSize = const Size(1640, 760);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final c = RunController(rng: Random(4), speed: 0, rules: const Rules());
    await tester.pumpWidget(MancalaWizardsApp(c));
    c.newRun();
    c.pickFamiliar(c.picks.first);
    c.beginDuel();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Board area is between the 54px top bar and 60px bottom bar.
    // Third player pit: column 2 of 6, bottom row.
    const w = 820.0, h = 380.0 - 60 - 64;
    final bodyW = w - 12, storeW = bodyW * 0.125;
    final colW = (bodyW - 2 * storeW) / 6;
    final x = 6 + storeW + colW * 2.5;
    final y = 60 + 4 + (h - 8) * 0.71;
    await tester.tapAt(Offset(x, y));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(c.duel!.board.count(0, 2), 0);
    expect(c.duel!.bank, 1);
    expect(c.duel!.chain, 1);
  });

  testWidgets('small screen, full bars, spells cast through the UI',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 720); // 640 x 360 dp
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(Art.load);
    final c = RunController(rng: Random(9), speed: 0, rules: const Rules());
    await tester.pumpWidget(RepaintBoundary(
        key: const ValueKey('root'), child: MancalaWizardsApp(c)));
    c.newRun();
    c.run.familiars.addAll([FamiliarId.owl, FamiliarId.toad, FamiliarId.fox]);
    c.run.spellBook.addAll([SpellId.kindle, SpellId.mend, SpellId.gust]);
    c.pickFamiliar(FamiliarId.moth);
    c.beginDuel();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);

    // Mend: tap to select, tap again to cast.
    c.duel!.hp[0] = 20;
    await tester.tap(find.text('Mend'));
    await tester.pump();
    expect(c.targeting, 1);
    await tester.tap(find.text('Mend'));
    await tester.pump();
    expect(c.duel!.hp[0], 32);
    expect(c.run.spellBook, [SpellId.kindle, SpellId.gust]);

    // Kindle: select, then tap the first player pit on the board.
    await tester.tap(find.text('Kindle'));
    await tester.pump();
    const w = 640.0, h = 360.0 - 60 - 64;
    final bodyW = w - 12, storeW = bodyW * 0.125;
    final colW = (bodyW - 2 * storeW) / 6;
    await tester
        .tapAt(Offset(6 + storeW + colW * 0.5, 60 + 4 + (h - 8) * 0.71));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(c.duel!.board.count(0, 0), 6);
    expect(c.run.spellBook, [SpellId.gust]);
    expect(c.duel!.current, 0);

    // Rules dialog fits and scrolls on a small screen.
    c.toTitle();
    await tester.pump();
    await tester.tap(find.text('Rules'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.text('Close'), findsOneWidget);
    expect(tester.getRect(find.text('Close')).bottom, lessThan(360));
    await shot(tester, null, '9_rules_small');
    await tester.tap(find.text('Close'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // The final boss, with two twists, on the small screen: intro then duel.
    c.newRun(3);
    c.run.familiars.addAll([
      FamiliarId.owl,
      FamiliarId.toad,
      FamiliarId.fox,
      FamiliarId.hare,
      FamiliarId.bat
    ]);
    c.run.boonsTaken.addAll([BoonId.perch, BoonId.perch, BoonId.feather]);
    c.run.spellBook.addAll([SpellId.kindle, SpellId.mend, SpellId.gust]);
    c.run.rivalIndex = runLength - 1;
    c.pickFamiliar(FamiliarId.moth);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('The final duel'), findsOneWidget);
    expect(find.textContaining('Tempest', findRichText: true), findsOneWidget);
    expect(find.textContaining('Fury', findRichText: true), findsOneWidget);
    await shot(tester, null, '9_intro_boss_small');
    await tester.tap(find.text('Duel!'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.text('Tempest · Fury'), findsOneWidget);
    await shot(tester, null, '9_duel_boss_small');

    // Menu: save and quit, continue, then give up.
    await tester.tap(find.byKey(const Key('menu')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await shot(tester, null, '9_menu_small');
    await tester.tap(find.byKey(const Key('saveQuit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.phase, Phase.title);
    expect(tester.takeException(), isNull);
    await shot(tester, null, '9_title_continue_small');
    await tester.tap(find.text('Continue your run'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // Back in the same duel, not at a fresh deal.
    expect(c.phase, Phase.duel);
    expect(tester.takeException(), isNull);
    expect(c.run.rivalIndex, runLength - 1);
    expect(c.run.familiars.length, 6);
    await tester.tap(find.byKey(const Key('menu')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('giveUp')));
    await tester.pump();
    expect(c.phase, Phase.duel); // asks first
    expect(find.text('Really give up? Tap again'), findsOneWidget);
    await tester.tap(find.byKey(const Key('giveUp')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.phase, Phase.title);
    expect(c.hasSave, isFalse);
    expect(find.text('Continue your run'), findsNothing);

    // Boon choice at this size.
    c.newRun(1);
    c.run.familiars.add(FamiliarId.owl);
    c.run.rivalIndex = 2;
    c.run.boonOffer = [BoonId.vigor, BoonId.focus, BoonId.feather];
    c.afterWin();
    await tester.pump();
    expect(c.phase, Phase.boon);
    expect(tester.takeException(), isNull);
    await shot(tester, null, '9_boon_small');
    await tester.tap(find.text('Take').first);
    await tester.pump();
    expect(c.phase, Phase.shop);
    expect(c.run.maxHp, playerMaxHp + vigorHp);

    // Buy a rune through the shop: tap its price, then pit 4.
    c.run.gold = 20;
    c.toShop();
    await tester.pump();
    final rune = c.run.shop!.runeOffer!;
    await tester.tap(find.text(runeOf(rune).name));
    await tester.pump();
    await tester.tap(find
        .ancestor(
            of: find.text(runeOf(rune).name),
            matching: find.byWidgetPredicate(
                (w) => w.runtimeType.toString() == '_OfferCard'))
        .first);
    await tester.pump();
    await tester.tap(find.descendant(
        of: find.ancestor(
            of: find.text(runeOf(rune).name),
            matching: find.byWidgetPredicate(
                (w) => w.runtimeType.toString() == '_OfferCard')),
        matching: find.text('${runeOf(rune).price}g')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('carve3')));
    await tester.pump();
    expect(c.run.runes[3], rune);
    expect(tester.takeException(), isNull);
    await shot(tester, null, '9_shop_small');

    // Shop and pick screens at this size too.
    c.run.gold = 20;
    c.toShop();
    await tester.pump();
    expect(tester.takeException(), isNull);
    c.newRun();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('quitting while a turn plays back leaves the run intact',
      (tester) async {
    tester.view.physicalSize = const Size(1640, 760);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final c = RunController(rng: Random(4), speed: 1, rules: const Rules());
    await tester.pumpWidget(MancalaWizardsApp(c));
    c.newRun();
    c.pickFamiliar(c.picks.first);
    c.beginDuel();
    await tester.pump();
    final saved = c.store.read();
    c.duel!.hp[0] = 1; // the rival's answer would finish the player
    c.tapPit(0, 0);
    await tester.pump(const Duration(milliseconds: 150));
    expect(c.busy, isTrue);
    c.toTitle();
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    expect(c.phase, Phase.title);
    expect(tester.takeException(), isNull);
    // The move that was made is kept: coming back does not undo it or
    // deal a fresh board, and the rival still gets their answer.
    expect(c.store.read(), isNot(saved));
    final back = RunController(
        rng: Random(4), speed: 0, rules: const Rules(), store: c.store);
    back.continueRun();
    await tester.pump();
    expect(back.duel, isNotNull);
    expect(back.duel!.hp[0], lessThanOrEqualTo(1));
    expect(back.phase, anyOf(Phase.duel, Phase.defeat));

    // Same in the tutorial's practice duel.
    c.startTutorial();
    for (var i = 0; i < lessons.length; i++) {
      c.nextLesson();
    }
    await tester.pump();
    c.tapPit(0, 0);
    await tester.pump(const Duration(milliseconds: 150));
    c.toTitle();
    await tester.pump(const Duration(seconds: 6));
    expect(c.phase, Phase.title);
    expect(c.inTutorial, isFalse);
  });

  testWidgets('a won duel is saved and resumes at its reward', (tester) async {
    final c = RunController(rng: Random(4), speed: 0, rules: const Rules());
    c.newRun(1);
    c.pickFamiliar(c.picks.first);
    c.run.rivalIndex = 2; // a boss
    c.beginDuel();
    c.duel!.hp[1] = 1;
    var guard = 0;
    while (c.phase == Phase.duel && guard++ < 200) {
      await c.tapPit(0, c.duel!.legalMoves().last);
    }
    expect(c.phase, Phase.won);
    final gold = c.run.gold;
    expect(gold, greaterThan(0));
    c.toTitle();
    expect(c.hasSave, isTrue);
    c.continueRun();
    expect(c.phase, Phase.boon);
    expect(c.run.gold, gold);
    expect(c.run.rivalIndex, 2);
  });

  test('the preferences store keeps and clears a save', () async {
    SharedPreferences.setMockInitialValues({});
    final store = PrefsStore(await SharedPreferences.getInstance());
    expect(store.read(), isNull);
    final c = RunController(rng: Random(1), store: store);
    c.newRun(2);
    c.pickFamiliar(c.picks.first);
    expect(store.read(), isNotNull);
    final again = RunController(store: store)..continueRun();
    expect(again.phase, Phase.intro);
    expect(again.run.toJson(), c.run.toJson());
    again.abandon();
    expect(store.read(), isNull);
    store.write('not json');
    RunController(store: store).continueRun(); // a bad save is dropped
    expect(store.read(), isNull);
  });
}
