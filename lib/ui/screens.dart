import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/content.dart';
import '../game/run_controller.dart';
import 'duel_game.dart';
import 'watercolor.dart';
import 'widgets.dart';

const _rules = '''
Tap one of your pits (the bottom row) to sow its stones one at a time, counter-clockwise.

Every stone that lands in your store, on the right, strikes your rival for chips × mult damage. A plain stone is 1 chip, an ember is 3.

End in your store and you move again. End in an empty pit of your own and you capture the stones facing it.

When either row runs dry the board is set afresh and the storm grows: +1 mult for both wizards.

Familiars change the rules for as long as you keep them. Spells are used once and do not cost your turn.

Bring your rival to 0 health before they do the same to you.''';

class TitleScreen extends StatelessWidget {
  const TitleScreen(this.c, {super.key});
  final RunController c;
  @override
  Widget build(BuildContext context) => Paper(
        child: Row(
          children: [
            const Expanded(
              flex: 2,
              child: Center(child: WizardPortrait(Pal.teal, 2, size: 210)),
            ),
            Expanded(
              flex: 3,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Mancala Wizards',
                      style: ink(52, height: 1, title: true)),
                  const SizedBox(height: 6),
                  Text('Sow stones. Bend the rules. Outwit three rivals.',
                      style: ink(18, italic: true)),
                  const SizedBox(height: 22),
                  Row(children: [
                    InkButton('Begin a run', fontSize: 21, onTap: c.newRun),
                    const SizedBox(width: 14),
                    InkButton('How to play',
                        color: Pal.sky,
                        onTap: () => showInfo(context,
                            icon: const SizedBox.shrink(),
                            name: 'How to play',
                            text: _rules.trim())),
                  ]),
                ],
              ),
            ),
          ],
        ),
      );
}

class _OfferCard extends StatelessWidget {
  const _OfferCard(
      {required this.icon,
      required this.name,
      required this.text,
      required this.button,
      required this.onTap});
  final Widget icon;
  final String name, text, button;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(4),
        child: WashCard(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
          child: Column(
            children: [
              icon,
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(name, style: ink(18), maxLines: 1)),
              const SizedBox(height: 2),
              Expanded(
                child: Text(text,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.fade,
                    style: ink(13, height: 1.15)),
              ),
              InkButton(button, fontSize: 15, onTap: onTap),
            ],
          ),
        ),
      );
}

class _SoldCard extends StatelessWidget {
  const _SoldCard();
  @override
  Widget build(BuildContext context) =>
      Center(child: Text('sold', style: ink(18, italic: true, color: Pal.pit)));
}

