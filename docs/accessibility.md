# Accessibility: what the game does and how it is tested

This is the specification for the accessibility work that follows the
review of 29 December 2026. The first and second tiers are built, in
version 0.11.0; the third is not. Each item gives the behaviour, the guidance it
answers, and the test that proves it. The tests are in
`test/access_test.dart` unless another file is named.

Guidance used:

- GAG: Game Accessibility Guidelines, https://gameaccessibilityguidelines.com/full-list/
- XAG: Xbox Accessibility Guidelines 101 (text), 102 (contrast), 117
  (motion), 118 (photosensitivity)
- Android: 48 x 48 dp touch targets, 4.5:1 contrast for body text

## Ground rules

- The rules of the game do not change. `dart run tools/sim.dart verify`
  must show no change against the existing baseline.
- Defaults do not change how the game looks or plays, apart from bigger
  buttons and pit counts. Everything else is an option.
- The new options live in one **Options** panel, opened from the title
  screen and from the duel Menu, beside the sound and vibration switches
  that were already there. Every option is remembered.
- Hints still show intent, not answers: no option may tell the player
  what a move would do beyond what the rings already show.

## Options panel

| Option | Values | Default |
|---|---|---|
| Text | normal, large | normal |
| Font | storybook, plain | storybook |
| Speed | slow, normal, fast | normal |
| Confirm moves | off, on | off |
| Reduce motion | system, on, off | system |

Test: each option changes its setting, and a new `Access` restored from
what was saved has the same values.

## First tier

### 1. Large text never breaks a screen

- The system text size is followed up to 130% and no further. The cap
  applies on Android, iPhone and in the browser.
- **Text: large** sets 130% whatever the system says.
- Text drawn on the board (pit counts, store counts, rune letters) grows
  by the same factor.
- At every supported size no button is pushed off screen, no line of text
  is cut off, and no name is broken in the middle of a word.
- Answers: GAG "Use an easily readable default font size", "Allow the font
  size to be adjusted"; XAG 101 asks for scaling to 200%, which this does
  not reach (see "Not met").
- Test: walk title, familiar pick, intro, duel, boon, stall and the end
  screens at 640 x 360 and 800 x 360, at system text sizes 1.0, 1.3 and
  2.0, in both fonts. Assert: no layout errors; every button lies wholly
  on screen or inside a scrolling area; no text is cut off, runs past its
  card or has a word broken across lines; nothing is shrunk below 85%.
- Known cost: on the smallest phones (640 dp wide) the stall's six cards
  no longer fit side by side with whole words, so that row scrolls
  sideways and the stall's heading takes two lines.

### 2. Buttons are at least 48 dp tall

- Every button is at least 48 dp tall and 48 dp wide (64 where there is
  room), with at least 8 dp
  between neighbours.
- Answers: Android touch target guidance; GAG "Ensure interactive elements
  are large and well spaced".
- Test: on every screen in the walk above, every `InkButton` is at least
  48 x 48, and no two overlap or sit closer than 8 dp.

### 3. Disabled buttons stay readable

- A button that cannot be used is drawn at 60% opacity with a dashed
  outline, in place of 40% opacity alone.
- Answers: XAG 102, 3:1 for inactive elements.
- Test: a disabled `InkButton` has opacity 0.6 or more.

### 4. Bigger pit counts

- Pit and store counts are drawn at 17 dp (were 14 and 15), times the
  text factor.
- Test: the count size is 17, and 22.1 at large text; a duel screenshot
  at 640 x 360 was checked by eye for collisions with rings and store
  badges.

### 5. Buttons are announced as buttons

- Every `InkButton` is one node for a screen reader, with the button role,
  its enabled state and a label that is unique on its screen. Stall
  buttons read "Buy Bog Toad, 6 gold", pick buttons "Choose Lantern Owl",
  boon buttons "Take Vigor", carve buttons "Pit 3".
- Answers: GAG "Ensure screenreader support for mobile devices".
- Test: on each screen every button node has the button flag, and no two
  enabled buttons share a label.

### 6. Reduce motion

