// Sound and haptics: the right cues fire, settings silence them, and every
// cue the game can ask for is a file that ships.
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/content.dart';
import 'package:mancala_wizards/game/feel.dart';
import 'package:mancala_wizards/game/run_controller.dart';
import 'package:mancala_wizards/main.dart';

class Recorder implements FeelBackend {
  final played = <String>[];
  final buzzed = <int>[];
  @override
  void play(String name, double volume) => played.add(name);
  @override
  void buzz(int strength) => buzzed.add(strength);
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
  tearDown(() {
    feel
      ..backend = null
      ..onChange = null
      ..restore(sound: true, haptics: true);
  });

  test('every sound the game names is a shipped file, and nothing extra', () {
    final files = Directory('assets/audio')
        .listSync()
        .map((f) => f.uri.pathSegments.last.replaceAll('.wav', ''))
        .toSet();
    expect(files, soundNames.toSet());
    final code = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart')) f.readAsStringSync()
    ].join();
    for (final m in RegExp(r"feel\s*\.play\(\s*'(\w+)'").allMatches(code)) {
      expect(soundNames, contains(m.group(1)), reason: m.group(0));
    }
  });

  testWidgets('a sown turn plays a rising scale, then the strike',
      (tester) async {
    tester.view.physicalSize = const Size(1640, 760);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final rec = Recorder();
    feel.backend = rec;
    final c = RunController(rng: Random(4), speed: 1, rules: const Rules());
    await tester.pumpWidget(MancalaWizardsApp(c));
    c.newRun();
    c.pickFamiliar(c.picks.first);
    c.beginDuel();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    c.tapPit(0, 0); // four stones into pits 1-4: no store, turn passes
    for (var i = 0; i < 40 && c.duel!.current == 0; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(rec.played.take(5), ['pickup', 'note0', 'note1', 'note2', 'note3']);

    // Muted: nothing more is played, and the change is reported.
    bool? saved;
    feel.onChange = (sound, haptics) => saved = sound;
    feel.sound = false;
    expect(saved, false);
    final n = rec.played.length;
    for (var i = 0; i < 80 && c.duel!.current != 0; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 3));
    expect(rec.played.length, n);
    c.toTitle();
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the title screen has sound and vibration switches',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final rec = Recorder();
    feel.backend = rec;
    await tester.pumpWidget(MancalaWizardsApp(RunController(rng: Random(1))));
    expect(find.text('Sound: on'), findsOneWidget);
    await tester.tap(find.byKey(const Key('soundToggle')));
    await tester.pump();
    expect(find.text('Sound: off'), findsOneWidget);
    expect(feel.sound, false);
    await tester.tap(find.byKey(const Key('buzzToggle')));
    await tester.pump();
    expect(find.text('Vibration: off'), findsOneWidget);
    expect(rec.buzzed, isEmpty);
  });
}
