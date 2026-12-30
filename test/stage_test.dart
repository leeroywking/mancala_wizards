import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/main.dart';

void main() {
  test('a big browser window is laid out as a phone held sideways', () {
    final wide = stageSize(const Size(2560, 1440));
    expect(wide.height, 440);
    expect(wide.width / wide.height, closeTo(16 / 9, 0.001));

    // Very wide and nearly square windows are held to a phone's shape.
    expect(stageSize(const Size(3440, 1000)).width / 440,
        closeTo(19.5 / 9, 0.001));
    expect(
        stageSize(const Size(1000, 900)).width / 440, closeTo(16 / 9, 0.001));

    // A phone's own browser is left at its real size.
    expect(stageSize(const Size(844, 390)), const Size(844, 390));
  });

  testWidgets('the stage keeps its shape and tells the game its size',
      (tester) async {
    tester.view.physicalSize = const Size(3000, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late Size seen;
    await tester.pumpWidget(MaterialApp(
      // The app's own wrapper, as the browser build uses it.
      builder: (context, child) => frameApp(child!, web: true),
      home: Builder(builder: (context) {
        seen = MediaQuery.sizeOf(context);
        return const SizedBox.expand(key: Key('game'));
      }),
    ));
    expect(seen.height, 440);
    expect(seen.width, closeTo(440 * 19.5 / 9, 0.01));
    final shown = tester.getRect(find.byKey(const Key('game')));
    expect(shown.height, closeTo(1000, 0.5));
    expect(shown.width, closeTo(1000 * 19.5 / 9, 0.5));
    expect(shown.center.dx, closeTo(1500, 0.5));
  });
}
