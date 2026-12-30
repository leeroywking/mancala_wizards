import 'dart:async';
import 'dart:math';

import 'package:flame/components.dart' hide Snapshot;
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../core/ai.dart';
import '../core/board.dart';
import '../core/content.dart';
import '../core/duel.dart';
import '../game/access.dart';
import '../game/run_controller.dart';
import 'art.dart';
import '../game/feel.dart';
import 'fx/deal_fx.dart';
import 'fx/duel_signals.dart';
import 'fx/juice.dart';
import 'fx/spell_fx.dart';
import 'fx/stone_motion.dart';
import 'watercolor.dart';

/// The board's lettering: the handwriting, or the plain face if asked for.
String get fontFamily => access.plainFont ? 'Plain' : 'Hand';

/// How big the numbers beside the pits and stores are drawn, before the
/// player's text size is applied.
const countSize = 17.0;

/// The Flame scene for a duel: the board, stones, floating numbers, spells.
class DuelGame extends FlameGame {
  DuelGame(this.controller);

  final RunController controller;
  late final BoardComponent board;
  Spot? _hand; // where the sowing hand last was
  int _sown = 0; // stones dropped so far in this sow

  @override
  Color backgroundColor() => const Color(0x00000000);

  /// The whole scene runs on the player's chosen speed: stones, spells
  /// and floating numbers alike.
  @override
  void update(double dt) {
    super.update(dt * access.pace);
    // Tell the screen-reader layer once the pits have places, and again
    // whenever the board is resized.
    final size = isLoaded && board.laidOut ? canvasSize.clone() : null;
    if (size != null && size != _placedAt) {
      _placedAt = size;
      // Flame can run an update while the widgets are being laid out, when
      // nothing may be marked for rebuilding; a moment later is soon enough.
      scheduleMicrotask(() => placed.value++);
    }
  }

  Vector2? _placedAt;

  /// Ticks when the pits and stores have (new) places on screen.
  final placed = ValueNotifier<int>(0);

  @override
  Future<void> onLoad() async {
    add(board = BoardComponent(controller));
    controller.onEvent = _onEvent;
    controller.boardReady();
  }

  @override
  void onRemove() {
    if (controller.onEvent == _onEvent) controller.onEvent = null;
    super.onRemove();
  }

  void _onEvent(DuelEvent e) {
    if (!isLoaded) return;
    final centre = Offset(size.x / 2, size.y / 2);
    final fx = board.fx;
    final r = board.pitRadius;
    // Stones take to the air first; the lights follow them.
    final flying = board.animate(e);
    if (controller.speed > 0) _sound(e, flying);
    switch (e.type) {
      case EvType.pickup:
        if (!flying) board.flash(e.spot!);
        fx.pickup(board.centreOf(e.spot!), e.side, r);
        _hand = e.spot;
      case EvType.drop:
        final to = e.spot!;
        if (!flying) board.flash(to);
        fx.sow(board.centreOf(_hand ?? to), board.centreOf(to), e.side, r,
            to.isStore,
            landIn: flying ? board.sowTime : 0.08);
        _hand = to;
      case EvType.capture:
        final store = Spot.store(e.side);
        board.flash(store);
        // The bigger the haul, the more of everything.
        final haul = Haul(e.amount);
        fx.capture(
            board.centreOf(e.spot!),
            board.centreOf(Board.opposite(e.spot!)),
            board.centreOf(store),
            e.side,
            haul,
            r);
        _float(e.text, board.centreOf(e.spot!), Pal.ink, 20 + 9 * haul.heft);
        if (e.side == 0 && haul.tier != HaulTier.plain) {
          board.caption(haul.tier.caption,
              haul.tier == HaulTier.trove ? _captionGold : _captionTeal);
        }
      case EvType.tally:
        if (e.spot != null) {
          _float(e.text, board.centreOf(e.spot!) + const Offset(0, -30),
              e.side == 0 ? Pal.teal : Pal.blood, 18);
        }
      case EvType.score:
        // How hard it lands depends on the damage and on how much of the
        // struck wizard's health bar it takes.
        final foe = 1 - e.side;
        final blow = Blow(e.amount, controller.duel?.maxHp[foe] ?? 0,
            lethal: e.amount > 0 && e.snap.hp[foe] <= 0);
        board.strike(e.text, e.side, amount: e.amount, blow: blow);
        fx.strike(board.centreOf(Spot.store(e.side)), e.side, blow);
        if (e.side == 0 && blow.tier != StrikeTier.plain) {
          // Only the player's own great strikes are cheered.
          board.caption(
              blow.tier.caption,
              switch (blow.tier) {
                StrikeTier.bold => _captionTeal,
                StrikeTier.master => _captionEmber,
                _ => _captionGold,
              },
              delay: 0.4,
              grand: blow.tier != StrikeTier.bold);
          if (blow.lethal) _finale(centre, r);
        }
        if (controller.speed > 0) {
          // For widgets outside the board: portraits, health bars.
          duelStrike.value =
              DuelStrike(e.side, e.amount, SpellFx.strikeLandsIn);
        }
      case EvType.extraTurn:
        // Each turn further into a chain is a little bigger and warmer.
        final chain = max(1, e.snap.chain);
        final c = min(chain, 6) - 1;
        if (e.side == 0 && chain >= 3) {
          // A real chain is announced on paper, where it can be read.
          board.caption('Chain of $chain!', _captionEmber);
        } else {
          _float('Extra turn!', centre + const Offset(0, -34),
              SpellFx.chainColor(chain), 20 + 2.0 * c);
        }
        fx.extraTurn(board.centreOf(Spot.store(e.side)), board.storeRx * 1.25,
            board.storeRy * 1.02,
            chain: chain);
      case EvType.sweep:
        // The snapshot is already swept: send a wisp home from every pit.
        for (var side = 0; side < 2; side++) {
          final home = board.centreOf(Spot.store(side));
          for (var i = 0; i < Board.pitsPerSide; i++) {
            final at = board.centreOf(Spot(side, i));
            final col = SpellFx.sideColor(side);
            fx.bloom(at, lighten(col, 0.2), r, delay: i * 0.05, life: 0.6);
            fx.drift(at, home, lighten(col, 0.35), r * 0.6, delay: i * 0.05);
          }
          fx.bloom(home, Pal.gold, r * 1.3, delay: 0.7);
        }
      case EvType.refill:
        // The storm swells. When the deal is not shown (no time passes),
        // fresh stones simply bloom into every pit.
        for (var side = 0; side < 2 && !flying; side++) {
          for (var i = 0; i < Board.pitsPerSide; i++) {
            final at = board.centreOf(Spot(side, i));
            final col = side == 0 ? i : Board.pitsPerSide - 1 - i;
            fx.bloom(at, Pal.sky, r * 1.1, delay: col * 0.05);
            fx.stars(at, Pal.gold, 1, spread: r * 0.7, delay: col * 0.05);
          }
        }
        fx.stormGrows();
      case EvType.spell:
        final at = e.spot == null ? centre : board.centreOf(e.spot!);
        _float(e.text, at, Pal.teal, 22);
        var col = Pal.sky;
        for (final id in SpellId.values) {
          if (e.text.startsWith(spellOf(id).name)) col = spellColors[id] ?? col;
        }
        // A spell with no pit works on the caster: bloom by their own bar,
        // well clear of the tally.
        fx.spell(
            e.spot == null ? Offset(size.x * 0.27, size.y - 8) : at, col, r);
      case EvType.win:
        fx.win(board.centreOf(Spot.store(e.side)), e.side);
      case EvType.turn:
        _hand = null;
    }
  }

