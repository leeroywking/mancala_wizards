/// Drop-in animated versions of the duel bars' widgets: a health bar that
/// drains, a portrait that casts and flinches, a mult badge that pops.
/// They listen to [duelStrike]; none of them needs any wiring.
library;

import 'dart:math';

import 'package:flutter/widgets.dart';

import '../watercolor.dart';
import '../widgets.dart';
import 'duel_signals.dart';

/// [HpBar], but the fill and the number glide to a new value. A loss waits
/// for the strike's bolt to land before it drains.
class DrainHpBar extends StatefulWidget {
  const DrainHpBar(this.hp, this.max, {super.key, this.color = Pal.blood});
  final int hp, max;
  final Color color;
  @override
  State<DrainHpBar> createState() => _DrainHpBarState();
}

class _DrainHpBarState extends State<DrainHpBar>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this);
  late double _from = widget.hp.toDouble();
  late double _to = _from;

  double get _shown => _from + (_to - _from) * _curve.transform(_c.value);

  @override
  void didUpdateWidget(DrainHpBar old) {
    super.didUpdateWidget(old);
    if (widget.hp == old.hp) return;
    if (widget.max != old.max) {
      // A different wizard: no story to tell.
      _from = _to = widget.hp.toDouble();
      _c.value = 1;
      return;
    }
    _from = _shown;
    _to = widget.hp.toDouble();
    final loss = _to < _from;
    final wait = loss ? ((duelStrike.value?.landsIn ?? 0) * 1000).round() : 0;
    final total = wait.clamp(0, 900) + 450;
    _c.duration = Duration(milliseconds: total);
    _curve = Interval(1 - 450 / total, 1, curve: Curves.easeOutCubic);
    _c.forward(from: 0);
  }

  Curve _curve = Curves.linear;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _curve.transform(_c.value);
          final shown = (_from + (_to - _from) * t).round();
          // A little squeeze as the blow lands.
          final hit = _to < _from ? sin(pi * t) : 0.0;
          return Transform.scale(
            scaleY: 1 + 0.18 * hit,
            child: HpBar(shown, widget.max, color: widget.color),
          );
        },
      );
}

/// Wrap a wizard's portrait: it hops as its wizard strikes and flinches as
/// the other wizard's bolt lands. [side] 0 is the player, 1 the rival.
class PortraitFx extends StatefulWidget {
  const PortraitFx({super.key, required this.side, required this.child});
  final int side;
  final Widget child;
  @override
  State<PortraitFx> createState() => _PortraitFxState();
}

class _PortraitFxState extends State<PortraitFx>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this);
  bool _struck = false;
  double _wait = 0, _force = 0;
  static const _act = 0.45;

  @override
  void initState() {
    super.initState();
    duelStrike.addListener(_onStrike);
  }

  @override
  void dispose() {
    duelStrike.removeListener(_onStrike);
    _c.dispose();
    super.dispose();
  }

  void _onStrike() {
    final s = duelStrike.value;
    if (s == null || !mounted) return;
    _struck = s.striker != widget.side;
    _wait = _struck ? s.landsIn.clamp(0.0, 1.0).toDouble() : 0;
    _force = (s.amount / 40).clamp(0.25, 1.0).toDouble();
    _c.duration = Duration(milliseconds: ((_wait + _act) * 1000).round());
    _c.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final total = _wait + _act;
          final t = ((_c.value * total - _wait) / _act).clamp(0.0, 1.0);
          if (!_c.isAnimating || t <= 0) return child!;
          final fade = 1 - t;
          if (_struck) {
            // Knocked back, wobbling, then upright again.
            final wob = sin(t * 5 * pi) * fade;
            return Transform.translate(
              offset: Offset(wob * 5 * _force, 0),
              child: Transform.rotate(
                angle: wob * 0.14 * _force,
                child: Transform.scale(
                    scale: 1 - 0.08 * _force * sin(pi * t), child: child),
              ),
            );
          }
          // A little hop with the wand hand.
          final hop = sin(pi * t);
          return Transform.translate(
            offset: Offset(0, -5 * hop),
            child: Transform.rotate(
                angle: (widget.side == 0 ? -1 : 1) * 0.08 * hop, child: child),
          );
        },
      );
}

/// [MultBadge], but it pops when the mult rises.
class MultPop extends StatefulWidget {
  const MultPop(this.mult, {super.key});
  final int mult;
  @override
  State<MultPop> createState() => _MultPopState();
}

class _MultPopState extends State<MultPop> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420), value: 1);

  @override
  void didUpdateWidget(MultPop old) {
    super.didUpdateWidget(old);
    if (widget.mult > old.mult) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: MultBadge(widget.mult),
        builder: (context, child) {
          final t = _c.value;
          final k = t >= 1 ? 0.0 : sin(pi * t) * (1 - t);
          return Transform.rotate(
            angle: -0.12 * k,
            child: Transform.scale(scale: 1 + 0.7 * k, child: child),
          );
        },
      );
}
