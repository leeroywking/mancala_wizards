/// The opening of a board, so the luck in it can be seen happening: every
/// stone is drawn out of the stores into one slow swirl over the middle of
/// the board, stirred, then dealt out to the pits in a wave from left to
/// right, the special stones last. And the coin that is tossed for who
/// moves first.
///
/// Like the stones in flight, none of this owns anything: the snapshot is
/// the truth, and each stone ends exactly on the slot the board gave it.
/// Positions are worked out in closed form from the age of the deal.
library;

import 'dart:math';
import 'dart:ui';

import '../../core/board.dart';
import '../art.dart';
import '../watercolor.dart';
import 'stone_motion.dart';

class _Dealt {
  _Dealt(this.stone, this.spot, this.seed, this.from, this.to);
  final Stone stone;
  final Spot spot;
  final int seed;
  final Offset from, to;
  double angle = 0, reach = 1, leave = 0, fly = 0.2;
  bool landed = false;
  bool get special => stone.kind != StoneKind.plain;
}

double _ease(double t) => t * t * (3 - 2 * t);

class DealFx {
  final _stones = <_Dealt>[];
  final _landed = List<int>.filled(14, 0);
  final _rng = Random(11);
  final _shadow = Paint()..isAntiAlias = true;
  final _glow = Paint()..isAntiAlias = true;
  double _age = 0, _life = 1, _r = 4;
  Offset _centre = Offset.zero;
  double _rx = 60, _ry = 30;
  bool _active = false;
  bool _sorted = false;

  /// Parts of the deal, as fractions of its length: the stones gather into
  /// the swirl, the plain ones leave in a wave over [_waveSpan] starting at
  /// [_waveAt], and the special ones leave together from [_specialAt].
  static const _gather = 0.24, _waveAt = 0.4, _waveSpan = 0.24;
  static const _specialAt = 0.76;
  static const _turns = 1.15;

  bool get active => _active;

  /// How far through the deal is, 0 to 1.
  double get progress => _active ? min(1.0, _age / _life) : 1;

  /// How many of the stones bound for [s] have arrived.
  int landedAt(Spot s) => _landed[StoneMotion.indexOf(s)];

  /// Begin a deal lasting [life] seconds, swirling about [centre].
  void start(double life, Offset centre, double rx, double ry, double stoneR) {
    _stones.clear();
    _landed.fillRange(0, 14, 0);
    _age = 0;
    _life = max(0.05, life);
    _centre = centre;
    _rx = rx;
    _ry = ry;
    _r = stoneR;
    _active = true;
    _sorted = false;
  }

  /// One stone of the deal: it starts at [from] and comes to rest at [to],
  /// in [spot], which is in column [col] of [cols] counting from the left.
  void add(Stone stone, Spot spot, int seed, Offset from, Offset to, int col,
      int cols) {
    final d = _Dealt(stone, spot, seed, from, to)
      ..angle = _rng.nextDouble() * 2 * pi
      ..reach = 0.3 + 0.7 * sqrt(_rng.nextDouble());
    d.leave = _waveAt +
        _waveSpan * col / max(1, cols - 1) +
        _rng.nextDouble() * 0.035;
    d.fly = 0.17;
    _stones.add(d);
  }

  void stop() {
    _active = false;
    _stones.clear();
    _landed.fillRange(0, 14, 0);
  }

  void _sort() {
    // The special stones go last, one after another, quickly.
    _sorted = true;
    var n = 0;
    for (final d in _stones) {
      if (d.special) n++;
    }
    if (n == 0) return;
    final step = min(0.035, 0.1 / n);
    var i = 0;
    for (final d in _stones) {
      if (!d.special) continue;
      d
        ..leave = _specialAt + step * i++
        ..fly = 0.13;
    }
  }

  /// Advance time. [onLand] is told of each stone as it settles: where,
  /// which spot, and whether it is a special one.
  void update(
      double dt, void Function(Offset at, Spot spot, Stone stone) onLand) {
    if (!_active || dt <= 0) return;
    if (!_sorted) _sort();
    _age += dt;
    final t = _age / _life;
    var left = false;
    for (final d in _stones) {
      if (d.landed) continue;
      if (t >= d.leave + d.fly) {
        d.landed = true;
        _landed[StoneMotion.indexOf(d.spot)]++;
        onLand(d.to, d.spot, d.stone);
      } else {
        left = true;
      }
    }
    if (!left && t >= 1) stop();
  }

  /// Where [d] is at [t] (a fraction of the deal), and how high it floats
  /// (0 resting, 1 at the top of the swirl): returned through [_at]/[_up].
  double _x = 0, _y = 0, _up = 0;

  void _place(_Dealt d, double t) {
    if (d.landed) {
      _x = d.to.dx;
      _y = d.to.dy;
      _up = 0;
      return;
    }
    // In the swirl: round the centre, breathing in and out a little.
    final a = d.angle + 2 * pi * _turns * _ease(min(1, t / _specialAt));
    final reach = d.reach * (1 + 0.14 * sin(t * 9 + d.angle * 3));
    final sx = _centre.dx + cos(a) * _rx * reach;
    final sy = _centre.dy + sin(a) * _ry * reach;
    final g = _ease(min(1, t / _gather));
    var x = d.from.dx + (sx - d.from.dx) * g;
    var y = d.from.dy + (sy - d.from.dy) * g;
    var up = g;
    final c = ((t - d.leave) / d.fly).clamp(0.0, 1.0);
    if (c > 0) {
      final e = _ease(c);
      x += (d.to.dx - x) * e;
      y += (d.to.dy - y) * e - _r * 2.2 * sin(pi * e);
      up = 1 - e;
    }
    _x = x;
    _y = y;
    _up = up;
  }