  static final _captionTeal = darken(Pal.teal, 0.4);
  static final _captionEmber = darken(Pal.ember, 0.3);
  static final _captionGold = darken(Pal.gold, 0.45);

  /// The strike that wins the duel: as it lands, a slow wash of gold soaks
  /// across the whole board and a star rises out of every pit in turn.
  void _finale(Offset centre, double r) {
    final fx = board.fx;
    const hit = SpellFx.strikeLandsIn;
    // Pools of pale light spreading out from the winner's store, kept
    // inside the board. Not gold: gold is lost on the honey-coloured wood.
    for (var i = 0; i < 5; i++) {
      fx.bloom(
          Offset(size.x * (0.84 - 0.17 * i), centre.dy), Pal.glow, size.y * 0.5,
          delay: hit + i * 0.07, life: 1.3, gain: 1.1);
    }
    for (var side = 0; side < 2; side++) {
      for (var i = 0; i < Board.pitsPerSide; i++) {
        final col = side == 0 ? i : Board.pitsPerSide - 1 - i;
        fx.stars(board.centreOf(Spot(side, i)), Pal.gold, 1,
            spread: r * 0.5,
            lift: r * 0.9,
            delay: hit + 0.1 + (5 - col) * 0.05 + side * 0.03,
            size: 8);
      }
    }
  }

  /// What a moment in the duel sounds and feels like.
  void _sound(DuelEvent e, bool flying) {
    switch (e.type) {
      case EvType.pickup:
        _sown = 0;
        feel.play('pickup');
      case EvType.drop:
        // Each stone of a sow lands one step higher up the scale.
        final land = flying ? board.sowTime : 0.0;
        if (e.spot!.isStore) {
          feel.play('store', after: land);
          feel.buzz(0, after: land);
        } else {
          feel.play('note${min(_sown, noteCount - 1)}',
              volume: 0.8, after: land);
        }
        _sown++;
      case EvType.capture:
        feel.play('capture');
        feel.buzz(1);
      case EvType.tally:
        feel.play('tally');
      case EvType.score:
        feel.play('cast');
        feel.play('hit', after: SpellFx.strikeLandsIn);
        feel.buzz(e.amount >= 10 ? 2 : 1, after: SpellFx.strikeLandsIn);
      case EvType.extraTurn:
        feel.play('extra');
      case EvType.sweep:
        feel.play('sweep');
      case EvType.refill:
        feel.play('refill');
        feel.play('thunder', volume: 0.7, after: 0.35);
      case EvType.spell:
        feel.play('spell');
        feel.buzz(1);
      case EvType.win:
        feel.play(e.side == 0 ? 'win' : 'lose', after: 0.3);
      case EvType.turn:
        break;
    }
  }

  void _float(String text, Offset at, Color color, double fontSize) {
    final x = at.dx.clamp(90.0, max(90.0, size.x - 90)).toDouble();
    final y = at.dy.clamp(30.0, max(30.0, size.y - 20)).toDouble();
    add(TextComponent(
      text: text,
      anchor: Anchor.center,
      position: Vector2(x, y),
      priority: 10,
      textRenderer: TextPaint(
        style: TextStyle(
          fontFamily: fontFamily,
          fontSize: fontSize,
          height: 1.05,
          color: darken(color, 0.25),
          shadows: const [
            Shadow(color: Pal.paper, blurRadius: 6),
            Shadow(color: Pal.paper, blurRadius: 3),
          ],
        ),
      ),
    )
      ..scale = Vector2.all(0.6)
      ..add(ScaleEffect.to(Vector2.all(1),
          EffectController(duration: 0.18, curve: Curves.easeOutBack)))
      ..add(MoveByEffect(Vector2(0, -26),
          EffectController(duration: 1.3, curve: Curves.easeOut)))
      ..add(RemoveEffect(delay: 1.3)));
  }
}

class BoardComponent extends PositionComponent with TapCallbacks {
  BoardComponent(this.c);

  final RunController c;
  double _time = 0;
  Spot? _flash;
  double _flashT = 0;

