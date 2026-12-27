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
reset and both gain +1 mult.

## Headless simulator

`lib/core/sim.dart` plays whole duels and whole runs with no art and no
animation, spread over every core. `tools/sim.dart` drives it:

    dart run tools/sim.dart levels      # the six AI levels against each other
    dart run tools/sim.dart report      # whole runs per difficulty, with fun measures
    dart run tools/sim.dart variants    # rule variants side by side (the `Rules` class)
    dart run tools/sim.dart combos      # every familiar alone and in pairs
    dart run tools/sim.dart builds      # whole runs by starting familiar
    dart run tools/sim.dart trace 1 2 7 # one duel, move by move, as text

The AI has six levels, from Fumbler (follows the board hints, blunders 60%
of the time) to Master (reads three turns ahead). A difficulty picks a level
for each rival. As a guide, whole runs won by a simulated player of each skill:

| Player  | Novice | Apprentice | Adept | Archmage |
|---------|-------:|-----------:|------:|---------:|
| Fumbler |    27% |         7% |    1% |       0% |
| Casual  |    63% |        31% |   14% |       2% |
| Greedy  |    86% |        59% |   37% |      14% |
| Planner |    93% |        84% |   70% |      37% |
| Wary    |   100% |        99% |   95% |      75% |

The simulated player shops simply and only casts Mend, so a person who uses
spells and runes well should do somewhat better. `test/balance_test.dart`
holds loose versions of these targets.

"Fun" is measured by proxies taken from published design advice: Sid Meier's
"interesting decisions" (a choice needs a trade-off and must depend on the
situation), and the Slay the Spire team's metrics-driven balancing (give each
item a role instead of making them equal, and treat numbers as one tool).
The report counts turns where the choice is forced or barely matters, how
often the health lead changes hands, and duels where one rival strike takes
half your health.

## Art

The paintings in `assets/art` were generated locally with Qwen-Image
(Apache-2.0) and cut out with `tools/art/process.py`; the prompts are in
`tools/art/specs.json`. Anything missing falls back to code-drawn shapes.

Fonts (IM Fell English, Patrick Hand) are under the SIL Open Font License;
see `assets/fonts`.
