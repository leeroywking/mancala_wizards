/// Soft watercolour spell effects for the duel board: pigment blooms, sowing
/// ribbons, twinkles, capture swirls, strike bolts, drifting motes and the
/// gathering storm.
///
/// Everything here is procedural, time-based and bounded: one fixed pool of
/// particles (the oldest is overwritten when it is full), shared paints, and
/// positions worked out in closed form from each particle's age. Nothing here
/// reads or delays the game; the board just tells it what happened.
library;

import 'dart:math';
import 'dart:ui';

import '../watercolor.dart';

enum _Kind { bloom, speck, star, orbit, swirl, ribbon, bolt }

class _P {
  _Kind kind = _Kind.bloom;
  bool live = false;
  double age = 0, life = 1;
  double ax = 0, ay = 0, bx = 0, by = 0, cx = 0, cy = 0;
  double size = 1, seed = 0;
  double draw = 0.14; // ribbons: seconds to paint the stroke on
  bool accel = false; // ribbons: follow a bolt's gathering pace
  Color color = Pal.gold;
}

double _easeOut(double t) => 1 - (1 - t) * (1 - t);
double _easeInOut(double t) => t * t * (3 - 2 * t);
double _bez(double a, double c, double b, double t) =>
    (1 - t) * (1 - t) * a + 2 * (1 - t) * t * c + t * t * b;

const _glint = Color(0xFFFFF4CF);
const _slate = Color(0xFF7C82A0);

class SpellFx {
  SpellFx() {
    for (var i = 0; i < _blobs.length; i++) {
      _blobs[i] = blob(Offset.zero, 1, 1, 200 + i * 7, wobble: 0.16);
    }
    for (var i = 0; i < 10; i++) {
      final a = i / 10 * 2 * pi - pi / 2;
      final r = i.isEven ? 1.0 : 0.36;
      i == 0
          ? _star.moveTo(cos(a) * r, sin(a) * r)
          : _star.lineTo(cos(a) * r, sin(a) * r);
    }
    _star.close();
  }

  static const _cap = 200;
  final _pool = List.generate(_cap, (_) => _P(), growable: false);
  int _next = 0;
  int _liveCount = 0;
  final _rng = Random(7);

  final _blobs = List<Path>.filled(4, Path());
  final _star = Path();
  final _scratch = Path();
  final _fill = Paint()..isAntiAlias = true;
  final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  double _time = 0;
  double _w = 100, _h = 100;
  Rect _body = Rect.zero;

  // Board shake after a heavy strike lands.
  double _shakeIn = -1, _shakeT = 0, _shakeAmp = 0;

  // Storm.
  double _stormPulse = 0;
  int _boltCycle = 0;
  bool _newBolt = false;
  final _lightning = Path();
  double _flashT = 0;

  /// How many particles are alive (for tests and tuning).
  int get liveCount => _liveCount;

  void resize(double w, double h, Rect body) {
    _w = w;
    _h = h;
    _body = body;
  }

  void update(double dt) {
    if (dt <= 0) return;
    _time += dt;
    var n = 0;
    for (final p in _pool) {
      if (!p.live) continue;
      p.age += dt;
      if (p.age >= p.life) {
        p.live = false;
      } else {
        n++;
      }
    }
    _liveCount = n;
    if (_shakeIn >= 0) {
      _shakeIn -= dt;
      if (_shakeIn < 0) _shakeT = 0.38;
    } else if (_shakeT > 0) {
      _shakeT = max(0, _shakeT - dt);
    }
    if (_stormPulse > 0) _stormPulse = max(0, _stormPulse - dt / 1.4);
    if (_flashT > 0) _flashT = max(0, _flashT - dt);
  }

  /// A few pixels of settle after a big hit; zero almost always.
  Offset get shake {
    if (_shakeT <= 0 || _shakeIn >= 0) return Offset.zero;
    final k = _shakeT / 0.38;
    final a = _shakeAmp * k * k;
    return Offset(sin(_time * 46) * a, cos(_time * 39) * a * 0.7);
  }

  _P _spawn(_Kind kind, double life, Color color,
      {double delay = 0, double size = 1}) {
    final p = _pool[_next];
    _next = (_next + 1) % _cap;
    p
      ..kind = kind
      ..live = true
      ..age = -delay
      ..life = life
      ..color = color
      ..size = size
      ..seed = _rng.nextDouble() * 2 * pi;
    return p;
  }