class PickScreen extends StatelessWidget {
  const PickScreen(this.c, {super.key});
  final RunController c;
  @override
  Widget build(BuildContext context) => Paper(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(40, 10, 40, 14),
          child: Column(
            children: [
              Text('A familiar offers to join you',
                  style: ink(28, title: true)),
              const SizedBox(height: 6),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final f in c.picks)
                      Expanded(
                        child: _OfferCard(
                          icon: FamiliarIcon(f, size: 70),
                          name: familiarOf(f).name,
                          text: familiarOf(f).text,
                          button: 'Choose',
                          onTap: () => c.pickFamiliar(f),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class DuelScreen extends StatefulWidget {
  const DuelScreen(this.c, {super.key});
  final RunController c;
  @override
  State<DuelScreen> createState() => _DuelScreenState();
}

class _DuelScreenState extends State<DuelScreen> {
  late final DuelGame game = DuelGame(widget.c);

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final d = c.duel!;
    final v = c.view!;
    final rival = c.run.rival;
    final yourTurn = v.current == 0;
    return Paper(
      child: Stack(
        children: [
          Column(
            children: [
              // Rival bar.
              SizedBox(
                height: 54,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      WizardPortrait(Pal.rivalRobes[rival.hue], rival.hue + 5),
                      const SizedBox(width: 6),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(rival.name, style: ink(18, height: 1)),
                          Text(rival.title, style: ink(13, italic: true)),
                        ],
                      ),
                      const SizedBox(width: 10),
                      SizedBox(width: 150, child: HpBar(v.hp[1], d.maxHp[1])),
                      const SizedBox(width: 6),
                      MultBadge(d.baseMult[1] + v.storm),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          c.banner,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: ink(15,
                              italic: true,
                              height: 1.1,
                              color: c.bannerSide == 0
                                  ? Pal.ink
                                  : darken(Pal.blood, 0.3)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text('Duel ${c.run.rivalIndex + 1} of ${rivals.length}',
                          style: ink(14)),
                    ],
                  ),
                ),
              ),
              Expanded(child: GameWidget(game: game)),
              // Player bar.
              SizedBox(
                height: 60,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        flex: 3,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const WizardPortrait(Pal.teal, 2),
                            const SizedBox(width: 6),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('You', style: ink(18, height: 1)),
                                Text(yourTurn ? 'your turn' : 'waiting…',
                                    style: ink(13, italic: true)),
                              ],
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                                width: 150,
                                child: HpBar(v.hp[0], d.maxHp[0],
                                    color: Pal.teal)),
                            const SizedBox(width: 6),
                            MultBadge(d.baseMult[0] +
                                v.storm +
                                (d.has(FamiliarId.owl) && yourTurn
                                    ? v.chain
                                    : 0) +
                                (d.has(FamiliarId.moth) &&
                                        v.board.stores[0].length <
                                            v.board.stores[1].length
                                    ? 1
                                    : 0)),
                            const SizedBox(width: 10),
                            for (final f in c.run.familiars)
                              GestureDetector(
                                onTap: () => showInfo(context,
                                    icon: FamiliarIcon(f),
                                    name: familiarOf(f).name,
                                    text: familiarOf(f).text),
                                child: FamiliarIcon(f, size: 46),
                              ),
                          ]),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 2,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            for (var i = 0; i < c.run.spellBook.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: InkButton(
                                  spellOf(c.run.spellBook[i]).name,
                                  fontSize: 15,
                                  color: spellColors[c.run.spellBook[i]]!,
                                  selected: c.targeting == i,
                                  onTap: c.playerCanAct
                                      ? () => c.selectSpell(i)
                                      : null,
                                ),
                              ),
                            const SizedBox(width: 12),
                            GoldTag(c.run.gold + d.bonusGold),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (c.phase == Phase.won)
            Center(
              child: WashCard(
                color: Pal.paper,
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${rival.name} yields!', style: ink(30, title: true)),
                    const SizedBox(height: 4),
                    Text('You earn ${c.lastReward} gold.', style: ink(18)),
                    const SizedBox(height: 12),
                    InkButton('Visit the stall', onTap: c.toShop),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ShopScreen extends StatelessWidget {
  const ShopScreen(this.c, {super.key});
  final RunController c;

  @override
  Widget build(BuildContext context) {
    final run = c.run;
    final shop = run.shop!;
    final next = rivals[run.rivalIndex + 1];
    return Paper(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 5,
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 6),
                      Text('The Wandering Stall', style: ink(26, title: true)),
                      const Spacer(),
                      GoldTag(run.gold),
                      const SizedBox(width: 12),
                      InkButton('Reroll (${shop.rerollCost})',
                          fontSize: 15,
                          color: Pal.sky,
                          onTap: run.canReroll
                              ? () => c.shopAction((r) => r.reroll())
                              : null),
                    ],
                  ),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < shop.familiarOffers.length; i++)
                          Expanded(
                            child: shop.familiarOffers[i] == null
                                ? const _SoldCard()
                                : _OfferCard(
                                    icon: FamiliarIcon(shop.familiarOffers[i]!,
                                        size: 52),
                                    name: familiarOf(shop.familiarOffers[i]!)
                                        .name,
                                    text: familiarOf(shop.familiarOffers[i]!)
                                        .text,
                                    button:
                                        '${familiarOf(shop.familiarOffers[i]!).price} gold',
                                    onTap: run.canBuyFamiliar(i)
                                        ? () => c
                                            .shopAction((r) => r.buyFamiliar(i))
                                        : null,
                                  ),
                          ),
                        for (var i = 0; i < shop.spellOffers.length; i++)
                          Expanded(
                            child: shop.spellOffers[i] == null
                                ? const _SoldCard()
                                : _OfferCard(
                                    icon: SpellIcon(shop.spellOffers[i]!,
                                        size: 52),
                                    name: spellOf(shop.spellOffers[i]!).name,
                                    text: spellOf(shop.spellOffers[i]!).text,
                                    button:
                                        '${spellOf(shop.spellOffers[i]!).price} gold',
                                    onTap: run.canBuySpell(i)
                                        ? () =>
                                            c.shopAction((r) => r.buySpell(i))
                                        : null,
                                  ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: WashCard(
                color: Pal.paper,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        'Familiars ${run.familiars.length}/$maxFamiliars'
                        '  ·  tap to sell',
                        style: ink(14)),
                    Wrap(
                      children: [
                        for (final f in run.familiars)
                          GestureDetector(
                            onTap: () => showInfo(context,
                                icon: FamiliarIcon(f),
                                name: familiarOf(f).name,
                                text: familiarOf(f).text,
                                actionLabel:
                                    'Sell for ${run.sellValue(f)} gold',
                                onAction: () =>
                                    c.shopAction((r) => r.sellFamiliar(f))),
                            child: FamiliarIcon(f, size: 46),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Spells ${run.spellBook.length}/$maxSpells',
                        style: ink(14)),
                    Wrap(
                      children: [
                        for (final s in run.spellBook)
                          GestureDetector(
                            onTap: () => showInfo(context,
                                icon: SpellIcon(s),
                                name: spellOf(s).name,
                                text: spellOf(s).text),
                            child: SpellIcon(s, size: 40),
                          ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        WizardPortrait(Pal.rivalRobes[next.hue], next.hue + 5,
                            size: 40),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                              'Next: ${next.name} ${next.title}\n'
                              '${next.hp} health, ×${next.mult} mult',
                              style: ink(13, height: 1.15)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Center(child: InkButton('To the duel', onTap: c.nextDuel)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EndScreen extends StatelessWidget {
  const EndScreen(this.c, {super.key});
  final RunController c;
  @override
  Widget build(BuildContext context) {
    final won = c.phase == Phase.victory;
    final rival = c.run.rival;
    return Paper(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            WizardPortrait(won ? Pal.teal : Pal.rivalRobes[rival.hue],
                won ? 2 : rival.hue + 5,
                size: 110),
            Text(won ? 'The tower is yours' : 'Outplayed',
                style: ink(44, height: 1.1, title: true)),
            Text(
                won
                    ? 'All three rivals have yielded.'
                    : '${rival.name} ${rival.title} wins duel '
                        '${c.run.rivalIndex + 1} of ${rivals.length}.',
                style: ink(18, italic: true)),
            const SizedBox(height: 14),
            Row(mainAxisSize: MainAxisSize.min, children: [
              InkButton('New run', fontSize: 20, onTap: c.newRun),
              const SizedBox(width: 12),
              InkButton('Title', color: Pal.sky, onTap: c.toTitle),
            ]),
          ],
        ),
      ),
    );
  }
}
