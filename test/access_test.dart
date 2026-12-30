// The accessibility behaviour set out in docs/accessibility.md.
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/board.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/game/access.dart';
import 'package:mancala_wizards/game/run_controller.dart';
import 'package:mancala_wizards/main.dart';
import 'package:mancala_wizards/ui/art.dart';
import 'package:mancala_wizards/ui/board_reader.dart';
import 'package:mancala_wizards/ui/duel_game.dart';
import 'package:mancala_wizards/ui/fx/juice.dart';
import 'package:mancala_wizards/ui/fx/spell_fx.dart';
import 'package:mancala_wizards/ui/widgets.dart';

final outDir = Platform.environment['SHOT_DIR'];

Future<void> loadFonts() async {
  for (final f in {
    'IMFeENrm28P': 'Fell',
    'IMFeENit28P': 'Fell',
    'PatrickHand-Regular': 'Hand',
    'AtkinsonHyperlegible-Regular': 'Plain',
    'AtkinsonHyperlegible-Italic': 'Plain',
  }.entries) {
    final data = File('assets/fonts/${f.key}.ttf').readAsBytesSync();
    await (FontLoader(f.value)
          ..addFont(Future.value(ByteData.view(data.buffer))))
        .load();
  }
}

/// Starts the app on a phone of [size] dp with the device's text at
/// [text], and hands back the controller.
Future<RunController> start(WidgetTester tester,
    {Size size = const Size(800, 360),
    double text = 1,
    bool still = false,
    int seed = 4}) async {
  await loadFonts();
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  if (still) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
  }
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  addTearDown(access.reset);
  await tester.runAsync(Art.load);
  final c = RunController(rng: Random(seed), speed: 0);
  await tester.pumpWidget(RepaintBoundary(
      key: const ValueKey('root'), child: MancalaWizardsApp(c)));
  return c;
}

Future<void> finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