- When on, the board does not shake after a strike and the storm has no
  lightning flicker. Sowing, captures, strikes and floating numbers stay,
  because they show what happened.
- **System** follows the device's "remove animations" setting.
- Answers: XAG 117 "avoid camera shake or provide an option to turn it
  off"; GAG "Avoid flickering images".
- Test: with reduce motion on, a heavy strike leaves `fx.shake` at zero
  and `stormGrows` starts no flash; with the option on System the value
  follows `MediaQuery.disableAnimations`.

## Second tier

### 7. A duel can be played with a screen reader

- Over the board sit screen-reader nodes for the twelve pits and two
  stores, placed where they are drawn.
- A pit says only what a sighted player can see: whose it is, its number,
  how many stones, any special stones, any rune, and any ring ("ringed:
  extra turn", "ringed: capture"). Example: "Your pit 3. 5 stones, 1
  ember. Ringed: extra turn."
- The player's pits that can be sown are buttons; activating one is the
  same as tapping it.
- Each new banner line ("You strike: 7 x 6 = 42", "Fern moves first.") is
  announced.
- Answers: GAG "Ensure screen reader support".
- Test: play a whole turn through semantics actions only and see the
  board change; the labels match the board; a banner change sends an
  announcement.
- Not tested: TalkBack or VoiceOver on a real device.

### 8. Game speed

- **Speed** is slow (0.6x), normal or fast (1.6x). It scales every wait
  and every animation in a duel, and the sounds timed to them.
- It is a separate factor from the controller's `speed`, whose zero means
  "instant" to the tests and the trailer.
- Answers: GAG "Include an option to adjust the game speed".
- Test: at fast a wait of 1000 ms takes 625 ms and the board's pace is
  1.6; at controller speed 0 the option changes nothing.

### 9. Confirm moves

- When on, the first tap on a pit selects it: the pit gets a dashed ink
  outline and the banner reads "Pit 3 chosen. Tap it again to sow." A
  second tap on the same pit sows. A tap on another pit moves the
  selection. The selection shows nothing about what the move would do.
- It applies in the tutorial too, where the outline alone marks the
  choice. Spell targeting keeps its own two-step flow.
- Answers: motor guidance on accidental input (GAG "Include a cool-down
  period between inputs" is the nearest listed item).
- Test: with the option on, one tap leaves the board unchanged and sets
  the selection; the second tap sows; with it off one tap sows.

### 10. Plain font

- **Font: plain** swaps both the handwriting and the old-style serif for
  Atkinson Hyperlegible, a sans-serif made for legibility, bundled with
  its licence (SIL OFL 1.1). No network request is added.
- Answers: XAG 101 "at least one sans-serif option".
- Test: with the option on, `ink()` and the board's text style use the
  plain family, including titles.

### 11. Number keys in the browser

- With a keyboard, keys 1 to 6 act as a tap on the player's pits 1 to 6,
  on every platform that has keys. Menus, the stall and the other screens
  still need a pointer.
- Answers: GAG "Allow controls to be remapped" is not met; this gives a
  second input method.
- Test: sending the key "3" during the player's turn sows pit 3.

## Third tier, specified but not built yet

### 12. High contrast, portrait, difficulty from the start

- **High contrast** would draw text on solid panels and darken outlines to
  7:1 (XAG 102).
- **Portrait play** needs a second board layout (GAG, advanced).
- **Difficulty from the first run**: a gentle errand offered at once, not
  earned.

### 13. Tell players

- Done for the first two tiers: the website and the store listing each
  list the options (GAG "Provide details of accessibility features").

## Not met, and why

- **XAG 101 text size.** Its mobile minimum is about 29 dp and it asks for
  scaling to 200%. A twelve-pit board with counts and health bars does
  not fit a phone held sideways at that size. The game stops at 130% and
  says so here.
- **Device screen readers** are untested until someone plays with
  TalkBack or VoiceOver.
- **Photosensitivity** has not been measured with a flash analysis tool.
  The game has no full-screen flashes; the one flicker is small and can
  be turned off.
