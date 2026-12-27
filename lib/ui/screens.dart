import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/content.dart';
import '../game/run_controller.dart';
import '../game/tutorial.dart';
import 'art.dart';
import 'duel_game.dart';
import 'watercolor.dart';
import 'widgets.dart';

const _rules = '''
Tap one of your pits (the bottom row) to sow its stones one at a time, counter-clockwise.

Every stone that lands in your store, on the right, adds chips to this turn's tally. A plain stone is 1 chip, an ember is 3.

End a sow in your store and you move again, with +1 mult. Chain extra turns to build a big tally before it lands.

End in an empty pit of your own and you capture the stones facing it.

When your turn passes, the tally strikes your rival for chips × mult.

When either row runs dry, both wizards sweep the stones left on their own row into their store, and those strike too. Then the board is set afresh and the storm adds +1 mult to both wizards.

A bright double ring marks a pit that earns an extra turn. A red ring marks a capture.

Familiars and pit runes last the whole run. Spells are used once and do not cost your turn.

New here? The Tutorial on the title screen teaches all of this by doing.''';

class TitleScreen extends StatelessWidget {
  const TitleScreen(this.c, {super.key});
  final RunController c;
  @override
  Widget build(BuildContext context) => Paper(
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Center(
                child: Art.of('title') == null
                    ? const WizardPortrait(Pal.teal, 2, size: 210)
                    : const Padding(
                        padding: EdgeInsets.all(6),
                        child: PaintedScene('title'),
                      ),
              ),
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
                    InkButton('Begin a run',
                        fontSize: 21,
                        onTap: () => _chooseDifficulty(context, c)),
                    const SizedBox(width: 14),
                    InkButton('Tutorial',
                        color: Pal.teal, onTap: c.startTutorial),
                    const SizedBox(width: 14),
                    InkButton('How to play',
                        color: Pal.sky,
                        onTap: () => showInfo(context,
                            icon: const SizedBox.shrink(),
                            name: 'How to play',
                            maxWidth: 620,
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
    final rival = c.rival;
    final yourTurn = v.current == 0;
    return Paper(
      child: Stack(
        children: [
          Column(
            children: [
              if (c.inLesson)
                _LessonBar(c)
              else
                // Rival bar.
                SizedBox(
                  height: 60,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: [
                        Flexible(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => showInfo(context,
                                icon: WizardPortrait(
                                    Pal.rivalRobes[rival.hue], rival.hue + 5),
                                name: '${rival.name} ${rival.title}',
                                text: rival.twist == Twist.none
                                    ? 'No special tricks. A fair first duel.'
                                    : twistText[rival.twist]!),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                WizardPortrait(
                                    Pal.rivalRobes[rival.hue], rival.hue + 5,
                                    size: 58),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(rival.name,
                                          style: ink(18, height: 1)),
                                      Text(
                                          rival.twist == Twist.none
                                              ? rival.title
                                              : twistText[rival.twist]!
                                                  .split(':')
                                                  .first,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: ink(13, italic: true)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(width: 130, child: HpBar(v.hp[1], d.maxHp[1])),
                        const SizedBox(width: 6),
                        MultBadge(yourTurn ? d.baseMult[1] + v.storm : v.mult),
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
                        if (c.inTutorial)
                          InkButton('Skip',
                              color: Pal.sky, fontSize: 14, onTap: c.toTitle)
                        else
                          Text(
                              'Duel ${c.run.rivalIndex + 1} of ${rivals.length}',
                              style: ink(14)),
                      ],
                    ),
                  ),
                ),
              Expanded(child: GameWidget(game: game)),
              // Player bar.
              SizedBox(
                height: 64,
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
                            const WizardPortrait(Pal.teal, 2, size: 60),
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
                            MultBadge(
                                yourTurn ? v.mult : d.baseMult[0] + v.storm),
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
                    if (c.inTutorial) ...[
                      Text('You know the rules. Now face real rivals.',
                          style: ink(18)),
                      const SizedBox(height: 12),
                      InkButton('Begin a run', onTap: () => c.newRun(0)),
                    ] else ...[
                      Text('You earn ${c.lastReward} gold.', style: ink(18)),
                      const SizedBox(height: 12),
                      InkButton('Visit the stall', onTap: c.toShop),
                    ],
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

  /// Ask which of the six pits to carve the offered rune into.
  void _carve(BuildContext context, RunController c) {
    final rune = runeOf(c.run.shop!.runeOffer!);
    showDialog<void>(
      context: context,
      barrierColor: Pal.ink.withValues(alpha: 0.35),
      builder: (ctx) => Center(
        child: WashCard(
          color: Pal.paper,
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Carve the ${rune.name} into which pit?', style: ink(20)),
              Text('Pit 1 is on your left, pit 6 is next to your store.',
                  style: ink(14, italic: true)),
              const SizedBox(height: 10),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 6; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: InkButton(
                        c.run.runes[i] == null ? '${i + 1}' : '${i + 1}*',
                        key: ValueKey('carve$i'),
                        color: c.run.runes[i] == null ? Pal.gold : Pal.sky,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          c.shopAction((r) => r.buyRune(i));
                        },
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text('* already holds a rune, which would be replaced',
                  style: ink(13, italic: true)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final run = c.run;
    final shop = run.shop!;
    final next = run.rivalAt(run.rivalIndex + 1);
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
                        Expanded(
                          child: shop.runeOffer == null
                              ? const _SoldCard()
                              : _OfferCard(
                                  icon: RuneIcon(shop.runeOffer!, size: 52),
                                  name: runeOf(shop.runeOffer!).name,
                                  text: runeOf(shop.runeOffer!).text,
                                  button:
                                      '${runeOf(shop.runeOffer!).price} gold',
                                  onTap: run.canBuyRune
                                      ? () => _carve(context, c)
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
                    Expanded(
                      child: SingleChildScrollView(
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
                                        onAction: () => c.shopAction(
                                            (r) => r.sellFamiliar(f))),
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
                            const SizedBox(height: 4),
                            Text('Pit runes', style: ink(14)),
                            Row(
                              children: [
                                for (var i = 0; i < run.runes.length; i++)
                                  Expanded(
                                    child: run.runes[i] == null
                                        ? Center(
                                            child: Text('${i + 1}',
                                                style: ink(15, color: Pal.pit)))
                                        : GestureDetector(
                                            onTap: () => showInfo(context,
                                                icon: RuneIcon(run.runes[i]!),
                                                name:
                                                    '${runeOf(run.runes[i]!).name} (pit ${i + 1})',
                                                text:
                                                    runeOf(run.runes[i]!).text),
                                            child: RuneIcon(run.runes[i]!,
                                                size: 30),
                                          ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        WizardPortrait(Pal.rivalRobes[next.hue], next.hue + 5,
                            size: 40),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                              'Next: ${next.name} ${next.title}\n'
                              '${next.hp} health. ${twistText[next.twist]}',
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

/// The teacher's panel during scripted lessons: what to do, then what
/// just happened, with Next once the step is done.
class _LessonBar extends StatelessWidget {
  final RunController c;
  const _LessonBar(this.c);

  @override
  Widget build(BuildContext context) {
    final last = c.lesson == lessons.length - 1;
    return SizedBox(
      height: 92,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
        child: Row(
          children: [
            WizardPortrait(Pal.rivalRobes[tutor.hue], tutor.hue + 5, size: 62),
            const SizedBox(width: 8),
            Expanded(
              child: WashCard(
                color: Pal.paper,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Center(
                  child: Text(
                    c.lessonText,
                    key: const Key('lessonText'),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: ink(15.5, height: 1.12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Lesson ${c.lesson! + 1} of ${lessons.length}',
                    style: ink(13)),
                const SizedBox(height: 2),
                if (c.lessonDone)
                  InkButton(last ? 'Practice' : 'Next',
                      fontSize: 16, onTap: c.nextLesson)
                else
                  InkButton('Skip',
                      color: Pal.sky, fontSize: 14, onTap: c.toTitle),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Ask how strong the rivals should be, then start the run.
void _chooseDifficulty(BuildContext context, RunController c) {
  showDialog<void>(
    context: context,
    builder: (ctx) => Center(
      child: Material(
        type: MaterialType.transparency,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: DecoratedBox(
            decoration: BoxDecoration(
                color: Pal.paper, borderRadius: BorderRadius.circular(18)),
            child: WashCard(
              color: Pal.paper,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('How cunning are your rivals?',
                        style: ink(24, title: true)),
                    const SizedBox(height: 6),
                    for (var i = 0; i < difficulties.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 130,
                              child: InkButton(difficulties[i].name,
                                  key: Key('diff$i'),
                                  color: i == c.difficulty ? Pal.gold : Pal.sky,
                                  fontSize: 17, onTap: () {
                                Navigator.of(ctx).pop();
                                c.newRun(i);
                              }),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(difficulties[i].blurb,
                                  style: ink(15, height: 1.1)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
