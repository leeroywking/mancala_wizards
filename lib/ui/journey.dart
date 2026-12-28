/// The journey: a run crosses three lands, three duels in each. The trail
/// strip shows all nine stops and where the player's wizard stands.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../core/content.dart';
import '../core/run.dart';
import 'art.dart';
import 'opening.dart';
import 'watercolor.dart';
import 'widgets.dart';

/// What a land looks like: a wash for tints, two accents, and a text ink.
class BiomeLook {
  const BiomeLook(this.art, this.tint, this.mid, this.accent, this.ink);
  final String art;
  final Color tint, mid, accent, ink;
}

const biomeLooks = [
  BiomeLook('biome_wood', Color(0xFFC9793A), Color(0xFFE3B55A),
      Color(0xFF7F9A5B), Color(0xFF6B4A2E)),
  BiomeLook('biome_mire', Color(0xFF5E8C7F), Color(0xFF8FA36B),
      Color(0xFFE9D98A), Color(0xFF3F5B55)),
  BiomeLook('biome_peak', Color(0xFF8E9BB8), Color(0xFFDDE6EE),
      Color(0xFFE8C36A), Color(0xFF5B6478)),
];

/// A line of mood when a land is first entered.
const biomeFlavour = [
  'Leaves fall. Somewhere, stones click.',
  'Mind your step. Not every light is a lantern.',
  "The air thins. The tower's window is lit.",
];

/// "Russetwood  ·  duel 2 of 9", for captions.
/// The story of one journey: what you carry, how it opens, and what the
/// Archmage says when you arrive. Each finished journey opens the next.
class Errand {
  final String name, tagline, done, ending;
  final Cutscene intro, outro;

  /// What a rival says before the duel: an ordinary rival, a boss, and
  /// the Archmage at the end of the road.
  final List<String> asks;
  const Errand(this.name, this.tagline, this.done, this.ending, this.intro,
      this.outro, this.asks);
}

const _introCues = [(0.5, 'spell'), (3.3, 'extra')];
const _outroCues = [(0.5, 'boon'), (3.2, 'spell')];

const _letter = Errand(
    'The Letter',
    'A letter for the Archmage. Nobody will point the way without a game.',
    'Letter delivered',
    'The Archmage reads it twice and puts the kettle on. “It says you can '
        'play. Good. Every game you won out there was a move in the Long '
        'Game, the one we wizards have been playing for a thousand years.”',
    openingScene,
    Cutscene(
        'The Archmage reads the letter',
        [
          ('intro_archmage', '“It says you can play. Good.”'),
          ('intro_long', '“There is a bigger game. The Long Game.”'),
        ],
        _outroCues),
    [
      '“Directions? Gladly. After a game.”',
      '“The road on? Beat me and I will show you.”',
      '“A letter? For me? Then one game first.”',
    ]);

/// One per rival tier, so the errand deepens as the rivals do.
const errands = <Errand>[
  _letter,
  _letter,
  Errand(
      'The Wandering Stone',
      'A stone has rolled off the Great Board. Somebody on the road has '
          'seen it.',
      'Stone returned',
      'It clicks into the Great Board, and somewhere a season turns. “Now '
          'the board wants a player,” says the Archmage. “One seat has been '
          'empty a long while.”',
      Cutscene(
          'A stone rolls away',
          [
            ('intro_stone', 'A stone has rolled off the Great Board.'),
            ('intro_stone', 'Somebody on the road has seen it.'),
          ],
          _introCues),
      Cutscene(
          'The stone comes home',
          [
            ('intro_home', 'The stone clicks home. A season turns.'),
            ('intro_seat', '“Now the board wants a player.”'),
          ],
          _outroCues),
      [
        '“A runaway stone? I saw it. A game first.”',
        '“It rolled right past me. Beat me and I will point.”',
        '“You found it? One game, then we put it back.”',
      ]),
  Errand(
      'The Empty Seat',
      'A seat at the Great Board is waiting. It is earned on the road.',
      'Seat taken',
      'You sit. The Archmage slides the kettle over. “Your move, then. '
          'Mind you, nobody has ever finished the Long Game.”',
      Cutscene(
          'A seat is waiting',
          [
            ('intro_seat', 'The Great Board has a seat for every wizard.'),
            ('intro_seat', 'One of them is empty.'),
          ],
          _introCues),
      Cutscene(
          'You take your seat',
          [
            ('intro_seat', 'You sit. The kettle comes your way.'),
            ('intro_long', '“Your move. Nobody has ever finished it.”'),
          ],
          _outroCues),
      [
        '“After the empty seat? Show me you can play.”',
        '“A seat is earned. Sit down and earn it.”',
        '“The chair is yours if you can take a game off me.”',
      ]),
  Errand(
      'The Long Game',
      'The oldest game there is, and every wizard is playing their best.',
      'Well played',
      'The Great Board glows from end to end. Nobody can remember that '
          'happening before. The kettle goes on anyway.',
      Cutscene(
          'A thousand years of moves',
          [
            ('intro_long', 'A thousand years of moves.'),
            ('intro_long', 'The next one is yours.'),
          ],
          _introCues),
      Cutscene(
          'The board glows',
          [
            ('intro_long', 'The Great Board glows from end to end.'),
            ('intro_archmage', 'The kettle goes on anyway.'),
          ],
          _outroCues),
      [
        '“So you are in the Long Game now. Your move.”',
        '“Every game counts now. Make it a good one.”',
        '“Let us see how the Great Board likes you.”',
      ]),
];