  /// Seconds from a strike being called to its bolt landing.
  static const strikeLandsIn = 0.54;

  static Color sideColor(int side) => side == 0 ? Pal.teal : Pal.blood;

  // ---------------------------------------------------------------- triggers

  void bloom(Offset at, Color color, double size,
      {double delay = 0, double life = 0.7}) {
    _spawn(_Kind.bloom, life, color, delay: delay, size: size)
      ..ax = at.dx
      ..ay = at.dy;
  }

  void specks(Offset at, Color color, int count,
      {double spread = 24, double lift = 10, double delay = 0, Offset? push}) {
    for (var i = 0; i < count; i++) {
      final a = _rng.nextDouble() * 2 * pi;
      final d = spread * (0.35 + 0.65 * _rng.nextDouble());
      _spawn(_Kind.speck, 0.55 + _rng.nextDouble() * 0.4, color,
          delay: delay, size: 1.6 + _rng.nextDouble() * 1.6)
        ..ax = at.dx
        ..ay = at.dy
        ..bx = at.dx + cos(a) * d + (push?.dx ?? 0)
        ..by = at.dy + sin(a) * d * 0.8 + (push?.dy ?? 0)
        ..cy = lift;
    }
  }

  void stars(Offset at, Color color, int count,
      {double spread = 26,
      double lift = 14,
      double delay = 0,
      double size = 6}) {
    for (var i = 0; i < count; i++) {
      final a = _rng.nextDouble() * 2 * pi;
      final d = spread * (0.4 + 0.6 * _rng.nextDouble());
      _spawn(_Kind.star, 0.7 + _rng.nextDouble() * 0.5, color,
          delay: delay + i * 0.03, size: size * (0.7 + 0.6 * _rng.nextDouble()))
        ..ax = at.dx + cos(a) * d * 0.3
        ..ay = at.dy + sin(a) * d * 0.3
        ..bx = at.dx + cos(a) * d
        ..by = at.dy + sin(a) * d * 0.8
        ..cy = lift;
    }
  }

  /// Stones lifted out of a pit.
  void pickup(Offset at, int side, double pitR) {
    bloom(at, lighten(sideColor(side), 0.25), pitR * 1.25, life: 0.6);
    specks(at, lighten(sideColor(side), 0.5), 5, spread: pitR, lift: 16);
  }

  /// One stone sown: a ribbon of wash from the last spot, a puff where it
  /// lands, and a twinkle if it lands in a store.
  void sow(Offset from, Offset to, int side, double pitR, bool intoStore,
      {double landIn = 0.08}) {
    final col = sideColor(side);
    final d = (to - from).distance;
    final up = from.dy == to.dy ? -min(pitR * 1.1, d * 0.4) : 0.0;
    final out = from.dy == to.dy ? 0.0 : (to.dx < _w / 2 ? -1 : 1) * d * 0.12;
    _spawn(_Kind.ribbon, 0.62, col, size: max(4, pitR * 0.2))
      ..draw = 0.14
      ..accel = false
      ..ax = from.dx
      ..ay = from.dy
      ..bx = to.dx
      ..by = to.dy
      ..cx = (from.dx + to.dx) / 2 + out
      ..cy = (from.dy + to.dy) / 2 + up;
    bloom(to, lighten(col, 0.2), pitR * (intoStore ? 0.95 : 0.8),
        delay: landIn, life: 0.5);
    specks(to, lighten(col, 0.55), 2, spread: pitR * 0.7, delay: landIn);
    if (intoStore) {
      stars(to, Pal.gold, 2, spread: pitR * 0.8, delay: landIn);
    }
  }

  /// Stones pulled out of two facing pits and spiralled home.
  void capture(Offset landed, Offset taken, Offset store, int side, int count,
      double pitR) {
    final col = sideColor(side);
    bloom(taken, lighten(col, 0.1), pitR * 1.5, life: 0.8);
    bloom(landed, lighten(col, 0.3), pitR * 1.1, life: 0.6);
    _spawn(_Kind.ribbon, 0.95, col, size: max(5, pitR * 0.26))
      ..draw = 0.5
      ..accel = false
      ..ax = taken.dx
      ..ay = taken.dy
      ..bx = store.dx
      ..by = store.dy
      ..cx = (taken.dx + store.dx) / 2
      ..cy = (taken.dy + store.dy) / 2 - pitR * 0.5;
    final n = (4 + count).clamp(5, 12);
    for (var i = 0; i < n; i++) {
      final src = i.isEven ? taken : landed;
      _spawn(_Kind.swirl, 0.62 + _rng.nextDouble() * 0.2,
          i % 3 == 0 ? Pal.gold : lighten(col, 0.35),
          delay: i * 0.035, size: 3.2 + _rng.nextDouble() * 2)
        ..ax = src.dx
        ..ay = src.dy
        ..bx = store.dx
        ..by = store.dy
        ..cx = pitR * (0.7 + 0.5 * _rng.nextDouble());
    }
    bloom(store, Pal.gold, pitR * 1.2, delay: 0.55, life: 0.6);
    stars(store, Pal.gold, 3, spread: pitR, delay: 0.55);
  }

