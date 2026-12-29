// The words the player reads. A test cannot judge whether a real word is
// the right word ("the Tinker" is in the dictionary), so every word and
// every wizard's title has to be on a list a person has read. A new or
// changed one fails here until it is added to the list on purpose:
//
//   UPDATE_COPY=1 flutter test test/copy_test.dart
//
// then read the diff of test/copy/ before committing it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancala_wizards/core/content.dart';

final _update = Platform.environment['UPDATE_COPY'] == '1';

/// Every word in a string the player could read: string literals in lib/
/// that hold a space or start with a capital. Keys, file names and other
/// identifiers are left out.
Set<String> wordsInCopy() {
  final words = <String>{};
  final literal = RegExp(r"'((?:[^'\\\n]|\\.)*)'" r'|"((?:[^"\\\n]|\\.)*)"');
  for (final f in Directory('lib').listSync(recursive: true)) {
    if (f is! File || !f.path.endsWith('.dart')) continue;
    for (final line in f.readAsLinesSync()) {
      final code = line.trimLeft();
      if (code.startsWith('//') || code.startsWith('import ')) continue;
      for (final m in literal.allMatches(line)) {
        var text = (m[1] ?? m[2])!;
        if (text.contains('/') && !text.contains(' ')) continue;
        if (!text.contains(' ') && !RegExp(r'^[A-Z]').hasMatch(text)) continue;
        text = text
            .replaceAll(RegExp(r'\$\{[^}]*\}|\$\w+'), ' ')
            .replaceAll(RegExp(r'\\[nt]'), ' ')
            .replaceAll(r"\'", "'");
        for (final w in RegExp(r"[A-Za-z][A-Za-z']*").allMatches(text)) {
          // camelCase is a piece of code caught inside an interpolation.
          if (RegExp(r'[a-z][A-Z]').hasMatch(w[0]!)) continue;
          final word = w[0]!.toLowerCase().replaceAll(RegExp(r"^'+|'+$"), '');
          if (word.length > 1) words.add(word);
        }
      }
    }
  }
  return words;
}

List<String> _list(String name) => File('test/copy/$name')
    .readAsLinesSync()
    .where((l) => l.isNotEmpty && !l.startsWith('#'))
    .toList();

void main() {
  test('every word the player reads has been read by a person', () {
    final used = wordsInCopy().toList()..sort();
    final file = File('test/copy/words.txt');
    if (_update) {
      file.writeAsStringSync(
          '# Every word in the game\'s text. See test/copy_test.dart.\n'
          '${used.join('\n')}\n');
    }
    final known = _list('words.txt').toSet();
    expect(used.where((w) => !known.contains(w)).toList(), isEmpty,
        reason: 'new words: check the spelling and that each is the right '
            'word, then update test/copy/words.txt');
  });

  test('every wizard has a name and a title that are on the list', () {
    final cast = <String>{
      for (final s in [
        ...regulars,
        ...bosses,
        finalBoss,
        ...regularsV1,
        ...bossesV1
      ])
        '${s.name} ${s.title}'
    }.toList()
      ..sort();
    final file = File('test/copy/cast.txt');
    if (_update) {
      file.writeAsStringSync(
          '# Each wizard as the player sees them. A title says what the\n'
          '# wizard is: a kind of person ("the Tinkerer"), not a verb or a\n'
          '# thing ("the Tinker"). See test/copy_test.dart.\n'
          '${cast.join('\n')}\n');
    }
    expect(cast, _list('cast.txt'));
    for (final line in cast) {
      final title = line.substring(line.indexOf(' ') + 1);
      // "Lullaby"-style one-word titles belong to bosses; the rest read
      // "the Something".
      expect(
          title,
          matches(RegExp(
              r"^(the [A-Z][A-Za-z'-]+( [A-Z][A-Za-z'-]+)*|[A-Z][a-z]+)$")),
          reason: '"$line" is not shaped like a title');
    }
  });
}