  /// Spell effects, painted in with the board so they sit under the numbers.
  final fx = SpellFx();

  /// Stones in the air. The snapshot stays the truth: a flying stone is only
  /// hidden at its destination until it lands.
  final motion = StoneMotion();
  Snapshot? _synced; // the snapshot the flying stones belong to

  double get _pace => c.speed.clamp(0.5, 8.0).toDouble();
  double get _stoneR => _pitR * 0.2;

  /// How long a sown stone is in the air.
  double get sowTime => 0.3 / _pace;

  /// Where stone [k] of [n] rests at [s].
  Offset slotOf(Spot s, int k, int n) {
    if (s.isStore) {
      final shown = min(n, 40);
      final o = stoneSlot(max(0, k - (n - shown)), shown);
      return centreOf(s) + Offset(o.dx * storeRx * 1.15, o.dy * storeRy * 1.3);
    }
    return centreOf(s) +
        stoneSlot(k, n) * (_pitR * 0.8) +
        Offset(0, -_pitR * 0.06);
  }

  int _seedOf(Spot s, int k, int n) =>
      s.isStore ? max(0, k - (n - min(n, 40))) : k + s.pit * 7;

  void _fly(Stone stone, Offset from, Spot to, int k, int n,
      {double delay = 0,
      double life = 0.45,
      double? lift,
      double startScale = 1,
      bool ghost = false}) {
    motion.launch(stone, from, slotOf(to, k, n), to, _seedOf(to, k, n), _stoneR,
        delay: delay / _pace,
        life: life / _pace,
        lift: lift,
        startScale: startScale,
        ghost: ghost);
  }

  static bool _same(List<Stone> a, List<Stone> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  /// Send the stones this event moved through the air. Returns false when
  /// nothing can be animated (no time passes, or there is no earlier
  /// position to fly from) and the board should simply show the snapshot.
  bool animate(DuelEvent e) {
    final prev = _synced;
    _synced = e.snap;
    // Play has moved on: whatever was still being dealt is where it belongs.
    if (e.type != EvType.turn && e.type != EvType.refill) deal.stop();
    if (c.speed <= 0 || prev == null) {
      motion.clear();
      return false;
    }
    final was = prev.board, now = e.snap.board;
    switch (e.type) {
      case EvType.pickup:
        final s = e.spot!;
        motion.cancelTo(s);
        if (!s.isStore) {
          motion.liftHand(was.at(s), centreOf(s), _pitR, _stoneR, s.pit * 7);
        }
      case EvType.drop:
        final s = e.spot!;
        final n = now.at(s).length;
        if (n == 0) break;
        final held = motion.hasHand;
        _fly(
            now.at(s).last,
            held ? motion.handHover : centreOf(s) + Offset(0, -_pitR),
            s,
            n - 1,
            n,
            life: 0.3,
            lift: _pitR * 0.35,
            startScale: held ? StoneMotion.handScale : 1);
        motion.releaseFromHand(centreOf(s));
      case EvType.capture:
        // Loot is the facing pit's stones, then the stone that landed.
        final s = e.spot!, opp = Board.opposite(s), home = Spot.store(e.side);
        final all = now.at(home);
        final m = min(all.length - was.at(home).length, 30);
        final fromOpp = min(was.at(opp).length, m);
        // Stones still on their way to either pit finish landing first.
        final wait = motion.remainingTo(s) * _pace;
        final oppWait = motion.remainingTo(opp) * _pace;
        final oppAir = min(motion.hiddenAt(opp), fromOpp);
        for (var j = 0; j < m; j++) {
          final k = all.length - m + j;
          final mine = j >= fromOpp;
          final late = mine ? wait : (j >= fromOpp - oppAir ? oppWait : 0.0);
          _fly(all[k], mine ? slotOf(s, 0, 1) : slotOf(opp, j, fromOpp), home,
              k, k + 1,
              delay: max(0.12 + j * 0.045, late), life: 0.5, ghost: late > 0);
        }
      case EvType.sweep:
        for (var side = 0; side < 2; side++) {
          final home = Spot.store(side);
          final all = now.at(home);
          var total = 0;
          for (final p in was.pits[side]) {
            total += p.length;
          }
          total = min(total, all.length);
          var j = 0;
          for (var i = 0; i < Board.pitsPerSide; i++) {
            final pit = Spot(side, i);
            motion.cancelTo(pit);
            final n = was.at(pit).length;
            for (var q = 0; q < n && j < total; q++, j++) {
              final k = all.length - total + j;
              _fly(all[k], slotOf(pit, q, n), home, k, k + 1,
                  delay: i * 0.07 + q * 0.025, life: 0.55);
            }
          }
        }
      case EvType.refill:
        // The stores pour everything back out to be shuffled and dealt
        // afresh, inside the time the event is shown for.
        motion.clear();
        _startDeal(e.snap, 0.86);
      case EvType.spell:
        final s = e.spot;
        if (s == null) break;
        final list = now.at(s);
        final gained = list.length - was.at(s).length;
        if (!s.isStore) {
          // Two facing pits traded places.
          final o = Board.opposite(s);
          if (!_same(list, was.at(s)) &&
              _same(list, was.at(o)) &&
              _same(now.at(o), was.at(s))) {
            for (final pair in [(s, o), (o, s)]) {
              final to = now.at(pair.$1);
              motion.cancelTo(pair.$1);
              for (var q = 0; q < to.length; q++) {
                _fly(
                    to[q], slotOf(pair.$2, q, to.length), pair.$1, q, to.length,
                    delay: q * 0.03, life: 0.5, lift: _pitR * 1.2);
              }
            }
            break;
          }
        }
        if (gained <= 0) break;
        // Blown along from the pit before, or conjured from thin air.
        final src = s.isStore
            ? Spot(s.side, Board.pitsPerSide - 1)
            : s.pit > 0
                ? Spot(s.side, s.pit - 1)
                : null;
        final blown =
            src != null && now.at(src).isEmpty && was.at(src).length == gained;
        for (var j = 0; j < gained; j++) {
          final k = list.length - gained + j;
          final to = slotOf(s, k, k + 1);
          _fly(
              list[k],
              blown ? slotOf(src, j, gained) : to + Offset(0, -_pitR * 2.4),
              s,
              k,
              k + 1,
              delay: j * (blown ? 0.04 : 0.1),
              life: 0.42,
              lift: blown ? null : 0,
              startScale: blown ? 1 : 1.5,
              ghost: !blown);
        }
        if (blown) motion.cancelTo(src);
      case EvType.turn || EvType.win:
        motion.dropHand();
      case EvType.tally || EvType.score || EvType.extraTurn:
        break;
    }
    return true;
  }

  double get pitRadius => _pitR;

  /// Whether the board has been given a size yet.
  bool get laidOut => _body != Rect.zero;

  /// The ring drawn on [side]'s pit [i] right now: 0 none, 1 extra turn,
  /// 2 capture. The same rule the painting uses.
  int ringOn(int side, int i) {
    final v = c.view;
    if (v == null || !c.playerCanAct || c.targeting != null) return 0;
    if (side == 0) return c.canTap(i) ? _hints(v)[i] : 0;
    return c.showsRivalRings ? _marks(v)[i] : 0;
  }

  double get storeRx => _storeW * 0.36;
  double get storeRy => _body.height * 0.36;

  Rect _body = Rect.zero;
  Path _bodyPath = Path();
  double _pitR = 10, _colW = 10, _storeW = 10;
  final _labels = <String, TextPainter>{};

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    this.size = size;
    if (size.x != _sizedW || size.y != _sizedH) {
      // Anything mid-deal was aimed at the old layout: let the board show
      // it. (This is also called when nothing has changed.)
      _sizedW = size.x;
      _sizedH = size.y;
      deal.stop();
      toss.stop();
    }
    _body = Rect.fromLTWH(6, 4, size.x - 12, size.y - 8);
    _storeW = _body.width * 0.125;
    _colW = (_body.width - 2 * _storeW) / Board.pitsPerSide;
    _pitR = min(_colW * 0.44, _body.height * 0.2);
    _bodyPath = Path()
      ..addRRect(RRect.fromRectAndRadius(
          _body.deflate(2), Radius.circular(_body.height * 0.22)));
    fx.resize(size.x, size.y, _body);
  }

