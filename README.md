# Mancala Wizards

A roguelike where wizards duel at mancala. Sow stones, bend the rules with
familiars, runes and spells, and climb three acts of rivals to topple the
Archmage.

You are an apprentice carrying a letter for the Archmage. Every wizard on
the road knows the way to the tower, and not one will tell you until you
have played them. It is a cozy game: rivals tip their hats when they yield
and nobody gets hurt.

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

## A run

Nine duels across three lands: Russetwood, Lanternmire and Cloudstair. A
painted trail shows the nine stops and your wizard walks it as rivals fall.
Each land has its own wizards; two of its three turn up in a run, then one
of its bosses. The third duel of each land is a boss with a
signature twist (Brambles, Stoneskin, Leech, Lullaby; the Archmage has
Tempest and Fury), drawn from a pool so runs differ. Ordinary rivals pick up
a random twist in acts two and three. Beating a boss offers one of three
boons (more health, a familiar slot, flat strike damage, a Phoenix Feather,
gold). A Phoenix Feather lets you fight a lost duel again. Between duels the
stall sells familiars, pit runes, spells and health tonics. The run is saved
at every stall and duel start.

There is no difficulty picker. The first journey is against Apprentice
rivals, who grow sharper stop by stop; winning a run at the highest tier
reached unlocks the next (Adept, Archmage, Legend) for the following run.
Each finished journey also opens the next errand: the Archmage lets you in
on the Long Game that wizards have been playing for a thousand years, then
sends you after the Wandering Stone, the Empty Seat and the Long Game
itself. Every errand opens and closes with a short cutscene, and the
Story page on the title screen keeps what you have learned and lets you
watch them again.
Two lost runs in a row offer the gentler Novice tier.

## Sound and feel

Every sound is synthesised from scratch by `tools/audio/synth.py`: a sow
climbs a pentatonic scale one stone at a time, extra turns ring bells,
strikes whoosh and land, the storm rolls. Effects scale with the moment: a
twelve-stone capture or a strike that takes half a health bar gets more
paint, a deeper shake and a caption. Sound and vibration can be switched off
on the title screen and in the pause menu.

## Luck

Three things are random and visible before you choose a move: a coin toss
for who moves first, an uneven layout of each fresh board, and a few special
stones (ember = 3 chips, star = +1 mult, gold = 1 gold) scattered on both
rows. This follows the usual advice to prefer "input" randomness, which
shapes the choices you are given, over "output" randomness, which rolls dice
on the result of a choice, and Richard Garfield's point that luck lets a
weaker player win sometimes. In the simulator the coin toss did most of the
work, the uneven layout some, and the special stones none (they are there
for flavour). Together with roughly 40% less rival health to compensate,
the gap between a careless and a planning player on Adept went from
23% v 83% of runs won to about 27% v 67% (25% v 70% since the opening
ward).

## Verified with 24,500 games

    dart run tools/sim.dart verify

plays 10,000 whole runs with fixed seeds (500 for each of the five
difficulties against four kinds of simulated player, about 68,000 duels)
then 4,500 runs by test players modelled on casual people (below), and
then 10,000 fuzzed runs, on every core, in about nine minutes. From v0.9.1
on, every gameplay change has to pass it before a release.

The fuzzed runs are played badly on purpose: random legal moves mixed with
an AI, any spell on any pit it is allowed on, random shopping. After every
single action (about 1.3 million of them) they check that health stays in
range, that a duel ends exactly when someone runs out, that there is always
a legal move, that no stone is lost or made except by the things that say
so, that nobody is beaten in the first round, and, on a quarter of them,
that a duel saved at that moment loads back the same.

Because the seeds are fixed, the same code always gives the same numbers.
They are committed in `tools/verify/baseline.json`, and `verify` fails if
anything differs, so a change that shifts the balance cannot slip through
unnoticed. After an intended change, `verify --update` rewrites the
baseline and the diff of that file shows what the change did to the game.
`flutter test` runs a small sample of the same checks.

What it does not show: that the game is fun, or that a real person plays
like any of the simulated ones. The scripted runs cover the four weaker
simulated players (Fumbler to Planner); the two strongest are too slow to
include.

