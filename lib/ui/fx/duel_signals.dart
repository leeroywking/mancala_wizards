/// Moments in a duel that widgets outside the board may want to react to
/// (portraits, health bars). The board announces them; anything may listen.
library;

import 'package:flutter/foundation.dart';

/// A strike has been called: [striker] (0 is the player) hits the other
/// wizard for [amount], and the bolt lands [landsIn] seconds from now.
class DuelStrike {
  const DuelStrike(this.striker, this.amount, this.landsIn);
  final int striker;
  final int amount;
  final double landsIn;
}

/// The latest strike. A new object is set for every strike, so listeners
/// are told each time.
final duelStrike = ValueNotifier<DuelStrike?>(null);