Future<void> shot(WidgetTester tester, String name) async {
  if (outDir == null) return;
  await tester.runAsync(() async {
    final b = tester.renderObject(find.byKey(const ValueKey('root')))
        as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1.5);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

bool _inView(Element e, Rect r) {
  var seen = true;
  e.visitAncestorElements((a) {
    if (a.widget is Scrollable) {
      final box = a.renderObject! as RenderBox;
      final view = MatrixUtils.transformRect(
          box.getTransformTo(null), Offset.zero & box.size);
      if (!view.inflate(0.5).contains(r.topLeft) ||
          !view.inflate(0.5).contains(r.bottomRight)) {
        seen = false;
      }
    }
    return seen;
  });
  return seen;
}

bool _scrolls(Element e) {
  var inside = false;
  e.visitAncestorElements((a) {
    if (a.widget is Scrollable) inside = true;
    return !inside;
  });
  return inside;
}

/// Everything wrong with the screen now showing, as readable lines.
List<String> faults(WidgetTester tester, Size screen) {
  final out = <String>[];
  Object? e;
  while ((e = tester.takeException()) != null) {
    out.add('layout error: ${e.toString().split('\n').first}');
  }
  final area = Offset.zero & screen;
  // What a screen reader is told is a button, by name.
  final announced = <String>{};
  void walk(SemanticsNode n) {
    if (n.hasFlag(ui.SemanticsFlag.isButton)) announced.add(n.label);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(RendererBinding
      .instance.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
  final buttons = <(String, Rect, bool)>[];
  final spoken = <String>{};
  for (final el in find.byType(InkButton).evaluate()) {
    final b = el.widget as InkButton;
    // Buttons under an open dialog cannot be reached, so they do not count.
    if (ModalRoute.of(el)?.isCurrent == false) continue;
    final box = el.renderObject! as RenderBox;
    final r = MatrixUtils.transformRect(
        box.getTransformTo(null), Offset.zero & box.size);
    final scrolls = _scrolls(el);
    // Scrolled out of sight for now: reachable, but not on screen to judge.
    if (scrolls && !_inView(el, r)) continue;
    if (r.height < 48 - 0.01 || r.width < 48 - 0.01) {
      out.add('"${b.label}" is ${r.width.round()} x ${r.height.round()}');
    }
    if (!scrolls &&
        (r.left < -0.5 ||
            r.top < -0.5 ||
            r.right > area.right + 0.5 ||
            r.bottom > area.bottom + 0.5)) {
      out.add('"${b.label}" is off the screen at $r');
    }
    if (b.onTap != null && !spoken.add(b.says ?? b.label)) {
      out.add('two buttons are both called "${b.says ?? b.label}"');
    }
    if (!announced.contains(b.says ?? b.label)) {
      out.add('"${b.label}" is not announced as a button');
    }
    buttons.add((b.label, r, scrolls));
  }
  for (var i = 0; i < buttons.length; i++) {
    for (var j = i + 1; j < buttons.length; j++) {
      final a = buttons[i].$2, b = buttons[j].$2;
      final dx = max(a.left, b.left) - min(a.right, b.right);
      final dy = max(a.top, b.top) - min(a.bottom, b.bottom);
      if (max(dx, dy) < 8 - 0.01) {
        out.add('"${buttons[i].$1}" and "${buttons[j].$1}" are '
            '${max(dx, dy).toStringAsFixed(1)} dp apart');
      }
    }
  }
  for (final el in find.byType(RichText).evaluate()) {
    final p = el.renderObject! as RenderParagraph;
    final text = p.text.toPlainText();
    if (text.trim().isEmpty || !p.hasSize) continue;
    final short = text.length > 30 ? '${text.substring(0, 30)}…' : text;
    if (p.didExceedMaxLines) out.add('"$short" is cut off at its last line');
    final needs = p.getMaxIntrinsicHeight(p.size.width);
    if (needs > p.size.height + 1) {
      out.add('"$short" needs ${needs.round()} dp of height and has '
          '${p.size.height.round()}');
    }
    // Text that runs out past the edge of its card is clipped there.
    WashCard? card;
    RenderBox? cardBox;
    el.visitAncestorElements((a) {
      if (a.widget is WashCard) {
        card = a.widget as WashCard;
        cardBox = a.renderObject as RenderBox?;
      }
      return card == null;
    });
    if (cardBox != null && !_scrolls(el)) {
      final at = MatrixUtils.transformRect(
          p.getTransformTo(null), Offset.zero & p.size);
      final within = MatrixUtils.transformRect(
          cardBox!.getTransformTo(null), Offset.zero & cardBox!.size);
      if (at.left < within.left - 1 || at.right > within.right + 1) {
        out.add('"$short" runs past the edge of its card');
      }
    }
    for (final w in RegExp(r"[A-Za-z']{4,}").allMatches(text)) {
      final boxes = p.getBoxesForSelection(
          TextSelection(baseOffset: w.start, extentOffset: w.end));
      if (boxes.map((b) => b.top.round()).toSet().length > 1) {
        out.add('"${w[0]}" is broken across two lines');
      }
    }
  }
  for (final el in find.byType(FittedBox).evaluate()) {
    final box = el.renderObject! as RenderBox;
    RenderBox? child;
    box.visitChildren((c) => child = c as RenderBox);
    final c = child;
    if (c == null || c.size.isEmpty || box.size.isEmpty) continue;
    final k =
        min(box.size.width / c.size.width, box.size.height / c.size.height);
    if (k < 0.85) {
      final words = <String>[];
      void gather(Element e) {
        if (e.widget case final Text t) words.add(t.data ?? '');
        e.visitChildren(gather);
      }

      el.visitChildren(gather);
      if (words.isNotEmpty) {
        out.add('"${words.first}" is shrunk to ${(k * 100).round()}%');
      }
    }
  }
  return out;
}

void main() {
  test('options survive being saved and restored', () {
    addTearDown(access.reset);
    Map<String, Object?>? saved;
    access.onChange = (j) => saved = j;
    access
      ..largeText = true
      ..plainFont = true
      ..confirmMoves = true
      ..speed = 2
      ..reduceMotion = true;
    final again = Access()..restore(saved);
    expect(again.largeText, isTrue);
    expect(again.plainFont, isTrue);
    expect(again.confirmMoves, isTrue);
    expect(again.pace, 1.6);
    expect(again.still, isTrue);
    expect(Access().textFactor, 1);
    expect((Access()..restore({'speed': 99, 'reduceMotion': 'yes'})).pace, 1.6);
  });

  test('text follows the device up to 130 percent and no further', () {
    addTearDown(access.reset);
    access.systemText = 0.85;
    expect(access.textFactor, 1);
    access.systemText = 1.15;
    expect(access.textFactor, 1.15);
    access.systemText = 2;
    expect(access.textFactor, Access.maxText);
    access.systemText = 1;
    access.largeText = true;
    expect(access.textFactor, Access.maxText);
  });

  for (final size in const [Size(640, 360), Size(800, 360)]) {
    for (final text in const [1.0, 1.3, 2.0]) {
      for (final plainFont in const [false, true]) {
        final tag =
            '${size.width.round()}_${text}_${plainFont ? 'plain' : 'story'}';
        testWidgets('every screen holds together: $tag', (tester) async {
          final sem = tester.ensureSemantics();
          final c = await start(tester, size: size, text: text);
          access.plainFont = plainFont;
          await tester.pump();
          final all = <String>[];
          Future<void> look(String name) async {
            await tester.pump(const Duration(milliseconds: 300));
            // One more frame: a dialog joins the screen reader's tree only
            // once its opening animation has been seen to finish.
            await tester.pump(const Duration(milliseconds: 300));
            await shot(tester, '${tag}_$name');
            all.addAll(faults(tester, size).map((f) => '$name: $f'));
          }

          await look('title');
          await tester.ensureVisible(find.byKey(const Key('options')));
          await tester.pump();
          await tester.tap(find.byKey(const Key('options')));
          await look('options');
          await tester.tap(find.text('Close'));
          await tester.pump(const Duration(milliseconds: 300));

          await tester.ensureVisible(find.text('Rules'));
          await tester.pump();
          await tester.tap(find.text('Rules'));
          await look('rules');
          await tester.tap(find.text('Close'));
          await tester.pump(const Duration(milliseconds: 300));

          await tester.ensureVisible(find.byKey(const Key('story')));
          await tester.pump();
          await tester.tap(find.byKey(const Key('story')));
          await look('story');
          await tester.tap(find.text('Back'));
          await tester.pump(const Duration(milliseconds: 300));

          c.startTutorial();
          await look('lesson');
          c.toTitle();
          await tester.pump();

          c.newRun(0);
          await look('pick');
          await tester.tap(find.text('Choose').first);
          await look('intro');
          c.beginDuel();
          await look('duel');
          await tester.tap(find.byKey(const Key('menu')));
          await look('menu');
          await tester.tap(find.text('Back to the game'));
          await tester.pump();

          c.newRun(1);
          c.run.familiars.add(FamiliarId.owl);
          c.run.rivalIndex = 2;
          c.run.boonOffer = [BoonId.vigor, BoonId.focus, BoonId.feather];
          c.afterWin();
          await look('boon');
          await tester.tap(find.text('Take').first);
          c.run.gold = 30;
          await look('stall');

          final sell = find.bySemanticsLabel(RegExp('sell it'));
          await tester.ensureVisible(sell.first);
          await tester.pump();
          await tester.tap(sell.first);
          await look('sell');
          await tester.tap(find.text('Close'));
          await tester.pump(const Duration(milliseconds: 300));

          final rune = find.byWidgetPredicate((w) =>
              w is InkButton &&
              w.says ==
                  'Buy ${runeOf(c.run.shop!.runeOffer!).name}, '
                      '${runeOf(c.run.shop!.runeOffer!).price} gold');
          await tester.ensureVisible(rune);
          await tester.pump();
          await tester.tap(rune);
          await look('carve');
          await tester.tap(find.byKey(const ValueKey('carve0')));
          await tester.pump(const Duration(milliseconds: 300));

          for (final end in [Phase.defeat, Phase.victory]) {
            c.phase = end;
            // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
            c.notifyListeners();
            await look(end.name);
          }

          expect(all, isEmpty, reason: all.join('\n'));
          sem.dispose();
          await finish(tester);
        });
      }
    }
  }

  test('with motion reduced the board does not shake or flicker', () {
    addTearDown(access.reset);
    SpellFx heavyStrike() => SpellFx()
      ..resize(800, 240, const Rect.fromLTWH(6, 4, 788, 232))
      ..strike(const Offset(700, 120), 0, Blow(60, 80, lethal: true))
      ..stormGrows();

    final lively = heavyStrike();
    expect(lively.shakeDepth, greaterThan(0));
    expect(lively.flickering, isTrue);

    access.reduceMotion = true;
    final still = heavyStrike();
    expect(still.shakeDepth, 0);
    expect(still.flickering, isFalse);
    for (var i = 0; i < 200; i++) {
      still.update(0.05);
      expect(still.shake, Offset.zero);
    }

    // On "system" the device decides; an explicit choice wins over it.
    access.reduceMotion = null;
    access.systemStill = true;
    expect(heavyStrike().shakeDepth, 0);
    access.reduceMotion = false;
    expect(heavyStrike().shakeDepth, greaterThan(0));
  });

  testWidgets('reduce motion follows the device when left on system',
      (tester) async {
    await start(tester, still: true);
    await tester.pump();
    expect(access.still, isTrue);
    access.reduceMotion = false;
    expect(access.still, isFalse);
    await finish(tester);
  });

  test('pit counts are drawn larger, and larger again at large text', () {
    expect(countSize, 17);
    expect(countSize * Access.maxText, closeTo(22.1, 0.001));
  });

  /// Starts a run and stops at the player's first move of the first duel.
  Future<RunController> toFirstMove(WidgetTester tester) async {
    final c = await start(tester);
    c.newRun(0);
    await tester.pump();
    await tester.tap(find.text('Choose').first);
    await tester.pump();
    c.beginDuel();
    for (var i = 0; i < 40 && !c.playerCanAct; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(c.playerCanAct, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    return c;
  }

  List<int> counts(RunController c) =>
      [for (var i = 0; i < 6; i++) c.duel!.board.count(0, i)];

  testWidgets('real taps still reach the buttons and the pits', (tester) async {
    final c = await start(tester);
    await tester.tap(find.text('Tutorial'));
    await tester.pump();
    expect(c.inTutorial, isTrue);
    c.toTitle();
    await tester.pump();

    c.newRun(0);
    await tester.pump();
    await tester.tap(find.text('Choose').first);
    await tester.pump();
    c.beginDuel();
    for (var i = 0; i < 40 && !c.playerCanAct; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 100));
    // A finger on the middle of a pit, through the screen-reader layer.
    final reader = find.byType(BoardReader);
    final game = tester.widget<BoardReader>(reader).game;
    final pit = [for (var i = 0; i < 6; i++) i].firstWhere(c.canTap);
    final before = counts(c);
    await tester
        .tapAt(tester.getTopLeft(reader) + game.board.centreOf(Spot(0, pit)));
    await tester.pump();
    expect(counts(c), isNot(before), reason: 'the tap did not reach the pit');
    await finish(tester);
  });

  testWidgets('options can be changed in the middle of a duel', (tester) async {
    final c = await toFirstMove(tester);
    final board = c.duel!.board.toJson().toString();
    await tester.tap(find.byKey(const Key('menu')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.byKey(const Key('options')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('options')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    for (final k in [
      'optText',
      'optFont',
      'optSpeed',
      'optConfirm',
      'optMotion'
    ]) {
      await tester.ensureVisible(find.byKey(Key(k)));
      await tester.pump();
      await tester.tap(find.byKey(Key(k)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull, reason: 'after $k');
    }
    expect(access.largeText, isTrue);
    expect(access.plainFont, isTrue);
    expect(access.speed, 2);
    expect(access.confirmMoves, isTrue);
    expect(access.reduceMotion, isTrue);
    await tester.tap(find.text('Close'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Options'), findsOneWidget, reason: 'only the button');
    await tester.ensureVisible(find.text('Back to the game'));
    await tester.pump();
    await tester.tap(find.text('Back to the game'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Paused'), findsNothing);
    expect(c.phase, Phase.duel);
    expect(c.duel!.board.toJson().toString(), board,
        reason: 'changing options must not disturb the duel');
    expect(c.playerCanAct, isTrue);
    // Choose a ringed pit if there is one, to see the outline over a ring.
    final game = tester.widget<BoardReader>(find.byType(BoardReader)).game;
    final open = [for (var i = 0; i < 6; i++) i].where(c.canTap);
    final pick = open.firstWhere((i) => game.board.ringOn(0, i) > 0,
        orElse: () => open.first);
    await c.tapPit(0, pick);
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.chosenPit, pick);
    await shot(tester, 'mid_duel_options');
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  test('the speed option scales waits, and leaves instant play alone', () {
    addTearDown(access.reset);
    final c = RunController(rng: Random(1));
    expect(c.waitFor(1000), 1000);
    access.speed = 2;
    expect(access.pace, 1.6);
    expect(c.waitFor(1000), 625);
    access.speed = 0;
    expect(c.waitFor(600), 1000);
    expect(RunController(rng: Random(1), speed: 0).waitFor(1000), 0);
  });

  testWidgets('with confirm moves on, the first tap only chooses a pit',
      (tester) async {
    final c = await toFirstMove(tester);
    access.confirmMoves = true;
    final pit = [for (var i = 0; i < 6; i++) i].firstWhere(c.canTap);
    final before = counts(c);
    await c.tapPit(0, pit);
    await tester.pump();
    expect(counts(c), before, reason: 'the first tap must not sow');
    expect(c.chosenPit, pit);
    expect(find.text('Pit ${pit + 1} chosen. Tap it again to sow.'),
        findsOneWidget);

    // Another pit moves the choice; it still does not sow.
    final other = [for (var i = 0; i < 6; i++) i]
        .firstWhere((i) => i != pit && c.canTap(i));
    await c.tapPit(0, other);
    expect(counts(c), before);
    expect(c.chosenPit, other);

    await c.tapPit(0, other);
    await tester.pump();
    expect(counts(c), isNot(before), reason: 'the second tap sows');
    expect(c.chosenPit, isNull);
    await finish(tester);
  });

  testWidgets('with confirm moves off, one tap sows', (tester) async {
    final c = await toFirstMove(tester);
    final pit = [for (var i = 0; i < 6; i++) i].firstWhere(c.canTap);
    final before = counts(c);
    await c.tapPit(0, pit);
    await tester.pump();
    expect(counts(c), isNot(before));
    expect(c.chosenPit, isNull);
    await finish(tester);
  });

  testWidgets('the plain font replaces both storybook faces', (tester) async {
    addTearDown(access.reset);
    expect(ink(16).fontFamily, 'Hand');
    expect(ink(16, title: true).fontFamily, 'Fell');
    expect(fontFamily, 'Hand');
    access.plainFont = true;
    expect(ink(16).fontFamily, 'Plain');
    expect(ink(16, title: true).fontFamily, 'Plain');
    expect(fontFamily, 'Plain');

    // Changing it on a live screen redraws text that never otherwise changes.
    access.reset();
    await start(tester);
    Text title() => tester.widget<Text>(find.text('Mancala Wizards'));
    expect(title().style!.fontFamily, 'Fell');
    access.plainFont = true;
    await tester.pump();
    expect(title().style!.fontFamily, 'Plain');
    await finish(tester);
  });

  testWidgets('keys 1 to 6 sow the matching pit', (tester) async {
    final c = await toFirstMove(tester);
    expect(c.canTap(2), isTrue);
    final before = counts(c);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit3, character: '3');
    await tester.pump();
    expect(counts(c), isNot(before));
    await finish(tester);
  });

  testWidgets('a turn can be played through the screen reader alone',
      (tester) async {
    final sem = tester.ensureSemantics();
    final said = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
        SystemChannels.accessibility, (message) async {
      final m = message as Map;
      if (m['type'] == 'announce') {
        said.add((m['data'] as Map)['message'] as String);
      }
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler<dynamic>(
            SystemChannels.accessibility, null));

    final c = await toFirstMove(tester);
    await tester.pump(const Duration(milliseconds: 100));

    // Every pit and store is named, with what a sighted player sees.
    final game = tester.widget<BoardReader>(find.byType(BoardReader)).game;
    for (var i = 0; i < 6; i++) {
      final n = c.duel!.board.count(0, i);
      final label = pitSaid(c, game, 0, i);
      expect(label,
          startsWith('Your pit ${i + 1}. $n ${n == 1 ? 'stone' : 'stones'}'));
      expect(find.bySemanticsLabel(label), findsOneWidget);
      expect(find.bySemanticsLabel(pitSaid(c, game, 1, i)), findsOneWidget);
    }
    expect(find.bySemanticsLabel(storeSaid(c, 0)), findsOneWidget);
    expect(find.bySemanticsLabel(storeSaid(c, 1)), findsOneWidget);

    // A ring is spoken exactly where one is drawn, and nowhere else.
    for (var side = 0; side < 2; side++) {
      for (var i = 0; i < 6; i++) {
        final ring = game.board.ringOn(side, i);
        expect(pitSaid(c, game, side, i).contains('Ringed'), ring > 0);
      }
    }

    // Activate a pit the way a screen reader does.
    final before = counts(c);
    final pit = [for (var i = 0; i < 6; i++) i].firstWhere(c.canTap);
    final node =
        tester.getSemantics(find.bySemanticsLabel(pitSaid(c, game, 0, pit)));
    expect(node.hasFlag(ui.SemanticsFlag.isButton), isTrue);
    tester.binding.performSemanticsAction(SemanticsActionEvent(
        type: SemanticsAction.tap,
        nodeId: node.id,
        viewId: tester.view.viewId));
    await tester.pump();
    expect(counts(c), isNot(before), reason: 'the pit was sown');
    expect(find.bySemanticsLabel(pitSaid(c, game, 0, pit)), findsOneWidget);

    // What happened was read out.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(said, isNotEmpty);
    expect(said.last, c.banner);

    expect(
        stonesSaid(
            const [Stone(StoneKind.plain, 0), Stone(StoneKind.ember, 1)]),
        '2 stones, 1 ember');
    expect(stonesSaid(const [Stone(StoneKind.star, 0)]), '1 stone, 1 star');
    sem.dispose();
    await finish(tester);
  });

  testWidgets('a button that cannot be used stays readable', (tester) async {
    await tester.pumpWidget(const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: InkButton('5g', onTap: null))));
    final o = tester.widget<Opacity>(find.byType(Opacity));
    expect(o.opacity, greaterThanOrEqualTo(0.6));
    expect(tester.getSize(find.byType(InkButton)).height,
        greaterThanOrEqualTo(48));
  });
}
