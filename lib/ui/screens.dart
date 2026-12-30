import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../core/board.dart';
import '../core/content.dart';
import '../game/run_controller.dart';
import '../game/tutorial.dart';
import 'journey.dart';
import 'opening.dart';
import 'story.dart';
import 'art.dart';
import 'board_reader.dart';
import 'duel_game.dart';
import 'fx/duel_widgets.dart';
import 'watercolor.dart';
import 'widgets.dart';

const _rules = '''
You are an apprentice carrying a letter for the Archmage. Every wizard on the road knows the way to the tower, and not one will tell you until you have played them at mancala.

Tap one of your pits (the bottom row) to sow its stones one at a time, counter-clockwise.

Every stone that lands in your store, on the right, adds chips to this turn's tally. A plain stone is 1 chip, an ember is 3. A star stone adds +1 mult for the turn. A gold stone pays you 1 gold.

End a sow in your store and you move again, with +1 mult. Chain extra turns to build a big tally before it lands.

End in an empty pit of your own and you capture the stones facing it.

When your turn passes, the tally strikes your rival for chips × mult.

When either row runs dry, both wizards sweep the stones left on their own row into their store, and those strike too. Then the board is set afresh and the storm adds +1 mult to both wizards.

A violet double ring marks a pit that earns an extra turn. A red ring marks a capture.

Your rival's pits wear the same rings. They show what your rival is set up to do next, so look for a move that spoils it.

A run is nine duels across three lands: Russetwood, Lanternmire and Cloudstair. Every third duel is a boss who bends a rule. A coin toss decides who moves first, and each board is laid out a little differently.

Nobody is beaten before they have played: until both wizards have had a turn, a ward keeps a quarter of your health safe.

Familiars and pit runes last the whole run. Spells are used once and do not cost your turn. A Phoenix Feather lets you fight a lost duel again.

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
              // Scrolls when large text makes it taller than the screen.
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Mancala Wizards',
                          style: ink(52, height: 1, title: true)),
                      const SizedBox(height: 6),
                      Text(errandFor(c.difficulty).tagline,
                          key: const Key('tagline'),
                          style: ink(18, italic: true)),
                      const SizedBox(height: 22),
                      if (c.hasSave) ...[
                        InkButton('Continue your run',
                            fontSize: 21, onTap: c.continueRun),
                        if (c.savedCaption != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 6, top: 2),
                            child: Text(c.savedCaption!,
                                style: ink(13, italic: true)),
                          ),
                        const SizedBox(height: 10),
                      ],
                      Wrap(
                          spacing: 14,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            InkButton(c.hasSave ? 'New run' : 'Begin a run',
                                fontSize: c.hasSave ? 17 : 21,
                                color: c.hasSave ? Pal.sky : Pal.gold,
                                onTap: () => startRun(context, c)),
                            InkButton('Tutorial',
                                color: Pal.teal, onTap: c.startTutorial),
                            InkButton('Rules',
                                color: Pal.sky,
                                onTap: () => showInfo(context,
                                    icon: const SizedBox.shrink(),
                                    name: 'Rules',
                                    maxWidth: 620,
                                    text: _rules.trim())),
                          ]),
                      const SizedBox(height: 10),
                      Wrap(spacing: 10, runSpacing: 8, children: [
                        InkButton('Story',
                            key: const Key('story'),
                            color: const Color(0xFFCFC3EC),
                            fontSize: 14,
                            onTap: () => showStory(context, c)),
                        const FeelToggles(),
                        const OptionsButton(),
                        if (c.canChooseTier) ...[
                          InkButton(
                              'Errand: ${errandFor(c.difficulty).name}'
                              '${c.difficulty < firstTier ? ' (gentle)' : ''}',
                              key: const Key('tier'),
                              color: Pal.paperDark,
                              fontSize: 14,
                              onTap: c.cycleTier),
                        ],
                      ]),
                      if (c.canChooseTier)
                        Padding(
                          padding: const EdgeInsets.only(top: 4, left: 4),
                          child: Text(difficulties[c.difficulty].blurb,
                              style: ink(13, italic: true)),
                        ),
                    ],
                  ),
                ),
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
      required this.says,
      required this.onTap});
  final Widget icon;
  final String name, text, button;

  /// What a screen reader calls the button, such as "Buy Bog Toad, 6 gold".
  final String says;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(4),
        child: WashCard(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
          child: Column(
            children: [
              icon,
              Text(name,
                  textAlign: TextAlign.center, style: ink(16, height: 1.05)),
              const SizedBox(height: 2),
              // Long text at a large size scrolls; it is never cut off.
              Expanded(
                child: SingleChildScrollView(
                  child: Text(text,
                      textAlign: TextAlign.center,
                      style: ink(13, height: 1.15)),
                ),
              ),
              const SizedBox(height: 2),
              InkButton(button, fontSize: 15, says: says, onTap: onTap),
            ],
          ),
        ),
      );
}

/// Offer cards side by side, each wide enough for the longest word in its
/// name. When large text means they no longer all fit, the row scrolls
/// sideways instead of squeezing the words apart.
class _CardRow extends StatefulWidget {
  const _CardRow({required this.names, required this.children});
  final List<String> names;

  /// One `Expanded` per card, as a plain row would take them.
  final List<Widget> children;
  @override
  State<_CardRow> createState() => _CardRowState();
}

class _CardRowState extends State<_CardRow> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    var widest = 0.0;
    for (final word in widget.names.expand((n) => n.split(' '))) {
      final tp = TextPainter(
          text: TextSpan(text: word, style: ink(16, height: 1.05)),
          textScaler: scaler,
          textDirection: TextDirection.ltr)
        ..layout();
      if (tp.width > widest) widest = tp.width;
      tp.dispose();
    }
    // The card's own padding and border on both sides of the name.
    final least = widest + 28;
    return LayoutBuilder(builder: (context, box) {
      final each = box.maxWidth / widget.children.length;
      if (each >= least) {
        return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: widget.children);
      }
      return Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        child: ListView(
          key: const Key('cardScroll'),
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          children: [
            for (final w in widget.children)
              SizedBox(width: least, child: (w as Expanded).child),
          ],
        ),
      );
    });
  }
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
                          says: 'Choose ${familiarOf(f).name}',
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
  String _said = '';

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_key);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    super.dispose();
  }

  /// Keys 1 to 6 are a tap on the player's pits 1 to 6, unless a menu or
  /// panel is open over the duel.
  bool _key(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    final n = int.tryParse(event.character ?? '');
    if (n == null || n < 1 || n > Board.pitsPerSide) return false;
    widget.c.tapPit(0, n - 1);
    return true;
  }

  /// Reads each new line of the banner (or the lesson) to a screen reader.
  void _announce(String line) {
    if (line.isEmpty || line == _said) return;
    _said = line;
    SemanticsService.announce(line, TextDirection.ltr);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final d = c.duel!;
    final v = c.view!;
    final rival = c.rival;
    final yourTurn = v.current == 0;
    final big = MediaQuery.textScalerOf(context).scale(1) > 1.05;
    _announce(c.inLesson ? c.lessonText : c.banner);
    return Paper(
      child: Stack(
        children: [
          if (!c.inTutorial) Positioned.fill(child: BiomeTint(c.run.act)),
          Column(
            children: [
              if (c.inLesson)
                _LessonBar(c)
              else
                // Rival bar. Large text gets a taller bar, not smaller words.
                SizedBox(
                  height: big ? 76 : 60,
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
                                text: rivalNotes(rival)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PortraitFx(
                                  side: 1,
                                  child: WizardPortrait(
                                      Pal.rivalRobes[rival.hue], rival.hue + 5,
                                      size: 58),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(rival.name,
                                          maxLines: 1,
                                          softWrap: false,
                                          style: ink(18, height: 1)),
                                      Text(
                                          rival.twists.isEmpty
                                              ? rival.title
                                              : rival.twists
                                                  .map((t) => twistName[t])
                                                  .join(' · '),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: ink(13,
                                              italic: true, height: 1.05)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                            width: big ? 84 : 130,
                            child: DrainHpBar(v.hp[1], d.maxHp[1])),
                        const SizedBox(width: 6),
                        MultPop(yourTurn
                            ? d.baseMult[1] +
                                v.storm +
                                (rival.has(Twist.fury) &&
                                        v.hp[1] * 2 <= d.maxHp[1]
                                    ? furyMult
                                    : 0)
                            : v.mult),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            c.banner,
                            maxLines: big ? 3 : 2,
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
                        else ...[
                          Text(
                              '${biomeNames[c.run.act]}\n'
                              '${c.run.rivalIndex + 1} of $runLength',
                              textAlign: TextAlign.center,
                              style: ink(13,
                                  height: 1.05,
                                  color: biomeLooks[c.run.act].ink)),
                          const SizedBox(width: 6),
                          _MenuButton(c),
                        ],
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: Stack(
                  children: [
                    GameWidget(game: game),
                    Positioned.fill(child: BoardReader(game, c)),
                  ],
                ),
              ),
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
                            const PortraitFx(
                                side: 0,
                                child: WizardPortrait(Pal.teal, 2, size: 60)),
                            const SizedBox(width: 6),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('You', style: ink(18, height: 1)),
                                Text(
                                    c.opening != null
                                        ? 'the board is dealt…'
                                        : yourTurn
                                            ? 'your turn'
                                            : 'waiting…',
                                    style: ink(13, italic: true)),
                              ],
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                                width: 150,
                                child: DrainHpBar(v.hp[0], d.maxHp[0],
                                    color: Pal.teal)),
                            const SizedBox(width: 6),
                            MultPop(
                                yourTurn ? v.mult : d.baseMult[0] + v.storm),
                            const SizedBox(width: 10),
                            for (final f in c.inTutorial
                                ? const <FamiliarId>[]
                                : c.run.familiars)
                              GestureDetector(
                                onTap: () => showInfo(context,
                                    icon: FamiliarIcon(f),
                                    name: familiarOf(f).name,
                                    text: v.asleep == f
                                        ? '${familiarOf(f).text}\n\nAsleep '
                                            'until the board is next set.'
                                        : familiarOf(f).text),
                                child: Opacity(
                                  opacity: v.asleep == f ? 0.3 : 1,
                                  child: FamiliarIcon(f, size: 46),
                                ),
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
                            if (!c.inTutorial && c.run.feathers > 0) ...[
                              const SizedBox(width: 10),
                              GestureDetector(
                                onTap: () => showInfo(context,
                                    icon: const BoonIcon(BoonId.feather),
                                    name: 'Phoenix Feather '
                                        '×${c.run.feathers}',
                                    text: boonOf(BoonId.feather).text),
                                child: const BoonIcon(BoonId.feather, size: 34),
                              ),
                            ],
                            const SizedBox(width: 10),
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
                      const SizedBox(height: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Text(tutorialOutro,
                            textAlign: TextAlign.center,
                            style: ink(14, italic: true)),
                      ),
                      const SizedBox(height: 12),
                      InkButton('Begin a run', onTap: c.newRun),
                    ] else ...[
                      Text(
                          c.run.rivalIndex % duelsPerAct == duelsPerAct - 1
                              ? '${rival.name} tips their hat and shows you '
                                  'the road out of ${biomeNames[c.run.act]}.'
                              : '${rival.name} tips their hat and points '
                                  'the way.',
                          textAlign: TextAlign.center,
                          style: ink(15, italic: true)),
                      Text('You earn ${c.lastReward} gold.', style: ink(18)),
                      const SizedBox(height: 12),
                      InkButton(
                          c.run.boonOffer != null
                              ? 'Claim a boon'
                              : 'Visit the stall',
                          onTap: c.afterWin),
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
                        says: c.run.runes[i] == null
                            ? 'Pit ${i + 1}'
                            : 'Pit ${i + 1}, replacing its rune',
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
    final stallButtons = <Widget>[
      InkButton('Tonic +$tonicHp health (${run.tonicPrice})',
          key: const Key('tonic'),
          fontSize: 15,
          color: Pal.blood,
          onTap:
              run.canBuyTonic ? () => c.shopAction((r) => r.buyTonic()) : null),
      GoldTag(run.gold),
      InkButton('Reroll (${shop.rerollCost})',
          fontSize: 15,
          color: Pal.sky,
          onTap: run.canReroll ? () => c.shopAction((r) => r.reroll()) : null),
    ];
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
                  // One line where there is room. At large text, or on a
                  // narrow phone, it wraps to two sooner than shrink the
                  // heading.
                  if (MediaQuery.textScalerOf(context).scale(1) > 1.05 ||
                      MediaQuery.sizeOf(context).width < 700)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text('The Wandering Stall',
                              style: ink(26, title: true)),
                        ),
                        ...stallButtons,
                      ],
                    )
                  else
                    Row(
                      children: [
                        const SizedBox(width: 6),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text('The Wandering Stall',
                                style: ink(26, title: true)),
                          ),
                        ),
                        for (final b in stallButtons) ...[
                          const SizedBox(width: 8),
                          b,
                        ],
                      ],
                    ),
                  Expanded(
                    child: _CardRow(
                      names: [
                        for (final f in shop.familiarOffers)
                          f == null ? '' : familiarOf(f).name,
                        shop.runeOffer == null
                            ? ''
                            : runeOf(shop.runeOffer!).name,
                        for (final sp in shop.spellOffers)
                          sp == null ? '' : spellOf(sp).name,
                      ],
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
                                        '${familiarOf(shop.familiarOffers[i]!).price}g',
                                    says:
                                        'Buy ${familiarOf(shop.familiarOffers[i]!).name}, '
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
                                  button: '${runeOf(shop.runeOffer!).price}g',
                                  says: 'Buy ${runeOf(shop.runeOffer!).name}, '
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
                                        '${spellOf(shop.spellOffers[i]!).price}g',
                                    says:
                                        'Buy ${spellOf(shop.spellOffers[i]!).name}, '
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
                                'Health ${run.maxHp}'
                                '${run.strikeBonus > 0 ? '  ·  strikes +${run.strikeBonus}' : ''}'
                                '${run.feathers > 0 ? '  ·  feathers ${run.feathers}' : ''}\n'
                                'Familiars ${run.familiars.length}/${run.familiarSlots}'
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
                                    child: Semantics(
                                      button: true,
                                      label: '${familiarOf(f).name}. '
                                          'Tap to read about it or sell it.',
                                      child: SizedBox(
                                        width: 48,
                                        height: 48,
                                        child: Center(
                                            child: FamiliarIcon(f, size: 46)),
                                      ),
                                    ),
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
                    Row(children: [
                      MiniTrail(run),
                    ]),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        WizardPortrait(Pal.rivalRobes[next.hue], next.hue + 5,
                            size: 40),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                              '${next.boss ? 'Next, the boss' : (run.rivalIndex + 1) % duelsPerAct == 0 ? 'Onward to ${biomeNames[(run.rivalIndex + 1) ~/ duelsPerAct]}' : 'Next'}: '
                              '${next.name} ${next.title}\n'
                              '${next.hp} health'
                              '${next.twists.isEmpty ? '' : ' · ${next.twists.map((t) => twistName[t]).join(' · ')}'}',
                              style: ink(13, height: 1.15)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Side by side, or one over the other when large text
                    // makes them too wide; never shrunk.
                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          InkButton('To the duel', onTap: c.nextDuel),
                          _MenuButton(c),
                        ],
                      ),
                    ),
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

class EndScreen extends StatefulWidget {
  const EndScreen(this.c, {super.key});
  final RunController c;
  @override
  State<EndScreen> createState() => _EndScreenState();
}

class _EndScreenState extends State<EndScreen> {
  RunController get c => widget.c;

  /// A won journey ends with the Archmage's cutscene before the summary.
  late bool _scene = c.phase == Phase.victory && c.speed > 0;

  @override
  Widget build(BuildContext context) {
    final won = c.phase == Phase.victory;
    if (_scene) {
      return OpeningScene(
          scene: errandFor(c.run.difficulty).outro,
          onDone: () => setState(() => _scene = false));
    }
    final rival = c.run.rival;
    final feathers = c.run.feathers;
    final retry = !won && feathers > 0;
    return Paper(
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: SizedBox(
                    height: 88,
                    child: TrailStrip(c.run, fallen: !won, allDone: won)),
              ),
              WizardPortrait(won ? Pal.teal : Pal.rivalRobes[rival.hue],
                  won ? 2 : rival.hue + 5,
                  size: 64),
              Text(won ? errandFor(c.run.difficulty).done : 'Outplayed',
                  style: ink(44, height: 1.1, title: true)),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Text(
                    won
                        ? errandFor(c.run.difficulty).ending
                        : '${rival.name} stopped you in '
                            '${biomeNames[c.run.act]}, duel '
                            '${c.run.rivalIndex + 1} of $runLength.',
                    textAlign: TextAlign.center,
                    style: ink(17, italic: true)),
              ),
              if (won && c.newlyUnlocked != null)
                Text(
                    'A new errand: ${errandFor(c.newlyUnlocked!).name}. '
                    'The wizards on the road will play sharper.',
                    key: const Key('unlocked'),
                    style: ink(16)),
              const SizedBox(height: 12),
              if (retry) ...[
                InkButton('Burn a Phoenix Feather and fight again',
                    key: const Key('retry'), fontSize: 20, onTap: c.retryDuel),
                const SizedBox(height: 8),
              ],
              Row(mainAxisSize: MainAxisSize.min, children: [
                InkButton('New run',
                    fontSize: retry ? 16 : 20,
                    color: retry ? Pal.sky : Pal.gold,
                    onTap: () => startRun(context, c)),
                const SizedBox(width: 12),
                InkButton('Title', color: Pal.sky, onTap: c.abandon),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a rival brings to the duel, for info cards.
String rivalNotes(Rival r) => [
      if (r.boss) 'A boss. Beat them to claim a boon.',
      '${r.hp} health.',
      if (r.twists.isEmpty) 'No special tricks.',
      for (final t in r.twists) '${twistName[t]}: ${twistText[t]}',
    ].join('\n\n');

/// The card shown before every duel: where you are in the run and who
/// you are about to face.
class IntroScreen extends StatelessWidget {
  const IntroScreen(this.c, {super.key});
  final RunController c;
  @override
  Widget build(BuildContext context) {
    final run = c.run;
    final rival = run.rival;
    final red = darken(Pal.blood, 0.2);
    return Paper(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
        child: Column(
          children: [
            SizedBox(
              height:
                  (MediaQuery.sizeOf(context).height * 0.26).clamp(88.0, 110.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                      child: TrailStrip(run,
                          key: ValueKey('trail${run.rivalIndex}'),
                          walkFrom: c.walkFrom)),
                  const SizedBox(width: 8),
                  _MenuButton(c),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Center(
                      child: LayoutBuilder(
                        builder: (context, box) => WizardPortrait(
                            Pal.rivalRobes[rival.hue], rival.hue + 5,
                            size: min(box.maxHeight, box.maxWidth) * 0.92),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                                rival.boss
                                    ? (run.lastRival
                                        ? 'The final duel'
                                        : '${biomeNames[run.act]}  ·  the boss')
                                    : journeyCaption(run),
                                style: ink(16,
                                    italic: true,
                                    color: rival.boss ? red : Pal.ink)),
                            Text('${rival.name} ${rival.title}',
                                style: ink(34, height: 1.05, title: true)),
                            const SizedBox(height: 2),
                            Text('${rival.hp} health against your ${run.maxHp}',
                                style: ink(17)),
                            if (run.rivalIndex % duelsPerAct == 0)
                              Text(biomeFlavour[run.act],
                                  style: ink(15,
                                      italic: true,
                                      color: biomeLooks[run.act].ink)),
                            const SizedBox(height: 4),
                            Text(
                                errandFor(run.difficulty).asks[
                                    run.lastRival ? 2 : (rival.boss ? 1 : 0)],
                                style: ink(15, italic: true)),
                            if (rival.twists.isEmpty)
                              Text('No special tricks.',
                                  style: ink(16, italic: true)),
                            for (final t in rival.twists)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text.rich(
                                  TextSpan(children: [
                                    TextSpan(
                                        text: '${twistName[t]}  ',
                                        style: ink(18, color: red)),
                                    TextSpan(
                                        text: twistText[t], style: ink(16)),
                                  ]),
                                ),
                              ),
                            const SizedBox(height: 10),
                            InkButton('Duel!',
                                fontSize: 21, onTap: c.beginDuel),
                          ],
                        ),
                      ),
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
}

/// Choose one of three boons after a boss falls.
class BoonScreen extends StatelessWidget {
  const BoonScreen(this.c, {super.key});
  final RunController c;
  @override
  Widget build(BuildContext context) => Paper(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(40, 10, 40, 14),
          child: Column(
            children: [
              Text('The boss leaves a boon behind',
                  style: ink(28, title: true)),
              Text('You leave ${biomeNames[c.run.act]} behind.',
                  style: ink(14, italic: true)),
              const SizedBox(height: 6),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final b in c.run.boonOffer ?? const <BoonId>[])
                      Expanded(
                        child: _OfferCard(
                          icon: BoonIcon(b, size: 70),
                          name: boonOf(b).name,
                          text: boonOf(b).text,
                          button: 'Take',
                          says: 'Take ${boonOf(b).name}',
                          onTap: () => c.takeBoon(b),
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

/// Opens the pause menu: carry on, save and leave, or give up the run.
class _MenuButton extends StatelessWidget {
  const _MenuButton(this.c);
  final RunController c;
  @override
  Widget build(BuildContext context) =>
      InkButton('Menu', key: const Key('menu'), color: Pal.sky, fontSize: 14,
          onTap: () {
        var sure = false;
        showDialog<void>(
            context: context,
            barrierColor: Pal.ink.withValues(alpha: 0.35),
            builder: (ctx) => StatefulBuilder(
                  builder: (ctx, setState) => Center(
                    child: Material(
                      type: MaterialType.transparency,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                            color: Pal.paper,
                            borderRadius: BorderRadius.circular(18)),
                        child: WashCard(
                          color: Pal.paper,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 26, vertical: 10),
                          child: SingleChildScrollView(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 300),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('Paused', style: ink(26, title: true)),
                                  Text(
                                      '${difficulties[c.run.difficulty].name} rivals  ·  '
                                      '${journeyCaption(c.run)}',
                                      textAlign: TextAlign.center,
                                      style: ink(14, italic: true)),
                                  const SizedBox(height: 8),
                                  InkButton('Back to the game',
                                      onTap: () => Navigator.of(ctx).pop()),
                                  const SizedBox(height: 8),
                                  InkButton('Save and quit to title',
                                      key: const Key('saveQuit'),
                                      color: Pal.sky,
                                      fontSize: 15, onTap: () {
                                    Navigator.of(ctx).pop();
                                    c.toTitle();
                                  }),
                                  const SizedBox(height: 8),
                                  InkButton(
                                      sure
                                          ? 'Really give up? Tap again'
                                          : 'Give up this run',
                                      key: const Key('giveUp'),
                                      color: Pal.blood,
                                      fontSize: 15, onTap: () {
                                    if (!sure) {
                                      setState(() => sure = true);
                                      return;
                                    }
                                    Navigator.of(ctx).pop();
                                    c.abandon();
                                  }),
                                  const SizedBox(height: 8),
                                  const FeelToggles(),
                                  const SizedBox(height: 8),
                                  const OptionsButton(),
                                  const SizedBox(height: 4),
                                  Text('Your duel is saved after every move.',
                                      textAlign: TextAlign.center,
                                      style: ink(12, italic: true)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ));
      });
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
