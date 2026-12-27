/// All the data-driven content: familiars, spells, runes and rival wizards.
library;

enum FamiliarId {
  owl,
  toad,
  fox,
  raven,
  cat,
  moth,
  snail,
  salamander,
  rat,
  drake
}

class Familiar {
  final FamiliarId id;
  final String name;
  final String text;
  final int price;
  const Familiar(this.id, this.name, this.text, this.price);
}

const familiars = <FamiliarId, Familiar>{
  FamiliarId.owl: Familiar(FamiliarId.owl, 'Lantern Owl',
      'Each extra turn adds +2 mult instead of +1.', 7),
  FamiliarId.toad: Familiar(FamiliarId.toad, 'Bog Toad',
      'Stones you capture are worth double chips.', 6),
  FamiliarId.fox: Familiar(FamiliarId.fox, 'Ember Fox',
      '+1 chip every time a sow puts a stone in your store.', 5),
  FamiliarId.raven: Familiar(FamiliarId.raven, 'Hoarding Raven',
      '+2 mult for the turn when you sow a pit of 6 or more stones.', 5),
  FamiliarId.cat: Familiar(
      FamiliarId.cat, 'Coin Cat', 'Earn 2 gold every time you capture.', 4),
  FamiliarId.moth: Familiar(FamiliarId.moth, 'Dusk Moth',
      '+1 mult for every 2 empty pits on your side.', 5),
  FamiliarId.snail: Familiar(FamiliarId.snail, 'Patient Snail',
      '+3 chips when you sow a pit holding exactly one stone.', 5),
  FamiliarId.salamander: Familiar(
      FamiliarId.salamander,
      'Salamander',
      'Whenever the board is set, 6 of your stones become embers '
          '(worth 3 chips to whoever stores them).',
      5),
  FamiliarId.rat: Familiar(
      FamiliarId.rat,
      'Pack Rat',
      '+1 chip on every strike for every 2 captures you have made this run.',
      6),
  FamiliarId.drake: Familiar(FamiliarId.drake, 'Storm Drake',
      'Doubles your mult on a turn with 2 or more extra turns.', 7),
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

/// Runes are carved into one of your six pits and stay for the whole run.
enum RuneId { power, plenty, ward }

class Rune {
  final RuneId id;
  final String name;
  final String text;
  final int price;
  const Rune(this.id, this.name, this.text, this.price);
}

const runes = <RuneId, Rune>{
  RuneId.power: Rune(RuneId.power, 'Rune of Power',
      'Sowing from this pit adds +1 mult for the turn.', 5),
  RuneId.plenty: Rune(RuneId.plenty, 'Rune of Plenty',
      'Once a turn, after you sow from this pit, a new stone grows in it.', 5),
  RuneId.ward: Rune(
      RuneId.ward, 'Warding Rune', 'Stones in this pit cannot be captured.', 4),
};

/// A rival's signature rule.
enum Twist { none, brambles, tempest }

const twistText = <Twist, String>{
  Twist.none: '',
  Twist.brambles: 'Brambles: her captures are worth double chips.',
  Twist.tempest: 'Tempest: his extra turns add +2 mult.',
};

class Rival {
  final String name;
  final String title;
  final int hp;
  final int mult;

  /// Skill, as an index into `aiLevels` (0 = Fumbler .. 5 = Master).
  final int level;
  final int hue;
  final Twist twist;
  const Rival(this.name, this.title, this.hp, this.mult, this.level, this.hue,
      [this.twist = Twist.none]);

  Rival tuned(int level, double hpScale) => Rival(
      name, title, (hp * hpScale / 5).round() * 5, mult, level, hue, twist);
}

const rivals = <Rival>[
  Rival('Brindle', 'the Apprentice', 60, 1, 1, 0),
  Rival('Morwen', 'the Hedge-witch', 130, 1, 2, 1, Twist.brambles),
  Rival('Quillon', 'the Archmage', 210, 1, 3, 2, Twist.tempest),
];

/// How hard a run is: the skill of each rival in turn and their health.
class Difficulty {
  final String name;
  final String blurb;
  final List<int> levels;
  final double hpScale;
  const Difficulty(this.name, this.blurb, this.levels, this.hpScale);
}

const difficulties = <Difficulty>[
  Difficulty('Novice', 'Rivals fumble. Learn the ropes.', [0, 0, 1], 0.8),
  Difficulty('Apprentice', 'Rivals make plenty of mistakes.', [0, 1, 2], 1.0),
  Difficulty('Adept', 'Rivals play a sound game.', [1, 2, 3], 1.0),
  Difficulty('Archmage', 'Rivals plan ahead and punish slips.', [2, 4, 5], 1.0),
];

/// Tunable rules, so the simulator can compare variants without code edits.
class Rules {
  final int stonesPerPit;

  /// Mult both wizards gain each time the board is reset.
  final int stormStep;

  /// How hard swept-home stones strike: 1 = full chips, 0 = not at all.
  final double sweepScale;

  /// Whether the rival moves first.
  final bool rivalFirst;
  const Rules(
      {this.stonesPerPit = 4,
      this.stormStep = 1,
      this.sweepScale = 1,
      this.rivalFirst = false});
}

const playerMaxHp = 80;
const maxFamiliars = 4;
const maxSpells = 3;

Familiar familiarOf(FamiliarId id) => familiars[id]!;
Spell spellOf(SpellId id) => spells[id]!;
Rune runeOf(RuneId id) => runes[id]!;