Errand errandFor(int tier) => errands[tier.clamp(0, errands.length - 1)];

String journeyCaption(RunState run) =>
    '${biomeNames[run.act]}  ·  duel ${run.rivalIndex + 1} of $runLength';

/// The nine stops across three painted panels. With [walkFrom] the marker
/// walks from that stop to the current one when the strip first appears.
/// With [fallen] the current stop is ringed in red: the run ended there.
class TrailStrip extends StatefulWidget {
  const TrailStrip(this.run,
      {super.key, this.walkFrom, this.fallen = false, this.allDone = false});
  final RunState run;
  final int? walkFrom;
  final bool fallen, allDone;

  @override
  State<TrailStrip> createState() => _TrailStripState();
}

class _TrailStripState extends State<TrailStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _walk;
  bool _crossing = false;

  @override
  void initState() {
    super.initState();
    final from = widget.walkFrom;
    final to = widget.run.rivalIndex;
    _crossing = from != null && from ~/ duelsPerAct != to ~/ duelsPerAct;
    // 250 ms pause, the walk, then a 250 ms pulse on arrival.
    final walkMs = _crossing ? 900 : 700;
    _walk = AnimationController(
        vsync: this, duration: Duration(milliseconds: 250 + walkMs + 250));
    if (from != null && from != to) {
      _walk.forward();
    } else {
      _walk.value = 1;
    }
  }

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: _walk,
          builder: (context, _) {
            final total = _walk.duration!.inMilliseconds;
            final ms = _walk.value * total;
            final walkMs = total - 500;
            final t = ((ms - 250) / walkMs).clamp(0.0, 1.0);
            final pulse = ((ms - 250 - walkMs) / 250).clamp(0.0, 1.0);
            return CustomPaint(
              size: Size.infinite,
              painter: _TrailPainter(
                  ladder: widget.run.ladder,
                  at: widget.run.rivalIndex,
                  from: widget.walkFrom ?? widget.run.rivalIndex,
                  t: Curves.easeInOutCubic.transform(t),
                  pulse: _walk.value >= 1 ? 0 : Curves.easeOut.transform(pulse),
                  fallen: widget.fallen,
                  allDone: widget.allDone),
            );
          },
        ),
      );
}

class _TrailPainter extends CustomPainter {
  _TrailPainter(
      {required this.ladder,
      required this.at,
      required this.from,
      required this.t,
      required this.pulse,
      required this.fallen,
      required this.allDone});
  final List<Rival> ladder;
  final int at, from;
  final double t, pulse;
  final bool fallen, allDone;

  static final _fill = Paint();
  static final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final _img = Paint()..filterQuality = FilterQuality.medium;
  static const _gap = 8.0;
  static const _dy = [4.0, -4.0, 2.0];

