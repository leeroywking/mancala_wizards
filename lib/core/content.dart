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
  drake,
  hare,
  magpie,
  hedgehog,
  bat,
  scarab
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
      'Whenever the board is set, 6 of your stones become embers. '
          'Embers you store are worth 6 chips, not 3.',
      5),
  FamiliarId.rat: Familiar(
      FamiliarId.rat,
      'Pack Rat',
      '+1 chip on every strike for every 3 captures you have made this run.',
      6),
  FamiliarId.drake: Familiar(FamiliarId.drake, 'Storm Drake',
      'Doubles your mult on a turn with 2 or more extra turns.', 7),
  FamiliarId.hare: Familiar(
      FamiliarId.hare,
      'Star Hare',
      'A star stone appears in your last pit whenever the board is set. '
          'Stars you store give +2 mult, not +1.',
      5),
  FamiliarId.magpie: Familiar(FamiliarId.magpie, 'Magpie',
      '+3 chips for every ember, star or gold stone you store.', 5),
  FamiliarId.hedgehog: Familiar(FamiliarId.hedgehog, 'Bristle Hedgehog',
      'Every rival strike deals 2 less damage.', 6),
  FamiliarId.bat: Familiar(
      FamiliarId.bat, 'Dusk Bat', 'Heal 5 health every time you capture.', 5),
  FamiliarId.scarab: Familiar(FamiliarId.scarab, 'Rune Scarab',
      '+1 mult for every 2 runes carved in your pits.', 6),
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

/// Rules a rival bends. Bosses have a signature twist; later rivals may
/// carry a random one.
enum Twist { brambles, tempest, stoneskin, leech, lullaby, fury, quick, hoard }

const stoneskinLimit = 4;
const furyMult = 2;

const twistName = <Twist, String>{
  Twist.brambles: 'Brambles',
  Twist.tempest: 'Tempest',
  Twist.stoneskin: 'Stoneskin',
  Twist.leech: 'Leech',
  Twist.lullaby: 'Lullaby',
  Twist.fury: 'Fury',
  Twist.quick: 'Quick',
  Twist.hoard: 'Hoard',
};

const twistText = <Twist, String>{
  Twist.brambles: 'This rival\'s captures are worth double chips.',
  Twist.tempest: 'This rival\'s extra turns add +2 mult.',
  Twist.stoneskin:
      'Your strikes of $stoneskinLimit damage or less are shrugged off.',
  Twist.leech: 'This rival heals for half the damage it deals.',
  Twist.lullaby:
      'Each time the board is set, one of your familiars falls asleep.',
  Twist.fury: 'Below half health, this rival gains +$furyMult mult.',
  Twist.quick: 'This rival always moves first.',
  Twist.hoard: 'This rival\'s pits start with one more stone each.',
};

class Rival {
  final String name;
  final String title;
  final int hp;
  final int mult;

  /// Skill, as an index into `aiLevels` (0 = Fumbler .. 5 = Master).
  final int level;

  /// Which portrait and robe colour to draw.
  final int hue;
  final List<Twist> twists;
  final bool boss;
  const Rival(this.name, this.title, this.hp, this.mult, this.level, this.hue,
      {this.twists = const [], this.boss = false});

  bool has(Twist t) => twists.contains(t);

  Map<String, dynamic> toJson() => {
        'name': name,
        'title': title,
        'hp': hp,
        'mult': mult,
        'level': level,
        'hue': hue,
        'twists': [for (final t in twists) t.name],
        'boss': boss,
      };

  factory Rival.fromJson(Map<String, dynamic> j) =>
      Rival(j['name'], j['title'], j['hp'], j['mult'], j['level'], j['hue'],
          twists: [for (final t in j['twists']) Twist.values.byName(t)],
          boss: j['boss']);
}

/// The lands a run crosses, one per act.
const biomeNames = ['Russetwood', 'Lanternmire', 'Cloudstair'];

/// A wizard who can turn up in a run, before health and skill are set.
/// [biome] is the land (and so the act) they are met in.
class Sheet {
  final String name;
  final String title;
  final int hue;
  final int biome;
  final List<Twist> twists;
  const Sheet(this.name, this.title, this.hue, this.biome,
      [this.twists = const []]);
}

/// Three ordinary wizards live in each land; two of them turn up in a run.
const regulars = <Sheet>[
  Sheet('Brindle', 'the Star Pupil', 0, 0),
  Sheet('Thistle', 'the Trickster', 7, 0),
  Sheet('Fern', 'the Forager', 12, 0),
  Sheet('Pip', 'the Pond-witch', 4, 1),
  Sheet('Bram', 'the Bog Hermit', 8, 1),
  Sheet('Sedge', 'the Eel-charmer', 13, 1),
  Sheet('Garrick', 'the Tinkerer', 5, 2),
  Sheet('Odalys', 'the Star-reader', 6, 2),
  Sheet('Sigrun', 'the Frost-singer', 14, 2),
];

/// Two bosses haunt each of the first two lands; one is met per run.
const bosses = <Sheet>[
  Sheet('Morwen', 'the Hedge-witch', 1, 0, [Twist.brambles]),
  Sheet('Nyx', 'the Dream-eater', 11, 0, [Twist.lullaby]),
  Sheet('Vesper', 'the Pale Countess', 10, 1, [Twist.leech]),
  Sheet('Grimsby', 'the Fenstone Warden', 9, 1, [Twist.stoneskin]),
];