  String? _strike;
  double _strikeT = 0;

  /// Show a strike ("7 x 3 = 21") in place of the running tally for a beat.
  /// With [amount], the total counts up instead of just appearing.
  void strike(String text, int side, {int amount = 0, Blow? blow}) {
    _strikeSwell = 1 + 0.3 * min(1.0, blow?.show ?? 0);
    _strikeColor = _tallyColors[side]
        [side != 0 || blow == null || blow.tier == StrikeTier.plain
            ? 0
            : blow.tier == StrikeTier.bold
                ? heatSteps ~/ 2
                : heatSteps];
    _strike = text;
    _strikeT = 1.1;
    final cut = text.lastIndexOf('=');
    final rolls =
        amount > 1 && cut >= 0 && text.substring(cut + 1).trim() == '$amount';
    _strikeHead = rolls ? text.substring(0, cut + 1) : null;
    _strikeAmount = amount;
  }

  double _strikeSwell = 1; // a heavier strike is written larger
  Color _strikeColor = Pal.ink;

  /// The tally's colours, cool to warm, for each side: it warms as the
  /// mult climbs. A few fixed steps, so each is laid out only once.
  static final _tallyColors = [
    for (final base in [Pal.teal, Pal.blood])
      [
        darken(base, 0.35),
        // Straight to a warm brown, then on to ember: blending from teal
        // would pass through grey.
        for (var i = 1; i <= heatSteps; i++)
          Color.lerp(
              base == Pal.teal ? darken(Pal.gold, 0.48) : darken(base, 0.3),
              darken(Pal.ember, 0.2),
              (i - 1) / (heatSteps - 1))!
      ]
  ];

  // A short cheer painted over the middle of the board for a named moment.
  String? _caption;
  Color _captionColor = Pal.ink;
  double _captionAge = 0, _captionSize = 26;
  double _captionLife = 1.05;
  bool _captionLow = false;
  final _swash = blob(Offset.zero, 1, 1, 77, wobble: 0.07, points: 14);

  /// The caption on the board right now, if any.
  String? get captionText => _caption;

  /// Paint [text] over the middle of the board for a moment, [delay]
  /// seconds from now: above the tally, or below it when [low].
  void caption(String text, Color color,
      {double delay = 0,
      bool grand = false,
      bool low = false,
      double life = 1.05}) {
    _caption = text;
    _captionColor = color;
    _captionAge = -delay;
    _captionSize = grand ? 30 : 25;
    _captionLow = low;
    _captionLife = life;
  }

  double _captionY(double size, bool low) =>
      _body.center.dy + (low ? 1 : -1) * (30 + size * 0.8);

  // ------------------------------------------------------------ the opening

  /// The shuffle and deal of a fresh board, and the coin for first move.
  final deal = DealFx();
  final toss = CoinToss();
  double _sizedW = 0, _sizedH = 0;
  DuelState? _openDuel;
  Opening? _openStep;
  int _dealPits = 0, _dealCols = 0, _dealChimes = 0;

  static final _mine = darken(Pal.teal, 0.4);
  static final _theirs = darken(Pal.blood, 0.3);

