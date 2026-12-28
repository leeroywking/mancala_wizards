/// Cutscenes: a few seconds of paintings and captions. The first says what
/// this game is: ordinary folk play mancala; wizards play it differently.
/// A tap skips any of them.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../game/feel.dart';
import 'art.dart';
import 'watercolor.dart';
import 'widgets.dart';

/// One painting and the words shown over it.
typedef Beat = (String art, String caption);

/// A short run of beats with a few sounds, played by [OpeningScene].
class Cutscene {
  const Cutscene(this.title, this.beats, [this.cues = const []]);
  final String title;
  final List<Beat> beats;

  /// Seconds in, and the sound to play then.
  final List<(double, String)> cues;

  /// Seconds each beat is on screen, and the fade to paper at the end.
  static const beat = 3.1, fade = 0.8;

  Duration get length =>
      Duration(milliseconds: ((beats.length * beat + fade) * 1000).round());
}

/// What plays before the title on the first journey.
const openingScene = Cutscene('Wizards play it differently', [
  ('intro_plain', 'Most folk play mancala.'),
  ('intro_wizard', 'Wizards play it differently.'),
], [
  (0.7, 'tap'),
  (1.5, 'tap'),
  (2.7, 'spell'),
  (3.3, 'extra'),
  (4.4, 'capture'),
]);

class OpeningScene extends StatefulWidget {
  const OpeningScene(
      {super.key, required this.onDone, this.scene = openingScene});
  final VoidCallback onDone;
  final Cutscene scene;

  /// How long the first opening runs if it is not skipped.
  static const length = Duration(milliseconds: 7000);

  @override
  State<OpeningScene> createState() => _OpeningState();
}

class _OpeningState extends State<OpeningScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t;
  int _cue = 0;
  bool _done = false;

  Cutscene get _scene => widget.scene;
  double get _sec => _t.value * _scene.length.inMilliseconds / 1000;

  @override
  void initState() {
    super.initState();
    _t = AnimationController(vsync: this, duration: _scene.length)
      ..addListener(_tick)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _finish();
      })
      ..forward();
  }

  void _tick() {
    final cues = _scene.cues;
    while (_cue < cues.length && _sec >= cues[_cue].$1) {
      feel.play(cues[_cue].$2);
      _cue++;
    }
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const Key('opening'),
        behavior: HitTestBehavior.opaque,
        onTap: _finish,
        child: AnimatedBuilder(
          animation: _t,
          builder: (context, _) => CustomPaint(
            size: Size.infinite,
            painter: _OpeningPainter(_scene, _sec),
          ),
        ),
      );
}

/// 0 below [a], 1 above [b], smooth between.
double _ramp(double x, double a, double b) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

class _OpeningPainter extends CustomPainter {
  _OpeningPainter(this.scene, this.sec);
  final Cutscene scene;
  final double sec;

  static final _fill = Paint();
  static final _img = Paint()..filterQuality = FilterQuality.medium;