  @override
  void paint(Canvas canvas, Size size) {
    final pw = (size.width - _gap * (acts - 1)) / acts;
    Rect panel(int a) => Rect.fromLTWH(a * (pw + _gap), 0, pw, size.height);
    Offset stop(int i) {
      final r = panel(i ~/ duelsPerAct), k = i % duelsPerAct;
      return Offset(
          r.left + r.width * (0.2 + 0.3 * k), r.top + r.height * 0.72 + _dy[k]);
    }

    final reached = at ~/ duelsPerAct;
    for (var a = 0; a < acts; a++) {
      final r = panel(a);
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(14));
      final look = biomeLooks[a];
      canvas.save();
      canvas.clipRRect(rr);
      final art = Art.of(look.art);
      if (art == null) {
        canvas.drawRect(
            r,
            _fill
              ..shader = LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    lighten(look.tint, 0.6),
                    Color.lerp(Pal.paper, look.tint, 0.35)!
                  ]).createShader(r));
        _fill.shader = null;
      } else {
        // Cover the panel, keeping the bottom of the painting in view.
        final s = max(r.width / art.width, r.height / art.height);
        final sw = r.width / s, sh = r.height / s;
        canvas.drawImageRect(
            art,
            Rect.fromLTWH((art.width - sw) / 2, art.height - sh, sw, sh),
            r,
            _img);
      }
      // Lands not yet reached lie under a veil; it lifts as you cross in.
      var veil = a > reached ? 0.55 : 0.0;
      if (a == reached && from ~/ duelsPerAct < a) veil = 0.55 * (1 - t);
      if (allDone) veil = 0;
      if (veil > 0) {
        canvas.drawRect(r, _fill..color = Pal.paper.withValues(alpha: veil));
      }
      canvas.restore();
      canvas.drawRRect(
          rr.deflate(0.6),
          _line
            ..strokeWidth = 1.2
            ..color = Pal.ink.withValues(alpha: 0.75));
      _label(canvas, biomeNames[a], r.topLeft + const Offset(7, 5));
    }

    // The trail: a dashed line through all nine stops.
    _line
      ..strokeWidth = 1.4
      ..color = Pal.ink.withValues(alpha: 0.7);
    for (var i = 0; i < runLength - 1; i++) {
      final a = stop(i), b = stop(i + 1);
      final len = (b - a).distance, dir = (b - a) / len;
      for (var d = 9.0; d < len - 9; d += 8) {
        canvas.drawLine(a + dir * d, a + dir * min(d + 4, len - 9), _line);
      }
    }

    final arriving = t >= 1;
    for (var i = 0; i < runLength; i++) {
      final boss = ladder[i].boss;
      final here = i == at && arriving && !allDone;
      final done = allDone || i < at;
      var r = boss ? 10.0 : 7.0;
      if (here) r *= 1 + 0.25 * sin(pi * pulse);
      final c = stop(i);
      canvas.drawCircle(
          c,
          r,
          _fill
            ..color = done
                ? Pal.teal
                : here
                    ? Pal.gold
                    : Pal.paper);
      canvas.drawCircle(
          c,
          r,
          _line
            ..strokeWidth = here ? 2.4 : (boss ? 2 : 1.4)
            ..color =
                (here && fallen) || boss ? darken(Pal.blood, 0.2) : Pal.ink);
      if (done) {
        canvas.drawCircle(
            c + Offset(-r * 0.3, -r * 0.3), 1.5, _fill..color = Pal.glow);
      }
      if (i == runLength - 1) {
        _star(canvas, c, 5, done ? Pal.glow : Pal.gold);
      } else if (boss && !(i == at)) {
        // A little pointed hat marks a boss.
        final hat = Path()
          ..moveTo(c.dx - 5, c.dy - r - 2)
          ..lineTo(c.dx + 1, c.dy - r - 12)
          ..lineTo(c.dx + 5, c.dy - r - 2)
          ..close();
        canvas.drawPath(hat, _fill..color = darken(Pal.blood, 0.2));
      }
    }

    // The player's wizard, standing on the current stop or walking to it.
    final a = stop(from), b = stop(at);
    final pos = Offset.lerp(a, b, t)! + Offset(0, -6 * sin(pi * t));
    final box = Rect.fromCenter(
        center: pos + Offset(0, -(allDone ? 12 : 9) - 15),
        width: 30,
        height: 30);
    final me = Art.of('wiz_player');
    if (me != null) {
      Art.contain(canvas, me, box);
    } else {
      canvas.drawCircle(box.center, 9, _fill..color = Pal.teal);
      canvas.drawCircle(
          box.center,
          9,
          _line
            ..strokeWidth = 1.4
            ..color = Pal.ink);
    }
  }

  void _label(Canvas canvas, String text, Offset at) {
    final tp = TextPainter(
        text: TextSpan(text: text, style: ink(13, italic: true)),
        textDirection: TextDirection.ltr)
      ..layout();
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(at.dx, at.dy, tp.width + 12, tp.height + 2),
            const Radius.circular(9)),
        _fill..color = Pal.paper.withValues(alpha: 0.7));
    tp.paint(canvas, at + const Offset(6, 1));
  }

  void _star(Canvas canvas, Offset c, double r, Color color) {
    final p = Path();
    for (var k = 0; k < 10; k++) {
      final a = -pi / 2 + k * pi / 5, rr = k.isEven ? r : r * 0.45;
      final q = c + Offset(cos(a), sin(a)) * rr;
      k == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    canvas.drawPath(p..close(), _fill..color = color);
  }

  @override
  bool shouldRepaint(_TrailPainter old) =>
      old.t != t ||
      old.pulse != pulse ||
      old.at != at ||
      old.fallen != fallen ||
      old.allDone != allDone;
}

/// The trail in miniature: nine dots, for places with no room for the strip.
class MiniTrail extends StatelessWidget {
  const MiniTrail(this.run, {super.key});
  final RunState run;
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < runLength; i++)
            Padding(
              padding: EdgeInsets.only(
                  left: i == 0 ? 0 : (i % duelsPerAct == 0 ? 10 : 4)),
              child: Container(
                width: run.rivalAt(i).boss ? 11 : 8,
                height: run.rivalAt(i).boss ? 11 : 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= run.rivalIndex ? Pal.teal : Pal.paper,
                  border: Border.all(
                      color: run.rivalAt(i).boss
                          ? darken(Pal.blood, 0.2)
                          : Pal.ink,
                      width: 1.2),
                ),
              ),
            ),
        ],
      );
}

/// A faint wash of the land's colour along the top and bottom of a screen.
class BiomeTint extends StatelessWidget {
  const BiomeTint(this.biome, {super.key});
  final int biome;
  @override
  Widget build(BuildContext context) {
    final c = biomeLooks[biome].tint;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [
                0,
                0.2,
                0.8,
                1
              ],
              colors: [
                c.withValues(alpha: 0.16),
                c.withValues(alpha: 0),
                c.withValues(alpha: 0),
                c.withValues(alpha: 0.16),
              ]),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
