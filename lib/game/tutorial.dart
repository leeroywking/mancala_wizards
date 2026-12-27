import '../core/content.dart';

/// One scripted step of the tutorial: a fixed board, the pits to tap in
/// order, and what to say before and after each tap.
class Lesson {
  final String intro;
  final List<int> mine, theirs;
  final List<int> taps;
  final List<String> after;
  const Lesson(this.intro, this.mine, this.theirs, this.taps, this.after);
}

const tutor = Rival('Hazel', 'your teacher', 100, 1, 0, 3);
const practiceTutor = Rival('Hazel', 'your teacher', 30, 1, 0, 3);

const practiceIntro = 'Practice duel! Bring my 30 health down to 0.';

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