  @override
  void paint(Canvas canvas, Size size) {
    const b = Cutscene.beat;
    final beats = scene.beats;
    final total = beats.length * b + Cutscene.fade;
    final box = Offset.zero & size;
    canvas.drawRect(box, _fill..color = Pal.paper);
    final out = _ramp(sec, total - Cutscene.fade, total);

    // Each painting stays for its run of beats, drifting slowly, and the
    // next one blooms out of it in a wash of pale light.
    var flash = 0.0, starsFrom = -1.0, shot = 0;
    for (var i = 0; i < beats.length; i++) {
      if (i > 0 && beats[i].$1 == beats[i - 1].$1) continue;
      var end = i + 1;
      while (end < beats.length && beats[end].$1 == beats[i].$1) {
        end++;
      }
      final from = i * b, to = end * b;
      final alpha = i == 0 ? 1.0 : _ramp(sec, from - 0.5, from + 0.2);
      if (alpha > 0 && sec < to + 0.2) {
        final drift = ((sec - from) / (to - from)).clamp(0.0, 1.0);
        _scene(canvas, box, beats[i].$1,
            shot.isEven ? 1 + 0.06 * drift : 1.1 - 0.1 * drift, alpha);
      }
      if (i > 0) {
        flash = max(flash, sin(pi * _ramp(sec, from - 0.6, from + 0.4)));
        if (sec > from - 0.5) starsFrom = from - 0.5;
      }
      shot++;
    }
    if (flash > 0.01) {
      canvas.drawRect(
          box, _fill..color = Pal.glow.withValues(alpha: 0.7 * flash));
    }
    if (starsFrom >= 0 && sec < total - 0.6) {
      final rnd = Random(11);
      final grow = _ramp(sec, starsFrom, starsFrom + 1);
      for (var i = 0; i < 26; i++) {
        final a = rnd.nextDouble() * 2 * pi, d = 0.15 + 0.85 * rnd.nextDouble();
        final at = box.center +
            Offset(cos(a) * size.width * 0.5, sin(a) * size.height * 0.5) *
                d *
                grow;
        final tw = 0.5 + 0.5 * sin(sec * (2 + rnd.nextDouble() * 3) + i);
        _star(canvas, at, (3 + 5 * rnd.nextDouble()) * (0.6 + 0.4 * tw),
            Pal.glow.withValues(alpha: (0.35 + 0.6 * tw) * (1 - out)));
      }
    }

    for (var i = 0; i < beats.length; i++) {
      final last = i == beats.length - 1;
      final show = _ramp(sec, i * b + 0.2, i * b + 0.8) *
          (last
              ? 1 - out
              : 1 - _ramp(sec, (i + 1) * b - 0.8, (i + 1) * b - 0.4));
      _caption(canvas, size, beats[i].$2, show, last);
    }

    if (out > 0) {
      canvas.drawRect(box, _fill..color = Pal.paper.withValues(alpha: out));
    }
    if (sec < 2.4) {
      final tp = TextPainter(
          text: TextSpan(
              text: 'tap to skip',
              style: ink(12,
                  italic: true, color: Pal.ink.withValues(alpha: 0.55))),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas,
          Offset(size.width - tp.width - 14, size.height - tp.height - 8));
    }
  }

  void _scene(Canvas canvas, Rect box, String key, double zoom, double alpha) {
    final art = Art.of(key);
    if (art == null) return;
    final s = max(box.width / art.width, box.height / art.height) * zoom;
    final dst = Rect.fromCenter(
        center: box.center, width: art.width * s, height: art.height * s);
    canvas.save();
    canvas.clipRect(box);
    canvas.drawImageRect(
        art,
        Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()),
        dst,
        _img..color = Color.fromRGBO(255, 255, 255, alpha));
    canvas.restore();
  }

  void _caption(
      Canvas canvas, Size size, String text, double alpha, bool grand) {
    if (alpha <= 0.01) return;
    final tp = TextPainter(
        text: TextSpan(
            text: text,
            style: ink(text.length > 44 ? 22 : (grand ? 34 : 26),
                title: true, color: Pal.ink.withValues(alpha: alpha))),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr)
      ..layout(maxWidth: size.width - 40);
    final at = Offset((size.width - tp.width) / 2,
        size.height * 0.9 - tp.height / 2 - 6 * (1 - alpha));
    // A scrap of paper behind the words so they read on any painting.
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            (at & tp.size).inflate(grand ? 14 : 10), const Radius.circular(22)),
        _fill..color = Pal.paper.withValues(alpha: 0.86 * alpha));
    tp.paint(canvas, at);
  }

  void _star(Canvas canvas, Offset c, double r, Color color) {
    final p = Path();
    for (var k = 0; k < 8; k++) {
      final a = -pi / 2 + k * pi / 4, rr = k.isEven ? r : r * 0.35;
      final q = c + Offset(cos(a), sin(a)) * rr;
      k == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    canvas.drawPath(p..close(), _fill..color = color);
  }

  @override
  bool shouldRepaint(_OpeningPainter old) =>
      old.sec != sec || old.scene != scene;
}
