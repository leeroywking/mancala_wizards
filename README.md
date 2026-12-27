# Mancala Wizards

A roguelike where wizards duel at mancala. Sow stones, bend the rules with
familiars and spells, and outwit three rivals.

Built with Flutter and Flame. Landscape, offline, single-player.

## Build

    flutter test
    flutter build apk --release

The rules engine lives in `lib/core` (pure Dart), playback in `lib/game`,
and the screens and watercolour drawing in `lib/ui`.

Fonts (IM Fell English, Patrick Hand) are under the SIL Open Font License;
see `assets/fonts`.