const finalBoss =
    Sheet('Quillon', 'the Archmage', 2, 2, [Twist.tempest, Twist.fury]);

/// The roster before the lands, kept so runs saved by older versions
/// rebuild the same rivals.
const regularsV1 = <Sheet>[
  Sheet('Brindle', 'the Apprentice', 0, 0),
  Sheet('Pip', 'the Pond-witch', 4, 0),
  Sheet('Garrick', 'the Tinkerer', 5, 0),
  Sheet('Odalys', 'the Star-reader', 6, 0),
  Sheet('Thistle', 'the Trickster', 7, 0),
  Sheet('Bram', 'the Bog Hermit', 8, 0),
];
const bossesV1 = <Sheet>[
  Sheet('Morwen', 'the Hedge-witch', 1, 0, [Twist.brambles]),
  Sheet('Grimsby', 'the Stone Warden', 9, 0, [Twist.stoneskin]),
  Sheet('Vesper', 'the Pale Countess', 10, 0, [Twist.leech]),
  Sheet('Nyx', 'the Dream-eater', 11, 0, [Twist.lullaby]),
];

/// Twists an ordinary rival may pick up in the later acts.
const minorTwists = [Twist.quick, Twist.hoard, Twist.brambles, Twist.tempest];

const acts = 3;
const duelsPerAct = 3;
const runLength = acts * duelsPerAct;

/// Rival health at each step of the run, before the difficulty's scale.
const seatHp = <int>[35, 50, 75, 95, 115, 155, 175, 205, 270];

/// How hard a run is: rival skill at each step of the run, and their health.
class Difficulty {
  final String name;
  final String blurb;
  final List<int> levels;
  final double hpScale;

  /// Phoenix Feathers (second chances) you start the run with.
  final int feathers;
  const Difficulty(this.name, this.blurb, this.levels, this.hpScale,
      [this.feathers = 1]);
}

const difficulties = <Difficulty>[
  Difficulty('Novice', 'Rivals fumble. Learn the ropes.',
      [0, 0, 1, 0, 1, 1, 1, 1, 2], 0.8),
  Difficulty('Apprentice', 'Rivals make plenty of mistakes.',
      [0, 1, 1, 1, 1, 2, 2, 2, 3], 1.0),
  Difficulty(
      'Adept', 'Rivals play a sound game.', [1, 1, 2, 2, 2, 3, 3, 3, 4], 1.0),
  Difficulty('Archmage', 'Rivals plan ahead and punish slips.',
      [2, 2, 3, 3, 4, 4, 4, 4, 5], 1.0),
  Difficulty('Legend', 'Masters with deeper health. No feather.',
      [3, 4, 4, 4, 5, 5, 5, 5, 5], 1.25, 0),
];

/// Permanent rewards for beating a boss.
enum BoonId { vigor, perch, focus, feather, purse }

class Boon {
  final BoonId id;
  final String name;
  final String text;
  const Boon(this.id, this.name, this.text);
}

const vigorHp = 20;
const focusDamage = 3;
const purseGold = 15;

const boons = <BoonId, Boon>{
  BoonId.vigor:
      Boon(BoonId.vigor, 'Vigor', '+$vigorHp maximum health for the run.'),
  BoonId.perch:
      Boon(BoonId.perch, 'Spare Perch', 'Room for one more familiar.'),
  BoonId.focus:
      Boon(BoonId.focus, 'Focus', 'Every strike you land deals +$focusDamage.'),
  BoonId.feather: Boon(BoonId.feather, 'Phoenix Feather',
      'Once, when you lose a duel, fight it again.'),
  BoonId.purse: Boon(BoonId.purse, 'Fat Purse', '+$purseGold gold right now.'),
};

/// Tunable rules, so the simulator can compare variants without code edits.
class Rules {
  final int stonesPerPit;

  /// Mult both wizards gain each time the board is reset.
  final int stormStep;

  /// How hard swept-home stones strike: 1 = full chips, 0 = not at all.
  final double sweepScale;

  /// Whether the rival moves first.
  final bool rivalFirst;

  /// Toss a coin for who moves first (a Quick rival still always does).
  final bool coinFlip;

  /// Stones shuffled between pits on each side whenever the board is set.
  final int scatter;

  /// Special stones (ember, star, gold) scattered on each side at each set.
  final int wild;

  /// Mult a wizard gains while under a third of their health.
  final int lastStand;

  /// Scales every rival's health (for tuning in the simulator).
  final double rivalHp;
  const Rules(
      {this.stonesPerPit = 4,
      this.stormStep = 1,
      this.sweepScale = 1,
      this.rivalFirst = false,
      this.coinFlip = false,
      this.scatter = 0,
      this.wild = 0,
      this.lastStand = 0,
      this.rivalHp = 1});
}

/// The rules the game ships with. Tuned with `tools/sim.dart variants`.
const standardRules = Rules(coinFlip: true, scatter: 10, wild: 2);

const playerMaxHp = 80;

/// Share of your health the opening ward keeps safe in the first round.
const openingFloor = 0.25;

/// Rounds the opening ward lasts. A round is one turn for each wizard.
const wardRounds = 1;
const tonicHp = 5;
const maxFamiliars = 4;
const maxSpells = 3;

Familiar familiarOf(FamiliarId id) => familiars[id]!;
Spell spellOf(SpellId id) => spells[id]!;
Rune runeOf(RuneId id) => runes[id]!;
Boon boonOf(BoonId id) => boons[id]!;
