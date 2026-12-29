import 'package:mancala_wizards/game/run_controller.dart';

/// Plays the steps between duels the same way every time: take the first
/// boon, buy what the purse allows at the stall, walk on.
void pilotBetween(RunController c) {
  switch (c.phase) {
    case Phase.boon:
      c.takeBoon(c.run.boonOffer!.first);
    case Phase.shop:
      pilotShop(c);
      c.nextDuel();
    default:
      throw StateError('nothing to do in ${c.phase}');
  }
}

void pilotShop(RunController c) {
  final r = c.run;
  for (var i = 0; i < 3; i++) {
    if (r.shop != null && i < r.shop!.familiarOffers.length && r.canBuyFamiliar(i)) {
      c.shopAction((r) => r.buyFamiliar(i));
    }
  }
  for (var i = 0; i < 3; i++) {
    if (r.shop != null && i < r.shop!.spellOffers.length && r.canBuySpell(i)) {
      c.shopAction((r) => r.buySpell(i));
    }
  }
}