  /// Draw every stone of [snap] out of the stores, stir them over the
  /// middle and deal them to their pits, in [seconds] at playback pace.
  void _startDeal(Snapshot snap, double seconds) {
    final life = seconds / _pace;
    final rx = _body.width * 0.17, ry = _body.height * 0.2;
    deal.start(life, _body.center, rx, ry, _stoneR);
    _dealPits = _dealCols = _dealChimes = 0;
    for (var side = 0; side < 2; side++) {
      final home = centreOf(Spot.store(side));
      for (var i = 0; i < Board.pitsPerSide; i++) {
        final pit = Spot(side, i);
        final list = snap.board.at(pit);
        final n = list.length;
        for (var q = 0; q < n; q++) {
          deal.add(
              list[q],
              pit,
              _seedOf(pit, q, n),
              home + Offset(0, (q - n / 2) * _stoneR * 1.5),
              slotOf(pit, q, n),
              side == 0 ? i : Board.pitsPerSide - 1 - i,
              Board.pitsPerSide);
        }
      }
    }
    fx.stir(_body.center, rx, ry, life * 0.8);
  }

  void _dealLanded(Offset at, Spot spot, Stone stone) {
    final pit = centreOf(spot);
    if (stone.kind != StoneKind.plain) {
      // A special stone gets its own sparkle, so it is noticed.
      final col = switch (stone.kind) {
        StoneKind.ember => Pal.ember,
        StoneKind.star => Pal.sky,
        _ => Pal.gold,
      };
      fx.ripple(pit, col, _pitR * 1.3, life: 0.7);
      fx.stars(at, lighten(col, 0.2), 3, spread: _pitR * 0.7, size: 6.5);
      if (c.speed > 0 && _dealChimes++ < 4) feel.play('store', volume: 0.7);
      return;
    }
    final bit = 1 << StoneMotion.indexOf(spot);
    if (_dealPits & bit == 0) {
      _dealPits |= bit;
      fx.bloom(pit, Pal.sky, _pitR * 1.1, life: 0.5);
    }
    // One rising note for each column the wave reaches.
    final col = spot.side == 0 ? spot.pit : Board.pitsPerSide - 1 - spot.pit;
    if (_dealCols & (1 << col) == 0) {
      _dealCols |= 1 << col;
      if (c.speed > 0) feel.play('note$col', volume: 0.55);
    }
  }

  /// Start whichever part of the opening the controller has reached.
  void _syncOpening() {
    final d = c.duel, step = c.opening;
    if (identical(d, _openDuel) && step == _openStep) return;
    if (!identical(d, _openDuel)) {
      deal.stop();
      toss.stop();
    }
    _openDuel = d;
    _openStep = step;
    final v = c.view;
    if (d == null || v == null || step == null || c.speed <= 0) return;
    if (step == Opening.deal) {
      motion.clear();
      _startDeal(v, 1.15);
      feel.play('refill', volume: 0.8);
      return;
    }
    final name = c.rival.name;
    if (c.rivalAlwaysFirst) {
      // No coin for a rival who is always first: they are simply announced.
      caption('$name is quick: first move!', _theirs, life: 0.95 / _pace);
      fx.stars(Offset(_body.center.dx, _captionY(25, false)), Pal.gold, 6,
          spread: _pitR * 2.2, size: 7);
      feel.play('extra', volume: 0.7);
      return;
    }
    final mine = d.current == 0;
    final text = mine ? 'You move first!' : '$name moves first!';
    final color = mine ? _mine : _theirs;
    final life = 1.45 / _pace;
    final r = _pitR * 0.42;
    // The coin comes down just left of where the words will be.
    final half = _painter(text, 25, true, color).width / 2 + 20;
    final to = Offset(_body.center.dx - half - r - 10, _captionY(25, mine));
    toss.start(life, _body.center, to, r);
    caption(text, color,
        // Gone by the time the first move may be made.
        delay: life * CoinToss.airTime,
        low: mine,
        life: 0.85 / _pace);
    feel.play('note7', volume: 0.6);
  }

  void _coinLanded(Offset at) {
    final mine = c.duel?.current == 0;
    fx.ripple(at, mine ? Pal.teal : Pal.blood, _pitR * 1.1, life: 0.7);
    fx.stars(at, Pal.gold, 5, spread: _pitR * 0.9, size: 6.5);
    if (c.speed > 0) feel.play('coin');
  }

  Canvas? _twinkleOn;
  void _twinkle(double x, double y, double r, double a) =>
      fx.star(_twinkleOn!, x, y, r, Pal.gold, a, turn: _time * 2);

  String? _strikeHead; // "7 × 3 =" while the total counts up
  int _strikeAmount = 0;
  TextPainter? _rollTp;
  String? _rollText;

  // Little pops when a number changes.
  final _counts = List<int>.filled(14, -1);
  final _pops = List<double>.filled(14, 0);
  int _bankSeen = 0, _multSeen = 0;
  double _tallyT = 0;
  static const _popTime = 0.26;

  void flash(Spot s) {
    _flash = s;
    _flashT = 0.22;
  }

  @override
  void update(double dt) {
    _time += dt;
    fx.update(dt);
    // A snapshot that did not come through an event (a new duel, a lesson
    // reset) has nothing in the air.
    if (!identical(c.view, _synced)) {
      motion.clear();
      _synced = c.view;
    }
    _syncOpening();
    deal.update(dt, _dealLanded);
    toss.update(dt, _coinLanded);
    motion.update(dt, _pace, flash);
    for (var i = 0; i < 14; i++) {
      if (_pops[i] > 0) _pops[i] = max(0, _pops[i] - dt);
    }
    if (_tallyT > 0) _tallyT = max(0, _tallyT - dt);
    if (_flashT > 0) _flashT = max(0, _flashT - dt);
    if (_strikeT > 0) _strikeT = max(0, _strikeT - dt);
    if (_caption != null) {
      _captionAge += dt;
      if (_captionAge >= _captionLife) _caption = null;
    }
  }

