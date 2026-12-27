/// Stones in the air: the levitating hand of stones being sown, and every
/// stone that floats from one spot to another (sowing, captures, sweeps, the
/// board being set afresh, spells that move stones).
///
/// The board's snapshot is always the truth. A flyer only *hides* the stone
/// it is carrying at its destination until it lands; drop the flyer and the
/// board shows exactly what the snapshot says.
library;

import 'dart:math';
import 'dart:ui';

import '../../core/board.dart';
import '../watercolor.dart';

class _Flyer {
  _Flyer(this.stone, this.from, this.to, this.dest, this.seed, this.r);
  final Stone stone;
  final Offset from, to;
  final Spot dest;
  final int seed;
  final double r;
  double age = 0, life = 0.3, lift = 20, startScale = 1;
  bool ghost = false; // not drawn while waiting to set off
}

double _ease(double t) => t * t * (3 - 2 * t);

class StoneMotion {
  static const maxFlyers = 72;

  final _flyers = <_Flyer>[];
  final _hidden = List<int>.filled(14, 0);
  final _jostle = List<double>.filled(14, 0);
  final _shadow = Paint()..isAntiAlias = true;
  double _time = 0;

  // The hand: stones lifted from a pit, hovering until they are sown.
  final _hand = <Stone>[];
  Offset _handAt = Offset.zero,
      _handGoal = Offset.zero,
      _handFrom = Offset.zero;
  double _handAge = 0, _handIdle = 0, _handR = 10, _handPitR = 10;
  int _handSeed = 0;

  static const jostleTime = 0.24;
  static const _riseTime = 0.2;

  static int indexOf(Spot s) => s.side * 7 + (s.isStore ? 6 : s.pit);

  bool get busy => _flyers.isNotEmpty || _hand.isNotEmpty;

  void clear() {
    _flyers.clear();
    _hand.clear();
    _hidden.fillRange(0, 14, 0);
  }

  /// How many of the newest stones at [s] are still in the air.
  int hiddenAt(Spot s) => _hidden[indexOf(s)];

  /// 0..1 while the stones at [s] are settling after a landing.
  double jostleAt(Spot s) => _jostle[indexOf(s)] / jostleTime;

  /// The longest time any stone still needs to reach [s].
  double remainingTo(Spot s) {
    var m = 0.0;
    for (final f in _flyers) {
      if (indexOf(f.dest) == indexOf(s)) m = max(m, f.life - f.age);
    }
    return m;
  }

  void cancelTo(Spot s) {
    _flyers.removeWhere((f) => indexOf(f.dest) == indexOf(s));
    _recount();
  }

  void launch(
      Stone stone, Offset from, Offset to, Spot dest, int seed, double r,
      {double delay = 0,
      double life = 0.3,
      double? lift,
      double startScale = 1,
      bool ghost = false}) {
    if (_flyers.length >= maxFlyers) return; // it simply appears instead
    _flyers.add(_Flyer(stone, from, to, dest, seed, r)
      ..age = -delay
      ..life = life
      ..lift = lift ??
          ((to - from).distance * 0.22).clamp(r * 2.5, r * 4.5).toDouble()
      ..startScale = startScale
      ..ghost = ghost);
    _hidden[indexOf(dest)]++;
  }

  void _recount() {
    _hidden.fillRange(0, 14, 0);
    for (final f in _flyers) {
      _hidden[indexOf(f.dest)]++;
    }
  }

  // -------------------------------------------------------------------- hand

  /// Lift [stones] out of the pit at [pit]; they hover until sown.
  void liftHand(
      List<Stone> stones, Offset pit, double pitR, double stoneR, int seed) {
    _hand
      ..clear()
      ..addAll(stones.length > 24 ? stones.sublist(0, 24) : stones);
    _handAt = _handGoal = _handFrom = pit;
    _handAge = 0;
    _handIdle = 0;
    _handPitR = pitR;
    _handR = stoneR;
    _handSeed = seed;
  }