## The rival's rings, and the test players who heed or ignore them

Your rival's pits wear the same rings as yours: violet when they are set
up for an extra turn, red when they are set up for a capture. When a big
rival strike lands, the banner says what it was made of (extra turns, a
capture). The idea is the one behind enemy intents in Slay the Spire: show
what the rival means to do and leave the answer to the player. An earlier
build (v0.10.0) put a number on each of your own pits saying how hard the
reply would be. That worked the answer out for you, so it was taken out.

Whether the rings help is checked by six test players in `verify`. Each is
the same casual person, who follows the rings on their own pits and slips
one move in five, with one of three instincts about pile size (moving a
big pile feels bold, a small one feels safe, though the rules favour
neither). Half of them ignore the rival's rings. The other half, unless
their move earns an extra turn, pick the move that leaves the fewest of the
rival's rings standing. Whole runs won, 250 runs each:

| Instinct | Novice | Apprentice | Adept |
|----------|-------:|-----------:|------:|
| None, ignores the rings | 86% | 57% | 27% |
| None, heeds them        | 94% | 82% | 48% |
| Safe, ignores           | 72% | 46% | 21% |
| Safe, heeds             | 92% | 72% | 46% |
| Bold, ignores           | 92% | 63% | 32% |
| Bold, heeds             | 93% | 75% | 38% |

`verify` fails if heeding the rings ever hurts a player of any instinct.
The safe player gains most and the bold player least. Heeding wins more
duels but does not change how a loss looks: about three quarters of lost
duels still include one rival strike of half your health.

These players model someone before and after they learn to read the
rival's rings. They do not model the learning: whether real people notice
them is a question for testers.

## The opening ward

Until both wizards have had a turn, no rival strike can take you below a
quarter of your health, so you are never beaten before you have played.
Before the ward, a rival who moved first and chained well did exactly that
in about one duel in a hundred. The ward steps in during about 1.4% of
duels and lifts whole-run win rates by 0 to 3 points.

It does not promise a long duel. A rival who moves first can still knock
you down to a quarter and finish you on their second turn, after you have
had one turn of your own; that happens in under 1% of duels. `wardRounds`
in `lib/core/content.dart` sets how long the ward lasts.

## Headless simulator

`lib/core/sim.dart` plays whole duels and whole runs with no art and no
animation, spread over every core. `tools/sim.dart` drives it:

    dart run tools/sim.dart levels      # the six AI levels against each other
    dart run tools/sim.dart report      # whole runs per difficulty, with fun measures
    dart run tools/sim.dart variants    # rule variants side by side (the `Rules` class)
    dart run tools/sim.dart combos      # every familiar alone and in pairs
    dart run tools/sim.dart builds      # whole runs by starting familiar
    dart run tools/sim.dart bosses      # each familiar against each boss twist
    dart run tools/sim.dart trace 1 2 7 # one duel, move by move, as text

The AI has six levels, from Fumbler (follows the board hints, blunders 60%
of the time) to Master (reads three turns ahead). A difficulty sets a level
for each of the nine rivals. Whole runs won by a simulated player of each
skill (500 runs each from `verify`; Wary and Master from 400 runs of
`report`):

| Player  | Novice | Apprentice | Adept | Archmage | Legend |
|---------|-------:|-----------:|------:|---------:|-------:|
| Fumbler |    45% |        11% |    1% |       0% |     0% |
| Casual  |    86% |        57% |   25% |       5% |     0% |
| Greedy  |    96% |        71% |   53% |      23% |     1% |
| Planner |    99% |        89% |   70% |      37% |     4% |
| Wary    |   100% |       100% |   98% |      90% |    30% |
| Master  |   100% |       100% |   99% |      96% |    50% |

The simulated player shops by a fixed preference list and only casts Mend,
so a person who uses spells and runes well should do somewhat better.
`test/balance_test.dart` holds loose versions of these targets.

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
`tools/art/specs*.json`. Anything missing falls back to code-drawn shapes.

Fonts (IM Fell English, Patrick Hand) are under the SIL Open Font License;
see `assets/fonts`.

## Licence

The code is under the MIT licence (see `LICENSE`). The fonts keep their own
licence, as above.