  /// Screen position of a pit or store. The rival's row runs right to left.
  Offset centreOf(Spot s) {
    if (s.isStore) {
      final x = s.side == 0
          ? _body.right - _storeW * 0.56
          : _body.left + _storeW * 0.56;
      return Offset(x, _body.center.dy);
    }
    final col = s.side == 0 ? s.pit : Board.pitsPerSide - 1 - s.pit;
    final x = _body.left + _storeW + _colW * (col + 0.5);
    final y = _body.top + _body.height * (s.side == 0 ? 0.71 : 0.29);
    return Offset(x, y);
  }

  @override
  void onTapUp(TapUpEvent event) {
    final p = event.localPosition.toOffset();
    for (var i = 0; i < Board.pitsPerSide; i++) {
      if ((centreOf(Spot(0, i)) - p).distance < _pitR * 1.15) {
        c.tapPit(0, i);
        return;
      }
    }
  }

  Snapshot? _hintView;
  List<int> _hintList = const [0, 0, 0, 0, 0, 0];

  /// For each of the player's pits: 1 if sowing it earns an extra turn,
  /// 2 if it captures, else 0. Worked out once per position.
  List<int> _hints(Snapshot v) {
    if (identical(v, _hintView)) return _hintList;
    _hintView = v;
    final d = c.duel!;
    return _hintList = [
      for (var i = 0; i < Board.pitsPerSide; i++)
        if (d.current != 0 || d.board.count(0, i) == 0)
          0
        else
          () {
            final ev = d.copy().play(i);
            if (ev.any((e) => e.type == EvType.capture)) return 2;
            if (ev.any((e) => e.type == EvType.extraTurn)) return 1;
            return 0;
          }()
    ];
  }

  Snapshot? _markView;
  List<int> _markList = const [0, 0, 0, 0, 0, 0];

  /// What each of the rival's pits is set up to do, once per position.
  List<int> _marks(Snapshot v) {
    if (identical(v, _markView)) return _markList;
    _markView = v;
    return _markList = rivalMarks(c.duel!);
  }

  bool _canTarget(int pit) {
    final t = c.targeting;
    final d = c.duel;
    if (t == null || d == null) return false;
    final id = c.run.spellBook[t];
    return spellOf(id).needsPit && d.canCast(id, pit);
  }