  bool get hasHand => _hand.isNotEmpty;

  /// Where the hand hovers now (the point stones are let go from).
  Offset get handHover =>
      _handAt +
      Offset(0, -_handPitR * 0.45 * _ease(min(1, _handAge / _riseTime)));

  static const handScale = 1.2;

  /// One stone leaves the hand, which drifts on toward [next].
  void releaseFromHand(Offset next) {
    if (_hand.isNotEmpty) _hand.removeAt(0);
    _handGoal = next;
    _handIdle = 0;
  }

  void dropHand() => _hand.clear();

  // ------------------------------------------------------------------ frames

  /// Advance time. [pace] is the playback speed, so the hand keeps up.
  /// [onLand] is called for each stone as it settles.
  void update(double dt, double pace, void Function(Spot dest) onLand) {
    if (dt <= 0) return;
    _time += dt;
    for (var i = 0; i < 14; i++) {
      if (_jostle[i] > 0) _jostle[i] = max(0, _jostle[i] - dt);
    }
    if (_flyers.isNotEmpty) {
      var landed = false;
      for (final f in _flyers) {
        f.age += dt;
        if (f.age >= f.life) {
          landed = true;
          _jostle[indexOf(f.dest)] = jostleTime;
          onLand(f.dest);
        }
      }
      if (landed) {
        _flyers.removeWhere((f) => f.age >= f.life);
        _recount();
      }
    }
    if (_hand.isNotEmpty) {
      _handAge += dt;
      _handIdle += dt * pace;
      final k = 1 - exp(-dt * 11 * pace);
      _handAt = Offset.lerp(_handAt, _handGoal, k)!;
      if (_handIdle > 2.5) _hand.clear(); // nothing came of it
    }
  }

  void paint(Canvas canvas) {
    // The hand.
    final n = _hand.length;
    if (n > 0) {
      final rise = _ease(min(1, _handAge / _riseTime));
      final hover = handHover;
      final spread = _handPitR * (0.8 - 0.25 * rise);
      _shadowAt(canvas, _handAt + Offset(2, _handPitR * 0.35),
          _handR * (1.2 + 0.5 * sqrt(n)), 0.16 * rise);
      for (var k = 0; k < n; k++) {
        final o = stoneSlot(k, n) * spread;
        final bob = sin(_time * 5 + k * 1.9) * 1.6 * rise;
        final rest = _handFrom + o;
        final up = hover + o + Offset(0, bob);
        paintStone(canvas, Offset.lerp(rest, up, rise)!,
            _handR * (1 + (handScale - 1) * rise), _hand[k], k + _handSeed);
      }
    }
    // Shadows first, so no stone sits under another's shadow.
    for (final f in _flyers) {
      if (f.age < 0) continue;
      final t = f.age / f.life, e = _ease(t);
      final h = max(sin(pi * t), (f.startScale - 1) * 4 * (1 - t));
      final ground = Offset.lerp(f.from, f.to, e)!;
      _shadowAt(canvas, ground + Offset(2 * h, f.r * 0.5 + 3 * h),
          f.r * (1 - 0.15 * h), 0.24 * min(1.0, h));
    }
    for (final f in _flyers) {
      if (f.age < 0) {
        if (!f.ghost) paintStone(canvas, f.from, f.r, f.stone, f.seed);
        continue;
      }
      final t = f.age / f.life, e = _ease(t);
      final arc = sin(pi * e);
      final at = Offset.lerp(f.from, f.to, e)! + Offset(0, -f.lift * arc);
      final scale = f.startScale + (1 - f.startScale) * e + 0.22 * arc;
      paintStone(canvas, at, f.r * scale, f.stone, f.seed);
    }
  }

  void _shadowAt(Canvas canvas, Offset at, double r, double alpha) {
    if (alpha <= 0.01) return;
    canvas.drawOval(
        Rect.fromCenter(center: at, width: r * 2.3, height: r * 1.4),
        _shadow..color = Pal.ink.withValues(alpha: alpha));
  }
}
