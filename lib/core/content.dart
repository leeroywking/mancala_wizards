/// All the data-driven content: familiars, spells and rival wizards.
library;

enum FamiliarId { owl, toad, fox, raven, cat, moth, snail, salamander }

class Familiar {
  final FamiliarId id;
  final String name;
  final String text;
  final int price;
  const Familiar(this.id, this.name, this.text, this.price);
}

const familiars = <FamiliarId, Familiar>{
  FamiliarId.owl: Familiar(FamiliarId.owl, 'Lantern Owl',
      'Each extra turn in a row adds +1 mult to your next move.', 6),
  FamiliarId.toad: Familiar(FamiliarId.toad, 'Bog Toad',
      'Stones you capture are worth double chips.', 6),
  FamiliarId.fox: Familiar(FamiliarId.fox, 'Ember Fox',
      '+2 chips on any move that puts a stone in your store.', 5),
  FamiliarId.raven: Familiar(FamiliarId.raven, 'Hoarding Raven',
      '+1 mult when you sow a pit of 6 or more stones.', 5),
  FamiliarId.cat: Familiar(
      FamiliarId.cat, 'Coin Cat', 'Earn 2 gold every time you capture.', 4),
  FamiliarId.moth: Familiar(FamiliarId.moth, 'Dusk Moth',
      '+1 mult while your store holds fewer stones than your rival\'s.', 5),
  FamiliarId.snail: Familiar(FamiliarId.snail, 'Patient Snail',
      '+4 chips when you sow a pit holding exactly one stone.', 5),
  FamiliarId.salamander: Familiar(
      FamiliarId.salamander,
      'Salamander',
      'Whenever the board is set, 3 of your stones become embers '
          '(worth 3 chips to whoever stores them).',
      5),
};

enum SpellId { gust, kindle, mend, mirror }

class Spell {
  final SpellId id;
  final String name;
  final String text;
  final int price;
  final bool needsPit;
  const Spell(this.id, this.name, this.text, this.price, this.needsPit);
}

const spells = <SpellId, Spell>{
  SpellId.gust: Spell(SpellId.gust, 'Gust',
      'Blow all stones in one of your pits one pit onward.', 3, true),
  SpellId.kindle: Spell(SpellId.kindle, 'Kindle',
      'Add 2 ember stones to one of your pits.', 3, true),
  SpellId.mend: Spell(SpellId.mend, 'Mend', 'Restore 12 health.', 3, false),
  SpellId.mirror: Spell(SpellId.mirror, 'Mirror',
      'Swap one of your pits with the pit facing it.', 4, true),
};

class Rival {
  final String name;
  final String title;
  final int hp;
  final int mult;

  /// 0 = careless, 1 = greedy, 2 = greedy and wary of your reply.
  final int cunning;
  final int hue;
  const Rival(
      this.name, this.title, this.hp, this.mult, this.cunning, this.hue);
}

const rivals = <Rival>[
  Rival('Brindle', 'the Apprentice', 30, 1, 0, 0),
  Rival('Morwen', 'the Hedge-witch', 60, 1, 1, 1),
  Rival('Quillon', 'the Archmage', 100, 2, 2, 2),
];

const playerMaxHp = 40;
const maxFamiliars = 4;
const maxSpells = 3;

Familiar familiarOf(FamiliarId id) => familiars[id]!;
Spell spellOf(SpellId id) => spells[id]!;
