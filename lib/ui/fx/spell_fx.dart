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

import '../../game/access.dart';
import '../watercolor.dart';
import 'juice.dart';

enum _Kind {
  bloom,
  speck,
  star,
  orbit,
  swirl,
  ribbon,
  bolt,
  ring,
  splat,
  gather
}

class _P {
  _Kind kind = _Kind.bloom;
  bool live = false;
  double age = 0, life = 1;
  double ax = 0, ay = 0, bx = 0, by = 0, cx = 0, cy = 0;
  double size = 1, seed = 0;
  double draw = 0.14; // ribbons: seconds to paint the stroke on
  bool accel = false; // ribbons: follow a bolt's gathering pace
  double gain = 1; // blooms: how much pigment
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

  static const _cap = 280;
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
  double _shakeLife = 0.38, _shakeRate = 46, _shakeDip = 0;

  // Storm.
  double _stormPulse = 0;
  int _boltCycle = 0;
  bool _newBolt = false;
  final _lightning = Path();
  double _flashT = 0;

  /// Whether the storm's lightning is flickering right now.
  bool get flickering => _flashT > 0;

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
      if (_shakeIn < 0) _shakeT = _shakeLife;
    } else if (_shakeT > 0) {
      _shakeT = max(0, _shakeT - dt);
    }
    if (_stormPulse > 0) _stormPulse = max(0, _stormPulse - dt / 1.4);
    if (_flashT > 0) _flashT = max(0, _flashT - dt);
  }

  /// A few pixels of settle after a big hit; zero almost always.
  Offset get shake {
    if (_shakeT <= 0 || _shakeIn >= 0) return Offset.zero;
    final k = _shakeT / _shakeLife;
    final a = _shakeAmp * k * k;
    // A deep one also sinks the board away from the blow and lets it rise.
    final dip = _shakeDip * _shakeAmp * k * k * sin(pi * k);
    return Offset(sin(_time * _shakeRate) * a,
        cos(_time * _shakeRate * 0.85) * a * 0.7 + dip);
  }

  /// How deep the shake now pending or under way goes at its deepest, in
  /// pixels. Zero when the board is still.
  double get shakeDepth => _shakeIn >= 0 || _shakeT > 0 ? _shakeAmp : 0;

  /// Settle the board [after] seconds from now. A deeper shake is also a
  /// slower and longer one; a shallower one never cuts a deeper one short.
  void _thump(double after, double amp, {double dip = 0}) {
    // With motion reduced the board stays put; the strike still shows.
    if (access.still) return;
    if (shakeDepth > amp) return;
    final k = ((amp - 1.2) / 6).clamp(0.0, 1.0);
    _shakeIn = after;
    _shakeT = 0;
    _shakeAmp = amp;
    _shakeLife = 0.38 + 0.24 * k;
    _shakeRate = 46 - 16 * k;
    _shakeDip = dip;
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
      ..gain = 1
      ..seed = _rng.nextDouble() * 2 * pi;
    return p;
  }

  /// Seconds from a strike being called to its bolt landing.
  static const strikeLandsIn = 0.54;

  static Color sideColor(int side) => side == 0 ? Pal.teal : Pal.blood;

  // ---------------------------------------------------------------- triggers

  void bloom(Offset at, Color color, double size,
      {double delay = 0, double life = 0.7, double gain = 1}) {
    _spawn(_Kind.bloom, life, color, delay: delay, size: size)
      ..gain = gain
      ..ax = at.dx
      ..ay = at.dy;
  }

  /// A wet ring spreading through the paper to [size] across.
  void ripple(Offset at, Color color, double size,
      {double delay = 0, double life = 0.8}) {
    _spawn(_Kind.ring, life, color, delay: delay, size: size)
      ..ax = at.dx
      ..ay = at.dy;
  }

  /// Drops of ink flung from [at] that land, soak in and dry. They fall
  /// within [spread], pushed along [push].
  void splash(Offset at, Color color, int count,
      {double spread = 40, double delay = 0, Offset? push, double size = 5}) {
    for (var i = 0; i < count; i++) {
      final a = _rng.nextDouble() * 2 * pi;
      final d = spread * (0.35 + 0.65 * _rng.nextDouble());
      _spawn(_Kind.splat, 1.3 + _rng.nextDouble() * 0.7, color,
          delay: delay + i * 0.012,
          size: size * (0.6 + 0.8 * _rng.nextDouble()))
        ..ax = at.dx
        ..ay = at.dy
        ..bx = at.dx + cos(a) * d + (push?.dx ?? 0)
        ..by = at.dy + sin(a) * d * 0.7 + (push?.dy ?? 0)
        ..cy = d * 0.35;
    }
  }

  /// Motes drawn in to [at] from [radius] away, arriving [life] from now.
  void gather(Offset at, Color color, int count, double radius,
      {double life = 0.3, double delay = 0}) {
    for (var i = 0; i < count; i++) {
      final a = i / count * 2 * pi + _rng.nextDouble() * 0.5;
      final d = radius * (0.75 + 0.5 * _rng.nextDouble());
      _spawn(_Kind.gather, life, color,
          delay: delay, size: 2.4 + _rng.nextDouble() * 1.6)
        ..ax = at.dx + cos(a) * d
        ..ay = at.dy + sin(a) * d * 0.85
        ..bx = at.dx
        ..by = at.dy;
    }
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

  /// Stones pulled out of two facing pits and spiralled home. Everything
  /// grows with the size of the [haul]; a fine haul or better also splashes
  /// ink round the emptied pit and settles the board when it comes home.
  void capture(Offset landed, Offset taken, Offset store, int side, Haul haul,
      double pitR) {
    final col = sideColor(side);
    final h = haul.heft;
    final big = haul.tier != HaulTier.plain;
    final trove = haul.tier == HaulTier.trove;
    bloom(taken, lighten(col, 0.1), pitR * (1.5 + 0.9 * h), life: 0.8);
    bloom(landed, lighten(col, 0.3), pitR * (1.1 + 0.4 * h), life: 0.6);
    final wide = max(5.0, pitR * 0.26) * (1 + 0.9 * h);
    for (var i = 0; i < (big ? 2 : 1); i++) {
      // A second stroke, bowed the other way, for a fine haul.
      _spawn(_Kind.ribbon, 0.95, i == 0 ? col : Pal.gold,
          delay: i * 0.08, size: wide * (i == 0 ? 1 : 0.6))
        ..draw = 0.5
        ..accel = false
        ..ax = taken.dx
        ..ay = taken.dy
        ..bx = store.dx
        ..by = store.dy
        ..cx = (taken.dx + store.dx) / 2
        ..cy = (taken.dy + store.dy) / 2 + pitR * (i == 0 ? -0.5 : 1.1);
    }
    final n = (4 + haul.stones).clamp(5, 22);
    final step = min(0.035, 0.5 / n);
    for (var i = 0; i < n; i++) {
      final src = i.isEven ? taken : landed;
      _spawn(_Kind.swirl, 0.62 + _rng.nextDouble() * 0.2,
          i % 3 == 0 ? Pal.gold : lighten(col, 0.35),
          delay: i * step, size: 3.2 + 1.6 * h + _rng.nextDouble() * 2)
        ..ax = src.dx
        ..ay = src.dy
        ..bx = store.dx
        ..by = store.dy
        ..cx = pitR * (0.7 + 0.5 * _rng.nextDouble()) * (1 + 0.7 * h);
    }
    bloom(store, Pal.gold, pitR * (1.2 + 0.8 * h), delay: 0.55, life: 0.6);
    stars(store, Pal.gold, 3 + (h * 7).round(),
        spread: pitR * (1 + 0.8 * h), delay: 0.55, size: 6 + 3 * h);
    if (!big) return;
    ripple(taken, col, pitR * (trove ? 2.3 : 1.9), life: 0.9);
    splash(taken, lighten(col, 0.12), trove ? 9 : 6,
        spread: pitR * (trove ? 2.1 : 1.7), delay: 0.05, size: pitR * 0.12);
    ripple(store, Pal.gold, pitR * (trove ? 2.5 : 2.1), delay: 0.6);
    _thump(0.62, trove ? 2.6 : 1.7);
    if (trove) {
      // Its own little crown of stars over the store.
      const crown = 6;
      for (var i = 0; i < crown; i++) {
        _spawn(_Kind.orbit, 1.1, Pal.gold, delay: 0.55 + i * 0.03, size: 7)
          ..ax = store.dx
          ..ay = store.dy
          ..bx = 3.4
          ..cx = pitR * 1.5
          ..cy = pitR * 2.1
          ..seed = i / crown * 2 * pi;
      }
    }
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

  /// A slow ring of stars around a store: go again. Each turn further into
  /// a [chain] the ring is fuller, bigger and warmer; from the third there
  /// is a second ring turning the other way.
  void extraTurn(Offset store, double rx, double ry, {int chain = 1}) {
    final c = (chain - 1).clamp(0, 5);
    final col = chainColor(chain);
    bloom(store, col, max(rx, ry) * (0.9 + 0.1 * c), life: 0.9);
    final n = 7 + 2 * c;
    for (var i = 0; i < n; i++) {
      _spawn(_Kind.orbit, 1.25, col, delay: i * 0.025, size: 8 + 0.9 * c)
        ..ax = store.dx
        ..ay = store.dy
        ..bx = 3.4
        ..cx = rx
        ..cy = ry
        ..seed = i / n * 2 * pi;
    }
    if (c < 2) return;
    final m = 3 + c;
    for (var i = 0; i < m; i++) {
      _spawn(_Kind.orbit, 1.25, Pal.gold, delay: 0.08 + i * 0.03, size: 6)
        ..ax = store.dx
        ..ay = store.dy
        ..bx = -2.6
        ..cx = rx * 1.3
        ..cy = ry * 1.12
        ..seed = i / m * 2 * pi;
    }
    ripple(store, col, max(rx, ry) * (1.5 + 0.12 * c));
    stars(store, col, c, spread: max(rx, ry) * 0.9, lift: 22, size: 7);
  }

  /// Gold for a first extra turn, warming toward ember as a chain builds.
  static Color chainColor(int chain) => Color.lerp(
      Pal.gold, Pal.ember, 0.11 * (chain - 1).clamp(0, 5).toDouble())!;

  /// The strike itself: a comet of pigment from the striker's store, along
  /// the rim, off toward the struck wizard's bar ([side] 0 strikes upward).
  /// Its weight comes from the [blow]: a heavier one gathers for longer
  /// before it flies (and so flies faster; it always lands [strikeLandsIn]
  /// from now), leaves a broader stroke, splashes wider and shakes deeper.
  void strike(Offset from, int side, Blow blow) {
    final col = sideColor(side);
    final k = blow.show;
    final tier = blow.tier;
    final named = tier != StrikeTier.plain;
    final grand = tier == StrikeTier.master || tier == StrikeTier.finale;
    final to = Offset(_w * 0.27, side == 0 ? -14 : _h + 14);
    final edge = side == 0 ? _body.top + 6 : _body.bottom - 6;
    // The hold: the pigment pools at the store, then goes all at once.
    final hold = grand
        ? 0.24
        : named
            ? 0.16
            : 0.06;
    final flight = strikeLandsIn - hold;
    bloom(from, lighten(col, 0.2), 22 + 26 * k, life: 0.6 + hold);
    stars(from, Pal.gold, 2 + (k * 3).round(), spread: 22 + 10 * k);
    if (named) {
      gather(from, lighten(col, 0.4), grand ? 10 : 6, 46 + 30 * k,
          life: hold + 0.06);
      ripple(from, col, 50 + 40 * k, delay: hold, life: 0.6);
    }
    // The brushstroke the bolt leaves behind on the wood.
    _spawn(_Kind.ribbon, flight + 0.75 + 0.25 * min(1, k), col,
        delay: hold, size: 4 + 7 * k)
      ..draw = flight
      ..accel = true
      ..ax = from.dx
      ..ay = from.dy
      ..bx = to.dx
      ..by = to.dy
      ..cx = from.dx + (to.dx - from.dx) * (side == 0 ? 0.25 : 0.9)
      ..cy = edge;
    final tails = grand ? 3 : 2;
    for (var i = 0; i < tails; i++) {
      // A bright head with slower, fatter tails of wash behind it.
      _spawn(_Kind.bolt, flight + i * 0.07, col,
          delay: hold + i * 0.05, size: (7 + 10 * k) * (i == 0 ? 1 : 0.7))
        ..ax = from.dx
        ..ay = from.dy
        ..bx = to.dx
        ..by = to.dy
        ..cx = from.dx + (to.dx - from.dx) * (side == 0 ? 0.25 : 0.9)
        ..cy = edge
        ..seed = i.toDouble();
    }
    const hit = strikeLandsIn;
    final dir = side == 0 ? 1.0 : -1.0; // into the board from the struck edge
    final at = Offset(to.dx, side == 0 ? -8 : _h + 8);
    final inward = Offset(0, dir * (22 + 18 * k));
    // Broader, but thinner, so the health bar behind it still reads.
    bloom(at, col, 30 + 46 * k,
        delay: hit, life: 0.95 + 0.3 * min(1, k), gain: 1 - 0.3 * min(1, k));
    bloom(at, lighten(col, 0.45), 16 + 28 * k, delay: hit + 0.07, life: 0.7);
    specks(at, lighten(col, 0.3), 6 + (k * 10).round(),
        spread: 26 + 40 * k, lift: 0, delay: hit, push: inward);
    stars(at + inward, Pal.gold, 1 + (k * 5).round(),
        spread: 20 + 34 * k, delay: hit, size: 6 + 2.5 * k);
    if (named) {
      // Ink thrown back across the board from where it landed.
      splash(at, lighten(col, 0.12), grand ? 10 : 5,
          spread: 50 + 60 * k,
          delay: hit,
          push: Offset(0, dir * (34 + 30 * k)),
          size: 4 + 2.5 * k);
      ripple(at, col, 56 + 44 * k, delay: hit, life: 0.9);
    }
    if (grand) {
      ripple(at, lighten(col, 0.3), 84 + 56 * k, delay: hit + 0.12, life: 1.1);
    }
    if (blow.damage >= 12 || k >= 0.3) {
      _thump(hit, min(7.5, 1.2 + 4.6 * k), dip: named ? -dir * 0.6 : 0);
    }
  }

  /// The board being dealt: washes of sky and lilac pooling in the middle
  /// while a ring of stars stirs them round, for [life] seconds.
  void stir(Offset centre, double rx, double ry, double life) {
    for (var i = 0; i < 2; i++) {
      final at = centre + Offset((i == 0 ? -1 : 1) * rx * 0.5, 0);
      bloom(at, Pal.sky, ry * 1.9, delay: i * 0.06, life: life * 0.9);
      bloom(at, lighten(Pal.arcane, 0.5), ry * 1.2,
          delay: life * 0.18 + i * 0.06, life: life * 0.65, gain: 0.7);
    }
    ripple(centre, Pal.sky, ry * 2.1, delay: life * 0.4, life: life * 0.6);
    const n = 12;
    for (var i = 0; i < n; i++) {
      _spawn(_Kind.orbit, life * 0.9, i.isEven ? Pal.gold : Pal.glow,
          delay: i * 0.012, size: i.isEven ? 7 : 5)
        ..ax = centre.dx
        ..ay = centre.dy
        ..bx = 2 * pi * 1.25
        ..cx = rx * (i.isEven ? 1.18 : 0.8)
        ..cy = ry * (i.isEven ? 1.25 : 0.85)
        ..seed = i / n * 2 * pi;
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
    // The flicker is the one flash in the game, so it is the one left out.
    if (access.still) return;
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
      if (!p.live || p.age < 0) continue;
      switch (p.kind) {
        case _Kind.bloom:
          _bloom(canvas, p);
        case _Kind.ring:
          _ring(canvas, p);
        case _Kind.splat:
          _stain(canvas, p);
        default:
          break;
      }
    }
  }

  /// Light in the air: drawn over the stones, under the numbers.
  void paintOver(Canvas canvas) {
    for (final p in _pool) {
      if (!p.live || p.age < 0) continue;
      final t = p.age / p.life;
      switch (p.kind) {
        case _Kind.bloom || _Kind.ring:
          break;
        case _Kind.splat:
          // In the air; once it lands it is a stain under the stones.
          final u = p.age / _splatFlight;
          if (u < 1) {
            final e = _easeOut(u);
            canvas.drawCircle(
                Offset(p.ax + (p.bx - p.ax) * e,
                    p.ay + (p.by - p.ay) * e - p.cy * sin(pi * u)),
                p.size * 0.55,
                _fill..color = p.color.withValues(alpha: 0.75));
          }
        case _Kind.gather:
          final e = t * t;
          _mote(canvas, p.ax + (p.bx - p.ax) * e, p.ay + (p.by - p.ay) * e,
              p.size * (0.6 + 0.6 * t), p.color, min(1, t * 3));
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
          final a = p.seed + _easeOut(t) * p.bx;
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
        path, _fill..color = p.color.withValues(alpha: 0.42 * fade * p.gain));
    // Pigment pools at the wet edge.
    canvas.drawPath(
        path,
        _stroke
          ..strokeWidth = 1.8 / r
          ..color =
              darken(p.color, 0.18).withValues(alpha: 0.55 * fade * p.gain));
    canvas.restore();
  }

  void _ring(Canvas canvas, _P p) {
    final t = p.age / p.life;
    final r = p.size * (0.25 + 0.75 * _easeOut(t));
    final fade = (1 - t) * (1 - t);
    canvas.save();
    canvas.translate(p.ax, p.ay);
    canvas.rotate(p.seed);
    canvas.scale(r, r * 0.9);
    final path = _blobs[(p.seed * 10).floor() % _blobs.length];
    canvas.drawPath(path, _fill..color = p.color.withValues(alpha: 0.1 * fade));
    canvas.drawPath(
        path,
        _stroke
          ..strokeWidth = (5 - 3 * t) / r
          ..color = lighten(p.color, 0.25).withValues(alpha: 0.42 * fade));
    canvas.drawPath(
        path,
        _stroke
          ..strokeWidth = 1.4 / r
          ..color = darken(p.color, 0.2).withValues(alpha: 0.5 * fade));
    canvas.restore();
  }

  static const _splatFlight = 0.3;

  void _stain(Canvas canvas, _P p) {
    if (p.age < _splatFlight) return;
    final t = (p.age - _splatFlight) / (p.life - _splatFlight);
    final r = p.size * (0.8 + 0.5 * _easeOut(min(1, t * 3)));
    final fade = (1 - t) * min(1.0, 2 * (1 - t));
    canvas.save();
    canvas.translate(p.bx, p.by);
    canvas.rotate(p.seed);
    canvas.scale(r, r * 0.85);
    final path = _blobs[(p.seed * 10).floor() % _blobs.length];
    canvas.drawPath(path, _fill..color = p.color.withValues(alpha: 0.4 * fade));
    canvas.drawPath(
        path,
        _stroke
          ..strokeWidth = 1.2 / r
          ..color = darken(p.color, 0.25).withValues(alpha: 0.6 * fade));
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
    if (l >= 2 && !access.still) {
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
