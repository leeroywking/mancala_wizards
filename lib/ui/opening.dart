/// The opening: a few seconds that say what this game is. Ordinary folk
/// play mancala; wizards play it differently. Then the title screen.
/// A tap skips it.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../game/feel.dart';
import 'art.dart';
import 'watercolor.dart';
import 'widgets.dart';

class OpeningScene extends StatefulWidget {
  const OpeningScene({super.key, required this.onDone});
  final VoidCallback onDone;

  /// How long the opening runs if it is not skipped.
  static const length = Duration(milliseconds: 7000);

  @override
  State<OpeningScene> createState() => _OpeningState();
}

class _OpeningState extends State<OpeningScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t;
  int _cue = 0;
  bool _done = false;

  // Seconds into the opening, and the sound to play then.
  static const _cues = [
    (0.7, 'tap'),
    (1.5, 'tap'),
    (2.7, 'spell'),
    (3.3, 'extra'),
    (4.4, 'capture'),
  ];

  @override
  void initState() {
    super.initState();
    _t = AnimationController(vsync: this, duration: OpeningScene.length)
      ..addListener(_tick)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _finish();
      })
      ..forward();
  }

  void _tick() {
    final sec = _t.value * OpeningScene.length.inMilliseconds / 1000;
    while (_cue < _cues.length && sec >= _cues[_cue].$1) {
      feel.play(_cues[_cue].$2);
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
            painter: _OpeningPainter(
                _t.value * OpeningScene.length.inMilliseconds / 1000),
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
  _OpeningPainter(this.sec);
  final double sec;

  static final _fill = Paint();
  static final _img = Paint()..filterQuality = FilterQuality.medium;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(box, _fill..color = Pal.paper);

    // Scene one: a quiet game. Scene two blooms out of it.
    final toMagic = _ramp(sec, 2.6, 3.3);
    final out = _ramp(sec, 6.2, 7.0);
    if (toMagic < 1) {
      _scene(canvas, box, 'intro_plain', 1 + 0.05 * sec / 3, 1);
    }
    if (toMagic > 0) {
      _scene(canvas, box, 'intro_wizard', 1.1 - 0.1 * _ramp(sec, 2.6, 6.2),
          toMagic);
    }

    // The change of scene: a wash of pale light and a ring of stars.
    final flash = sin(pi * _ramp(sec, 2.5, 3.5));
    if (flash > 0.01) {
      canvas.drawRect(
          box, _fill..color = Pal.glow.withValues(alpha: 0.7 * flash));
    }
    if (sec > 2.6 && sec < 6.4) {
      final rnd = Random(11);
      final grow = _ramp(sec, 2.6, 3.6);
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

    final first = _ramp(sec, 0.3, 0.9) * (1 - _ramp(sec, 2.3, 2.7));
    final second = _ramp(sec, 3.3, 3.9) * (1 - out);
    _caption(canvas, size, 'Most folk play mancala.', first, false);
    _caption(canvas, size, 'Wizards play it differently.', second, true);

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
            style: ink(grand ? 34 : 26,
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
  bool shouldRepaint(_OpeningPainter old) => old.sec != sec;
}
