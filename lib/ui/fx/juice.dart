/// How big a moment is. Feedback on the board grows with the size of the
/// event, so a small capture stays quiet and a strike that fells a boss
/// fills the page. Pure numbers, no painting: the board and the effects
/// both read from here so they agree on what counts as big.
library;

import 'dart:math';

/// Named sizes of capture. Each has a caption painted on the board.
enum HaulTier {
  plain(''),
  fine('A fine haul!'),
  trove('Treasure trove!');

  const HaulTier(this.caption);
  final String caption;
}

/// Named sizes of strike.
enum StrikeTier {
  plain(''),
  bold('Bold stroke!'),
  master('Masterstroke!'),

  /// The strike that ends the duel.
  finale('Final flourish!');

  const StrikeTier(this.caption);
  final String caption;
}

/// A capture of [stones] stones.
class Haul {
  Haul(this.stones)
      : heft = ((stones - 2) / 10).clamp(0.0, 1.2).toDouble(),
        tier = stones >= troveAt
            ? HaulTier.trove
            : stones >= fineAt
                ? HaulTier.fine
                : HaulTier.plain;

  static const fineAt = 9, troveAt = 12;

  final int stones;

  /// 0 for the smallest capture, 1 at twelve stones, a little over beyond.
  final double heft;
  final HaulTier tier;
}

/// A strike for [damage] against a wizard with [maxHp] health.
class Blow {
  Blow(this.damage, int maxHp, {this.lethal = false})
      : share = maxHp <= 0 ? 0 : min(1.0, damage / maxHp),
        power = damage <= 0
            ? 0
            : max(damage / 60, maxHp <= 0 ? 0.0 : damage / maxHp / 0.6)
                .clamp(0.0, 1.4)
                .toDouble(),
        tier = damage <= 0
            ? StrikeTier.plain
            : lethal
                ? StrikeTier.finale
                : damage * 2 >= maxHp && damage >= boldAt ||
                        damage * 3 >= maxHp && damage >= masterAt
                    ? StrikeTier.master
                    : damage * 3 >= maxHp && damage >= boldFloor ||
                            damage * 6 >= maxHp && damage >= boldAt
                        ? StrikeTier.bold
                        : StrikeTier.plain;

  /// A bold stroke takes a third of the bar and at least [boldFloor] (so
  /// early rivals with little health do not earn one every turn), or a
  /// sixth of the bar and at least [boldAt]. A masterstroke takes half the
  /// bar and at least [boldAt], or a third and at least [masterAt].
  static const boldAt = 20, boldFloor = 12, masterAt = 40;

  final int damage;
  final bool lethal;

  /// The part of the target's full health bar this takes, 0 to 1.
  final double share;

  /// 0 to 1.4: how hard it lands, by damage or by share of the bar,
  /// whichever is greater. 1 is sixty damage or six tenths of a bar.
  final double power;
  final StrikeTier tier;

  /// How much paint to throw: [power], lifted for the killing blow so even
  /// a small last strike closes the duel properly.
  double get show => lethal ? max(power, 0.75) : power;
}

/// How warm the tally runs when [earned] mult has been added this turn on
/// top of what the side started it with: 0 for none, 1 from six up.
double multHeat(int earned) => (earned / 6).clamp(0.0, 1.0).toDouble();

/// The same in a few steps, so text laid out for one step can be kept.
int multHeatStep(int earned) => (multHeat(earned) * heatSteps).round();
const heatSteps = 6;