  /// A swept or scattered stone drifting from one spot to another.
  void drift(Offset from, Offset to, Color color, double radius,
      {double delay = 0}) {
    _spawn(_Kind.swirl, 0.8, color, delay: delay, size: 4)
      ..ax = from.dx
      ..ay = from.dy
      ..bx = to.dx
      ..by = to.dy
      ..cx = radius;
  }

  /// A slow ring of stars around a store: go again.
  void extraTurn(Offset store, double rx, double ry) {
    bloom(store, Pal.gold, max(rx, ry) * 0.9, life: 0.9);
    const n = 7;
    for (var i = 0; i < n; i++) {
      _spawn(_Kind.orbit, 1.25, Pal.gold, delay: i * 0.025, size: 8)
        ..ax = store.dx
        ..ay = store.dy
        ..cx = rx
        ..cy = ry
        ..seed = i / n * 2 * pi;
    }
  }

  /// The strike itself: a comet of pigment from the striker's store, along
  /// the rim, off toward the struck wizard's bar ([side] 0 strikes upward).
  void strike(Offset from, int side, int dmg) {
    final col = sideColor(side);
    final k = min(dmg, 60) / 60.0;
    final to = Offset(_w * 0.27, side == 0 ? -14 : _h + 14);
    final edge = side == 0 ? _body.top + 6 : _body.bottom - 6;
    const flight = 0.48;
    bloom(from, lighten(col, 0.2), 22 + 22 * k, life: 0.6);
    stars(from, Pal.gold, 2 + (k * 3).round(), spread: 22);
    // The brushstroke the bolt leaves behind on the wood.
    _spawn(_Kind.ribbon, flight + 0.75, col, delay: 0.06, size: 4 + 7 * k)
      ..draw = flight
      ..accel = true
      ..ax = from.dx
      ..ay = from.dy
      ..bx = to.dx
      ..by = to.dy
      ..cx = from.dx + (to.dx - from.dx) * (side == 0 ? 0.25 : 0.9)
      ..cy = edge;
    for (var i = 0; i < 2; i++) {
      // A bright head with a slower, fatter tail of wash behind it.
      _spawn(_Kind.bolt, flight + i * 0.07, col,
          delay: 0.06 + i * 0.05, size: (7 + 12 * k) * (i == 0 ? 1 : 0.7))
        ..ax = from.dx
        ..ay = from.dy
        ..bx = to.dx
        ..by = to.dy
        ..cx = from.dx + (to.dx - from.dx) * (side == 0 ? 0.25 : 0.9)
        ..cy = edge
        ..seed = i.toDouble();
    }
    const hit = flight + 0.06;
    final at = Offset(to.dx, side == 0 ? -8 : _h + 8);
    final inward = Offset(0, side == 0 ? 22 + 18 * k : -22 - 18 * k);
    bloom(at, col, 30 + 50 * k, delay: hit, life: 0.95);
    bloom(at, lighten(col, 0.45), 16 + 28 * k, delay: hit + 0.07, life: 0.7);
    specks(at, lighten(col, 0.3), 6 + (k * 10).round(),
        spread: 26 + 40 * k, lift: 0, delay: hit, push: inward);
    stars(at + inward, Pal.gold, 1 + (k * 4).round(),
        spread: 20 + 30 * k, delay: hit);
    if (dmg >= 12) {
      _shakeIn = hit;
      _shakeAmp = min(4.5, 1.2 + dmg / 18);
    }
  }

  /// A cast spell: a bloom of its colour and a scatter of twinkles.
  void spell(Offset at, Color color, double pitR) {
    bloom(at, color, pitR * 1.7, life: 0.9);
    bloom(at, lighten(color, 0.5), pitR * 1.0, delay: 0.1, life: 0.7);
    stars(at, lighten(color, 0.3), 5, spread: pitR * 1.4, size: 7);
    specks(at, lighten(color, 0.5), 6, spread: pitR * 1.5, lift: 18);
  }

