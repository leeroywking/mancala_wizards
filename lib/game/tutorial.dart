import '../core/board.dart';
import '../core/content.dart';

/// One scripted step of the tutorial: a fixed board, the pits to tap in
/// order, and what to say before and after each tap.
class Lesson {
  final String intro;
  final List<int> mine, theirs;
  final List<int> taps;
  final List<String> after;

  /// Pits of yours whose first stone is a special one.
  final Map<int, StoneKind> special;
  const Lesson(this.intro, this.mine, this.theirs, this.taps, this.after,
      {this.special = const {}});
}

/// The lesson that introduces the rival's rings (index into [lessons]).
const ringsLesson = 4;

const tutor = Rival('Hazel', 'your teacher', 100, 1, 0, 3);
const practiceTutor = Rival('Hazel', 'your teacher', 30, 1, 0, 3);

const practiceIntro = 'Practice duel! Bring my 30 health down to 0.';

/// Said when the practice duel is won, before the first real run.
const tutorialOutro =
    'In a run a coin toss decides who moves first, boards start uneven, and '
    'every third rival is a boss with a rule of their own. Read their card!';

const _even = [4, 4, 4, 4, 4, 4];

const lessons = <Lesson>[
  Lesson(
    'Welcome! Tap the glowing pit. Its stones are sown one at a time, '
    'counter-clockwise.',
    _even,
    _even,
    [0],
    [
      'Each pit along the way got one stone. None reached your store on '
          'the right, so nothing was scored.',
    ],
  ),
  Lesson(
    'Stones that reach your store are banked as chips. Tap the glowing '
    'pit: its last stone lands exactly in your store.',
    _even,
    _even,
    [2, 5],
    [
      '1 chip banked. Ending in your store gives another turn and +1 mult: '
          'see the tally in the middle. Tap the next pit.',
      'Your turn passed, so the tally struck: 2 chips × 2 mult = 4 damage. '
          'Chains of extra turns hit hard.',
    ],
  ),
  Lesson(
    'End a sow in an empty pit of your own and you capture the stones '
    'facing it. Tap the glowing pit.',
    [1, 0, 4, 4, 4, 4],
    [4, 4, 4, 4, 6, 4],
    [0],
    [
      'Captured! 7 stones went to your store and struck for 7. A red ring '
          'marks a capture, a violet double ring an extra turn.',
    ],
  ),
  Lesson(
    'Some stones are special. The pale one is a star: store it for +1 '
    'mult this turn. Tap the glowing pit.',
    [4, 4, 4, 0, 1, 1],
    _even,
    [5, 4],
    [
      'The star is home: +1 mult, and +1 more for the extra turn. The '
          'glowing stone next door is an ember, worth 3 chips. Tap it.',
      'It captured 4 stones, and the ember counted for 3: 8 chips × 3 '
          'mult = 24. Gold-flecked stones pay a coin when you store them.',
    ],
    special: {5: StoneKind.star, 4: StoneKind.ember},
  ),
  Lesson(
    'My pits wear rings too. They show what I am set up to do next: the '
    'red one would capture your big pile. Tap the glowing pit to move it.',
    [4, 4, 5, 4, 4, 4],
    [4, 4, 1, 0, 4, 4],
    [2],
    [
      'My ring is gone: nothing is left there for me to take. Before each '
          'move, look at my rings and see whether you can spoil one.',
    ],
  ),
  Lesson(
    'Last rule. When either row runs dry, both wizards sweep their '
    'leftover stones home, and those strike too. Tap your last stone.',
    [0, 0, 0, 0, 0, 1],
    [0, 0, 2, 0, 3, 0],
    [5],
    [
      'You struck for 2, but I swept 5 stones home and hit you back. Then '
          'the board was reset, with +1 mult for us both.',
    ],
  ),
];