  /// The stones. [twinkle] draws a small star at a point (the board's own
  /// star painter), used to mark the special stones while they are aloft.
  void paint(Canvas canvas, double time,
      void Function(double x, double y, double r, double a) twinkle) {
    if (!_active) return;
    final t = _age / _life;
    for (final d in _stones) {
      if (d.landed) paintStone(canvas, d.to, _r, d.stone, d.seed);
    }
    for (final d in _stones) {
      if (d.landed) continue;
      _place(d, t);
      if (_up <= 0.02) continue;
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(_x + 2 * _up, _y + _r * 0.6 + 5 * _up),
              width: _r * 2.2,
              height: _r * 1.3),
          _shadow..color = Pal.ink.withValues(alpha: 0.16 * _up));
    }
    for (final d in _stones) {
      if (d.landed) continue;
      _place(d, t);
      final at = Offset(_x, _y);
      if (d.special) {
        canvas.drawCircle(
            at, _r * 2.1, _glow..color = Pal.glow.withValues(alpha: 0.4 * _up));
      }
      paintStone(canvas, at, _r * (1 + 0.2 * _up), d.stone, d.seed);
      if (d.special) {
        twinkle(_x + _r * 0.9, _y - _r * 0.9, _r * 0.8,
            _up * (0.6 + 0.4 * sin(time * 9 + d.angle)));
      }
    }
  }
}

/// A coin tossed over the board: it spins up from the middle and comes down
/// beside the row of whoever moves first.
class CoinToss {
  double _age = 0, _life = 1, _r = 12;
  Offset _from = Offset.zero, _to = Offset.zero;
  bool _active = false, _landedTold = false;
  final _paint = Paint()..isAntiAlias = true;

  /// The part of the toss spent in the air.
  static const airTime = 0.43;

  bool get active => _active;

  /// Toss a coin of radius [r] from [from]; it lands at [to]. The flight
  /// takes [airTime] of [life] seconds; then it rests and is whisked away.
  void start(double life, Offset from, Offset to, double r) {
    _age = 0;
    _life = max(0.05, life);
    _from = from;
    _to = to;
    _r = r;
    _active = true;
    _landedTold = false;
  }

  void stop() => _active = false;

  /// Advance time; [onLand] is called once, as the coin comes down.
  void update(double dt, void Function(Offset at) onLand) {
    if (!_active || dt <= 0) return;
    _age += dt;
    if (!_landedTold && _age >= _life * airTime) {
      _landedTold = true;
      onLand(_to);
    }
    if (_age >= _life) _active = false;
  }

  void paint(Canvas canvas) {
    if (!_active) return;
    final t = _age / _life;
    final u = min(1.0, t / airTime);
    final e = _ease(u);
    final arc = sin(pi * u);
    final height = _r * 5.2 * arc;
    final ground = Offset.lerp(_from, _to, e)!;
    // Three and a half turns end over end, slowing as it comes down.
    final spin = cos(pi * 7 * (1 - (1 - u) * (1 - u)));
    final rest = t - airTime;
    // A squash as it lands, and a quick shrink away at the very end.
    final bounce = rest > 0 && rest < 0.12 ? sin(pi * rest / 0.12) : 0.0;
    final out = t > 0.9 ? max(0.0, (1 - t) / 0.1) : 1.0;
    final grow = min(1.0, t / 0.06);
    final r = _r * (1 + 0.55 * arc + 0.12 * bounce) * out * grow;
    if (r < 0.5) return;
    canvas.drawOval(
        Rect.fromCenter(
            center: ground + Offset(3 * arc, _r * 0.5 + 2 * arc),
            width: _r * 2.2 * (1 - 0.25 * arc) * out,
            height: _r * 1.2 * (1 - 0.25 * arc) * out),
        _paint..color = Pal.ink.withValues(alpha: 0.22 - 0.1 * arc));
    canvas.save();
    canvas.translate(ground.dx, ground.dy - height);
    canvas.scale(1, max(0.08, spin.abs()) * (1 - 0.1 * bounce));
    final art = Art.of('coin');
    if (art != null) {
      Art.contain(
          canvas, art, Rect.fromCircle(center: Offset.zero, radius: r * 1.12));
    } else {
      canvas.drawCircle(Offset.zero, r, _paint..color = Pal.gold);
      canvas.drawCircle(
          Offset.zero, r * 0.7, _paint..color = lighten(Pal.gold, 0.3));
    }
    if (spin < 0) {
      // The other face, a shade darker.
      canvas.drawCircle(Offset.zero, r * 0.94,
          _paint..color = Pal.ink.withValues(alpha: 0.16));
    }
    canvas.restore();
  }
}