  /// The storm swells: clouds puff up and one soft flicker of lightning.
  void stormGrows() {
    _stormPulse = 1;
    _flashT = 0.3;
    _newBolt = true;
  }

  /// A rising scatter of stars over the winner's store.
  void win(Offset store, int side) {
    bloom(store, Pal.gold, 60, life: 1.2);
    stars(store, Pal.gold, 10, spread: 70, lift: 40, size: 9);
    stars(store, lighten(sideColor(side), 0.3), 6, spread: 60, lift: 30);
  }

  // ---------------------------------------------------------------- painting

  /// Pigment soaking into the wood: drawn before the stones.
  void paintUnder(Canvas canvas) {
    for (final p in _pool) {
      if (p.live && p.age >= 0 && p.kind == _Kind.bloom) _bloom(canvas, p);
    }
  }

  /// Light in the air: drawn over the stones, under the numbers.
  void paintOver(Canvas canvas) {
    for (final p in _pool) {
      if (!p.live || p.age < 0) continue;
      final t = p.age / p.life;
      switch (p.kind) {
        case _Kind.bloom:
          break;
        case _Kind.speck:
          final e = _easeOut(t);
          _mote(
              canvas,
              p.ax + (p.bx - p.ax) * e,
              p.ay + (p.by - p.ay) * e - p.cy * t,
              p.size * (1 - 0.5 * t),
              p.color,
              sin(pi * min(1, t * 1.15 + 0.12)));
        case _Kind.star:
          final e = _easeOut(t);
          star(
              canvas,
              p.ax + (p.bx - p.ax) * e,
              p.ay + (p.by - p.ay) * e - p.cy * t,
              p.size * (0.5 + 0.5 * sin(pi * t)),
              p.color,
              sin(pi * t),
              turn: p.seed + t * 1.2);
        case _Kind.orbit:
          final a = p.seed + _easeOut(t) * 3.4;
          final k = sin(pi * t);
          star(canvas, p.ax + cos(a) * p.cx, p.ay + sin(a) * p.cy,
              p.size * (0.55 + 0.45 * k), p.color, min(1, k * 1.6),
              turn: a * 0.6);
        case _Kind.swirl:
          for (var j = 0; j < 3; j++) {
            final u = t - j * 0.05;
            if (u < 0) break;
            final e = _easeInOut(u);
            final a = p.seed + u * 7.5;
            final r = p.cx * sin(pi * u);
            _mote(
                canvas,
                p.ax + (p.bx - p.ax) * e + cos(a) * r,
                p.ay + (p.by - p.ay) * e + sin(a) * r * 0.7,
                p.size * (1 - j * 0.25),
                p.color,
                (1 - j * 0.3) * min(1, (1 - u) * 4));
          }
        case _Kind.ribbon:
          _ribbon(canvas, p, t);
        case _Kind.bolt:
          _bolt(canvas, p, t);
      }
    }
  }

  void _bloom(Canvas canvas, _P p) {
    final t = p.age / p.life;
    final r = p.size * (0.3 + 0.7 * _easeOut(t));
    final fade = (1 - t) * min(1.0, 1.6 * (1 - t));
    canvas.save();
    canvas.translate(p.ax, p.ay);
    canvas.rotate(p.seed);
    canvas.scale(r, r * 0.92);
    final path = _blobs[(p.seed * 10).floor() % _blobs.length];
    canvas.drawPath(
        path, _fill..color = p.color.withValues(alpha: 0.42 * fade));
    // Pigment pools at the wet edge.
    canvas.drawPath(
        path,
        _stroke
          ..strokeWidth = 1.8 / r
          ..color = darken(p.color, 0.18).withValues(alpha: 0.55 * fade));
    canvas.restore();
  }

  void _mote(Canvas canvas, double x, double y, double r, Color c, double a) {
    if (a <= 0.01) return;
    final at = Offset(x, y);
    canvas.drawCircle(
        at, r * 2.6, _fill..color = c.withValues(alpha: 0.16 * a));
    canvas.drawCircle(at, r, _fill..color = c.withValues(alpha: 0.85 * a));
    canvas.drawCircle(
        at, r * 0.45, _fill..color = _glint.withValues(alpha: 0.9 * a));
  }