  @override
  void render(Canvas canvas) {
    final v = c.view;
    if (v == null) return;
    final b = v.board;

    // A heavy strike makes the whole board settle for a moment. Only the
    // picture moves: taps still land where the pits really are.
    final shake = fx.shake;
    canvas.save();
    canvas.translate(shake.dx, shake.dy);

    final body = _bodyPath;
    final wood = Art.of('wood');
    if (wood != null) {
      canvas.save();
      canvas.clipPath(body);
      Art.cover(canvas, wood, _body);
      canvas.restore();
      canvas.drawPath(
          body,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = darken(Pal.wood, 0.35).withValues(alpha: 0.55));
    } else {
      wash(canvas, body, Pal.wood, alpha: 0.78, edge: 3);
    }
    inkLine(canvas, body, width: 1.4, alpha: 0.55);
    fx.paintStorm(canvas, v.storm, body);
    final pitArt = Art.of('pit');
    final storeArt = Art.of('store');

    final pulse = 0.5 + 0.5 * sin(_time * 3.2);
    // Wood first: stores, pits and the enchantment on the pits you may play.
    final srx = storeRx, sry = storeRy;
    for (var side = 0; side < 2; side++) {
      final sc = centreOf(Spot.store(side));
      if (storeArt != null) {
        Art.contain(canvas, storeArt,
            Rect.fromCenter(center: sc, width: srx * 2.5, height: sry * 2.35),
            turn: side == 1 ? pi : 0);
      } else {
        final sp = blob(sc, srx, sry, 40 + side, wobble: 0.04, points: 12);
        wash(canvas, sp, Pal.pit, alpha: 0.6, edge: 2.2);
      }
      for (var i = 0; i < Board.pitsPerSide; i++) {
        final pc = centreOf(Spot(side, i));
        if (pitArt != null) {
          Art.contain(canvas, pitArt,
              Rect.fromCircle(center: pc, radius: _pitR * 1.16));
        } else {
          final pp = blob(pc, _pitR, _pitR * 0.96, side * 10 + i, wobble: 0.05);
          wash(canvas, pp, Pal.pit, alpha: 0.62, edge: 2.2);
        }
        if (side == 0 && c.playerCanAct) {
          final targeting = c.targeting != null;
          final on = targeting ? _canTarget(i) : c.canTap(i);
          if (on) _enchant(canvas, pc, i, targeting ? -1 : _hints(v)[i], pulse);
        }
        if (side == 0 && c.chosenPit == i) _chosen(canvas, pc, i);
        // The rival's plan, in the same rings: what they are set up for.
        if (side == 1 &&
            c.playerCanAct &&
            c.showsRivalRings &&
            c.targeting == null) {
          final mark = _marks(v)[i];
          if (mark > 0) _enchant(canvas, pc, i + 6, mark, pulse);
        }
      }
    }

    // Pigment soaking into the wood, then the stones, then light in the air.
    fx.paintUnder(canvas);
    for (var side = 0; side < 2; side++) {
      _stones(canvas, Spot.store(side), b.stores[side]);
      for (var i = 0; i < Board.pitsPerSide; i++) {
        // While a board is being dealt, the deal draws the pits' stones.
        if (!deal.active) _stones(canvas, Spot(side, i), b.pits[side][i]);
      }
    }
    fx.paintMotes(canvas);
    fx.paintOver(canvas);
    motion.paint(canvas);
    if (deal.active) {
      _twinkleOn = canvas;
      deal.paint(canvas, _time, _twinkle);
    }

    // Numbers and runes go on last so no spell can hide them.
    for (var side = 0; side < 2; side++) {
      final sc = centreOf(Spot.store(side));
      // Past the end of the store, clear of the rings on the nearest pit.
      final lc = Offset(
          sc.dx,
          (sc.dy + (side == 0 ? 1 : -1) * (sry + 10))
              .clamp(_body.top + 17, _body.bottom - 17));
      wash(canvas, blob(lc, 13, 12, 90 + side), Pal.paper, alpha: 0.92);
      _label(canvas, '${b.stores[side].length}', lc, countSize,
          bold: true, scale: _pop(Spot.store(side), b.stores[side].length));
      for (var i = 0; i < Board.pitsPerSide; i++) {
        final pc = centreOf(Spot(side, i));
        // Clear of the rings, which reach 10 past the rim.
        final ly = side == 0 ? pc.dy + _pitR + 12 : pc.dy - _pitR - 12;
        // During a deal the count is of the stones that have arrived.
        final count =
            deal.active ? deal.landedAt(Spot(side, i)) : b.pits[side][i].length;
        _label(canvas, '$count', Offset(pc.dx, ly), countSize,
            scale: _pop(Spot(side, i), count));
        final rune = side == 0 ? c.duel?.runes[i] : null;
        if (rune != null) {
          final rc = pc + Offset(_pitR * 0.8, _pitR * 0.75);
          // The carving breathes.
          final breath = 0.5 + 0.5 * sin(_time * 1.7 + i * 1.3);
          fx.glow(canvas, rc, 17 + 3 * breath,
              lighten(runeColors[rune] ?? Pal.gold, 0.3), 0.6 + 0.9 * breath);
          final runeArt = Art.of('rune_${rune.name}');
          if (runeArt != null) {
            Art.contain(
                canvas, runeArt, Rect.fromCircle(center: rc, radius: 13));
          } else {
            wash(canvas, blob(rc, 9, 9, i + 80), runeColors[rune]!,
                alpha: 0.95);
            _label(canvas, runeOf(rune).name.split(' ').last[0], rc, 13,
                bold: true, color: Pal.paper);
          }
        }
      }
    }

    // The running tally for the turn in progress (chips x mult), or the
    // strike that just landed.
    if (v.bank > _bankSeen || v.mult > _multSeen) _tallyT = _popTime;
    _bankSeen = v.bank;
    _multSeen = v.mult;
    if (_strikeT > 0) {
      final pop = (1 + 0.25 * max(0, _strikeT - 0.9) / 0.2) * _strikeSwell;
      final color = _strikeColor;
      canvas.save();
      canvas.translate(_body.center.dx, _body.center.dy);
      final head = _strikeHead;
      final rolled = min(1.0, (1.1 - _strikeT) / 0.5);
      if (head == null || rolled >= 1) {
        canvas.scale(pop * (1 + 0.12 * _bump(1.1 - _strikeT - 0.5, 0.2)));
        _label(canvas, _strike!, Offset.zero, 34, bold: true, color: color);
      } else {
        // The total counts up; one painter, re-laid only when it changes.
        final shown =
            (_strikeAmount * (1 - (1 - rolled) * (1 - rolled))).round();
        final text = '$head $shown';
        if (text != _rollText) {
          _rollText = text;
          (_rollTp ??= TextPainter(textDirection: TextDirection.ltr))
            ..text = TextSpan(text: text, style: _style(34, true, color))
            ..layout();
        }
        canvas.scale(pop);
        // Anchored where the finished line will sit, so it does not slide.
        final w = _painter(_strike!, 34, true, color).width;
        _rollTp!.paint(canvas, Offset(-w / 2, -_rollTp!.height / 2));
      }
      canvas.restore();
    } else if (c.opening == null) {
      // (Not during the opening: its colour would give the toss away.)
      // The tally swells and warms as the mult climbs.
      // Warmth is for mult earned this turn, not what the side starts with.
      final d = c.duel;
      final earned =
          d == null ? 0 : max(0, v.mult - d.baseMult[v.current] - v.storm);
      final heat = multHeat(earned);
      if (heat > 0) {
        fx.glow(canvas, _body.center, 26 + 22 * heat, Pal.gold, 1.6 * heat);
      }
      _label(canvas, '${v.bank} × ${v.mult}', _body.center, 28,
          bold: true,
          color: _tallyColors[v.current == 0 ? 0 : 1][multHeatStep(earned)],
          scale: (1 + 0.3 * heat) *
              (1 + (0.2 + 0.15 * heat) * _bump(_popTime - _tallyT, _popTime)));
    }
    _paintCaption(canvas);
    toss.paint(canvas);
    canvas.restore();
  }

  final _swashPaint = Paint();

  void _paintCaption(Canvas canvas) {
    final text = _caption;
    final t = _captionAge;
    if (text == null || t < 0) return;
    // Pops in, sits, then is whisked away: scale only, nothing fades.
    final left = _captionLife - t;
    final k = left < 0.14
        ? left / 0.14
        : t < 0.22
            ? Curves.easeOutBack.transform(t / 0.22)
            : 1.0;
    if (k <= 0.02) return;
    final tp = _painter(text, _captionSize, true, _captionColor);
    final w = tp.width / 2 + 20, h = tp.height / 2 + 2;
    canvas.save();
    canvas.translate(_body.center.dx, _captionY(_captionSize, _captionLow));
    canvas.rotate(-0.035);
    canvas.scale(k);
    // A torn scrap of paper: a tinted edge, then the paper itself.
    canvas.save();
    canvas.scale(w + 4, h + 3.5);
    canvas.drawPath(
        _swash, _swashPaint..color = _captionColor.withValues(alpha: 0.45));
    canvas.restore();
    canvas.save();
    canvas.scale(w, h);
    canvas.drawPath(_swash, _swashPaint..color = Pal.paper);
    canvas.restore();
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    final tw = 0.7 + 0.3 * sin(_time * 7);
    fx.star(canvas, -w + 6, 0, 5.5, Pal.gold, tw, turn: _time);
    fx.star(canvas, w - 6, 0, 5.5, Pal.gold, tw, turn: -_time);
    canvas.restore();
  }

