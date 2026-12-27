# Mancala Wizards

A roguelike where wizards duel at mancala. Sow stones, bend the rules with
familiars and spells, and outwit three rivals.

Built with Flutter and Flame. Landscape, offline, single-player.

## Build

    flutter test
    flutter build apk --release

The rules engine lives in `lib/core` (pure Dart), playback in `lib/game`,
and the screens and watercolour drawing in `lib/ui`.

## How a duel scores

Stones you store during a turn bank chips. Each extra turn adds mult. When
the turn passes, the bank strikes for chips x mult. When a row runs dry both
wizards sweep their leftover stones home (those strike too), the board is
reset and both gain +1 mult. `dart run tools/probe.dart` prints win rates
and strike sizes for bots of different skill and builds.

## Art

The paintings in `assets/art` were generated locally with Qwen-Image
(Apache-2.0) and cut out with `tools/art/process.py`; the prompts are in
`tools/art/specs.json`. Anything missing falls back to code-drawn shapes.

Fonts (IM Fell English, Patrick Hand) are under the SIL Open Font License;
see `assets/fonts`.