  /// A small hand-inked twinkle. Public so the board can use it for hints.
  void star(Canvas canvas, double x, double y, double r, Color c, double a,
      {double turn = 0}) {
    if (a <= 0.01 || r <= 0.2) return;
    canvas.drawCircle(Offset(x, y), r * 1.8,
        _fill..color = _glint.withValues(alpha: 0.28 * a));
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(turn);
    canvas.scale(r);
    canvas.drawPath(
        _star, _fill..color = Color.lerp(c, _glint, 0.6)!.withValues(alpha: a));
    canvas.drawPath(
        _star,
        _stroke
          ..strokeWidth = 0.9 / r
          ..color = darken(c, 0.4).withValues(alpha: 0.8 * a));
    canvas.restore();
  }

  /// A soft halo, e.g. behind a rune.
  void glow(Canvas canvas, Offset at, double r, Color c, double a) {
    canvas.drawCircle(at, r, _fill..color = c.withValues(alpha: 0.14 * a));
    canvas.drawCircle(
        at, r * 0.72, _fill..color = c.withValues(alpha: 0.2 * a));
  }

  void _ribbon(Canvas canvas, _P p, double t) {
    var head = min(1.0, p.age / p.draw);
    if (p.accel) head = head * head * (0.6 + 0.4 * head);
    final tail =
        ((p.age - p.draw - 0.06) / (p.life - p.draw - 0.12)).clamp(0.0, 1.0);
    if (head - tail < 0.02) return;
    final fade = 1 - t * t;
    _scratch.reset();
    const steps = 8;
    for (var i = 0; i <= steps; i++) {
      final u = tail + (head - tail) * i / steps;
      final x = _bez(p.ax, p.cx, p.bx, u), y = _bez(p.ay, p.cy, p.by, u);
      i == 0 ? _scratch.moveTo(x, y) : _scratch.lineTo(x, y);
    }
    canvas.drawPath(
        _scratch,
        _stroke
          ..strokeWidth = p.size * 1.7
          ..color = p.color.withValues(alpha: 0.2 * fade));
    canvas.drawPath(
        _scratch,
        _stroke
          ..strokeWidth = p.size * 0.8
          ..color = lighten(p.color, 0.3).withValues(alpha: 0.5 * fade));
    canvas.drawPath(
        _scratch,
        _stroke
          ..strokeWidth = p.size * 0.25
          ..color = _glint.withValues(alpha: 0.75 * fade));
    if (head < 1 && !p.accel) {
      _mote(canvas, _bez(p.ax, p.cx, p.bx, head), _bez(p.ay, p.cy, p.by, head),
          p.size * 0.6, lighten(p.color, 0.4), 1);
    }
  }

  void _bolt(Canvas canvas, _P p, double t) {
    final u0 = t * t * (0.6 + 0.4 * t); // gathers, then flies
    final lead = p.seed < 0.5;
    const n = 14;
    for (var j = n - 1; j >= 0; j--) {
      final u = u0 - j * 0.019;
      if (u < 0) continue;
      final k = 1 - j / n;
      final wob = sin(u * 16 + p.seed * 3) * p.size * 0.25 * (1 - k);
      final at = Offset(
          _bez(p.ax, p.cx, p.bx, u) + wob, _bez(p.ay, p.cy, p.by, u) + wob);
      canvas.drawCircle(at, p.size * (0.5 + 0.9 * k),
          _fill..color = p.color.withValues(alpha: 0.07 + 0.2 * k * k));
      if (j == 0) {
        canvas.drawCircle(
            at,
            p.size * 1.4,
            _stroke
              ..strokeWidth = 1.4
              ..color = darken(p.color, 0.2).withValues(alpha: 0.4));
        if (lead) {
          canvas.drawCircle(at, p.size * 0.8,
              _fill..color = lighten(p.color, 0.45).withValues(alpha: 0.9));
          star(canvas, at.dx, at.dy, p.size * 0.95, Pal.gold, 1, turn: t * 5);
        }
      }
    }
  }

  // ----------------------------------------------------------------- ambient

  static const _moteCount = 12;