  final _ring = Paint()..style = PaintingStyle.stroke;

  /// The glow on a pit you may play. The board is honey-coloured, so every
  /// ring sits on a dark underlay and none of them is gold. [hint] 0: a thin
  /// pale ring. 1: earns an extra turn, a violet double ring with stars
  /// circling. 2: captures, a red ring. -1: a spell target, teal.
  /// The pit tapped once and waiting for its second tap: a broken ink
  /// line, told from the rings by its dashes, not by a colour.
  void _chosen(Canvas canvas, Offset pc, int i) {
    final path = blob(pc, _pitR + 7, _pitR + 6, i + 80, wobble: 0.03);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4
      ..color = Pal.ink.withValues(alpha: 0.95);
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 17) {
        canvas.drawPath(m.extractPath(d, d + 10), line);
      }
    }
  }

  void _enchant(Canvas canvas, Offset pc, int i, int hint, double pulse) {
    final col = hint < 0
        ? Pal.teal
        : hint == 2
            ? Pal.blood
            : hint == 1
                ? Pal.arcane
                : Pal.glow;
    final strong = hint > 0;
    final inner = blob(pc, _pitR + 3, _pitR + 2, i + 60, wobble: 0.04);
    // A dark edge so the ring reads on any wood grain, then the colour.
    canvas.drawPath(
        inner,
        _ring
          ..strokeWidth = strong ? 9 : 5.5
          ..color = Pal.ink.withValues(alpha: strong ? 0.3 : 0.22));
    canvas.drawPath(
        inner,
        _ring
          ..strokeWidth = strong ? 5.5 : 2.6
          ..color = col.withValues(alpha: (strong ? 0.8 : 0.7) + 0.2 * pulse));
    if (hint == 1) {
      final outer = blob(pc, _pitR + 10, _pitR + 9, i + 61, wobble: 0.04);
      canvas.drawPath(
          outer,
          _ring
            ..strokeWidth = 5
            ..color = Pal.ink.withValues(alpha: 0.2));
      canvas.drawPath(
          outer,
          _ring
            ..strokeWidth = 2.6
            ..color = Pal.glow.withValues(alpha: 0.65 + 0.35 * pulse));
    }
    // Little lights circling the rim: stars for an extra turn, motes else.
    final n = strong ? 3 : 2;
    final rr = _pitR + (hint == 1 ? 10 : 3);
    for (var k = 0; k < n; k++) {
      final a = _time * (strong ? 0.9 : 0.6) + i * 1.7 + k * 2 * pi / n;
      final tw = 0.6 + 0.4 * sin(_time * 2.3 + k * 2.1 + i);
      fx.star(canvas, pc.dx + cos(a) * rr, pc.dy + sin(a) * rr * 0.97,
          hint == 1 ? 5.5 : 3.6, hint == 1 ? Pal.glow : col, tw,
          turn: a);
    }
  }

  /// 0 → 1 → 0 over [span] seconds, starting at [t] = 0.
  double _bump(double t, double span) =>
      t <= 0 || t >= span ? 0 : sin(pi * t / span);

  /// The scale for a count label: a small pop when its number changes.
  double _pop(Spot s, int count) {
    final i = StoneMotion.indexOf(s);
    if (_counts[i] != count) {
      if (_counts[i] >= 0) _pops[i] = _popTime;
      _counts[i] = count;
    }
    return 1 + 0.4 * _bump(_popTime - _pops[i], _popTime);
  }

  /// The stones resting at [spot]: all but those still in the air, nudged
  /// apart for a moment when a new one lands among them.
  void _stones(Canvas canvas, Spot spot, List<Stone> list) {
    final int n = max(0, list.length - motion.hiddenAt(spot));
    if (n == 0) return;
    final centre = centreOf(spot);
    final settle = motion.jostleAt(spot);
    final push = settle > 0 ? 1 + 0.09 * sin(pi * settle) : 1.0;
    final int first = spot.isStore ? max(0, n - 40) : 0;
    for (var k = first; k < n; k++) {
      var at = slotOf(spot, k, n);
      final newest = k == n - 1;
      if (push != 1 && !newest) at = centre + (at - centre) * push;
      _stone(canvas, at, list[k], _seedOf(spot, k, n), spot, newest);
    }
  }

  void _stone(
      Canvas canvas, Offset at, Stone s, int seed, Spot spot, bool newest) {
    var r = _pitR * 0.2;
    if (newest && _flashT > 0 && _flash == spot) r *= 1 + _flashT * 3;
    paintStone(canvas, at, r, s, seed);
  }

  TextStyle _style(double size, bool bold, Color? color) => TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        color: color ?? Pal.ink.withValues(alpha: bold ? 0.95 : 0.75),
        shadows: !bold
            ? null
            : const [
                Shadow(color: Pal.paper, blurRadius: 5),
                Shadow(color: Pal.paper, blurRadius: 2),
              ],
      );

  TextPainter _painter(String text, double size, bool bold, Color? color) =>
      _labels.putIfAbsent(
          '$text/$size/$color/$fontFamily',
          () => TextPainter(
                text: TextSpan(text: text, style: _style(size, bold, color)),
                textDirection: TextDirection.ltr,
              )..layout());

  void _label(Canvas canvas, String text, Offset centre, double size,
      {bool bold = false, Color? color, double scale = 1}) {
    final tp = _painter(text, size * access.textFactor, bold, color);
    if (scale == 1) {
      tp.paint(canvas, centre - Offset(tp.width / 2, tp.height / 2));
      return;
    }
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.scale(scale);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }
}