  /// Fireflies of warm light wandering over the board.
  void paintMotes(Canvas canvas) {
    for (var i = 0; i < _moteCount; i++) {
      final f1 = 0.05 + 0.011 * i, f2 = 0.043 + 0.009 * ((i * 5) % 7);
      final x = _w * (0.5 + 0.47 * sin(_time * f1 + i * 2.4)) +
          6 * sin(_time * 0.9 + i);
      final y = _h * (0.5 + 0.44 * sin(_time * f2 + i * 4.1)) +
          5 * cos(_time * 0.7 + i * 1.7);
      final tw = 0.5 + 0.5 * sin(_time * (1.1 + 0.13 * i) + i * 2.1);
      final a = 0.2 + 0.6 * tw * tw;
      final at = Offset(x, y);
      canvas.drawCircle(
          at, 8, _fill..color = _glint.withValues(alpha: 0.12 * a));
      canvas.drawCircle(
          at, 4, _fill..color = _glint.withValues(alpha: 0.26 * a));
      canvas.drawCircle(
          at, 1.7, _fill..color = _glint.withValues(alpha: 0.95 * a));
    }
  }

  static const _puffs = <List<double>>[
    // dx, dy, r in units of the cloud's size, measured from its corner.
    [0.34, 0.36, 0.34],
    [0.76, 0.30, 0.28],
    [1.14, 0.26, 0.20],
    [0.24, 0.74, 0.22],
    [0.58, 0.54, 0.24],
  ];

  /// The storm: clouds gathering in the corners, a cool tint creeping round
  /// the rim, and now and then a faint flicker. [level] is the storm count.
  void paintStorm(Canvas canvas, int level, Path rim) {
    if (level <= 0 && _stormPulse <= 0) return;
    final l = min(level, 5);
    final swell = 1 + 0.22 * sin(pi * _stormPulse);
    canvas.drawPath(
        rim,
        _stroke
          ..strokeWidth = 8 + 2.0 * l
          ..color = _slate.withValues(alpha: 0.04 + 0.02 * l));
    final unit = min(_h * 0.3, _w * 0.1) * (0.6 + 0.08 * l) * swell;
    final alpha = 0.2 + 0.035 * l;
    final corners = l >= 2 ? 4 : 2;
    for (var c = 0; c < corners; c++) {
      final right = c.isOdd, low = c >= 2;
      final sx = right ? -1.0 : 1.0, sy = low ? -1.0 : 1.0;
      final ox = (right ? _w : 0.0) + sin(_time * 0.31 + c * 1.9) * 5;
      final oy = (low ? _h : 0.0) + cos(_time * 0.27 + c) * 2;
      final size = unit * (low ? 0.8 : 1);
      for (var i = 0; i < _puffs.length; i++) {
        final q = _puffs[i];
        final r = q[2] * size * (1 + 0.05 * sin(_time * 0.8 + i * 1.3 + c));
        canvas.save();
        canvas.translate(ox + sx * q[0] * size, oy + sy * q[1] * size);
        canvas.rotate(i * 1.1 + c);
        canvas.scale(r * 1.15, r);
        final path = _blobs[(i + c) % _blobs.length];
        canvas.drawPath(
            path,
            _fill
              ..color = Color.lerp(_slate, _glint, _flashT > 0 ? 0.35 : 0)!
                  .withValues(alpha: alpha));
        canvas.drawPath(
            path,
            _stroke
              ..strokeWidth = 1.6 / r
              ..color = darken(_slate, 0.2).withValues(alpha: alpha * 0.55));
        canvas.restore();
      }
    }
    _paintLightning(canvas, l, unit);
  }

  void _paintLightning(Canvas canvas, int l, double unit) {
    // A flicker every several seconds once the storm has grown twice, and
    // one whenever it grows.
    if (l >= 2) {
      final cycle = (_time / (8.5 - l)).floor();
      if (cycle != _boltCycle) {
        _boltCycle = cycle;
        _flashT = 0.3;
        _newBolt = true;
      }
    }
    if (_flashT <= 0) return;
    if (_newBolt) {
      _newBolt = false;
      final right = _rng.nextBool();
      var x = right ? _w - unit * 0.6 : unit * 0.6;
      var y = unit * 0.35;
      _lightning.reset();
      _lightning.moveTo(x, y);
      for (var i = 0; i < 4; i++) {
        x += (right ? -1 : 1) * unit * (i.isEven ? 0.22 : -0.08);
        y += unit * 0.2;
        _lightning.lineTo(x, y);
      }
    }
    final k = _flashT / 0.3;
    final a = (0.5 + 0.5 * sin(k * 19)) * k;
    canvas.drawPath(
        _lightning,
        _stroke
          ..strokeWidth = 7
          ..color = _glint.withValues(alpha: 0.22 * a));
    canvas.drawPath(
        _lightning,
        _stroke
          ..strokeWidth = 2
          ..color = _glint.withValues(alpha: 0.9 * a));
  }
}
