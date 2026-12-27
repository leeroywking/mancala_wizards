import 'dart:math';

import 'package:flame/components.dart' hide Snapshot;
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

import '../core/board.dart';
import '../core/content.dart';
import '../core/duel.dart';
import '../game/run_controller.dart';
import 'art.dart';
import 'fx/spell_fx.dart';
import 'watercolor.dart';

const fontFamily = 'Hand';

/// The Flame scene for a duel: the board, stones, floating numbers, spells.
class DuelGame extends FlameGame {
  DuelGame(this.controller);

  final RunController controller;
  late final BoardComponent board;
  Spot? _hand; // where the sowing hand last was

  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  Future<void> onLoad() async {
    add(board = BoardComponent(controller));
    controller.onEvent = _onEvent;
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
    switch (e.type) {
      case EvType.pickup:
        board.flash(e.spot!);
        fx.pickup(board.centreOf(e.spot!), e.side, r);
        _hand = e.spot;
      case EvType.drop:
        final to = e.spot!;
        board.flash(to);
        fx.sow(board.centreOf(_hand ?? to), board.centreOf(to), e.side, r,
            to.isStore);
        _hand = to;
      case EvType.capture:
        final store = Spot.store(e.side);
        board.flash(store);
        fx.capture(
            board.centreOf(e.spot!),
            board.centreOf(Board.opposite(e.spot!)),
            board.centreOf(store),
            e.side,
            e.amount,
            r);
        _float(e.text, board.centreOf(e.spot!), Pal.ink, 20);
      case EvType.tally:
        if (e.spot != null) {
          _float(e.text, board.centreOf(e.spot!) + const Offset(0, -30),
              e.side == 0 ? Pal.teal : Pal.blood, 18);
        }
      case EvType.score:
        board.strike(e.text, e.side);
        fx.strike(board.centreOf(Spot.store(e.side)), e.side, e.amount);
      case EvType.extraTurn:
        _float('Extra turn!', centre + const Offset(0, -34), Pal.gold, 20);
        fx.extraTurn(board.centreOf(Spot.store(e.side)), board.storeRx * 1.25,
            board.storeRy * 1.02);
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
        // Fresh stones bloom into every pit, and the storm swells.
        for (var side = 0; side < 2; side++) {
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
  double get pitRadius => _pitR;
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
  int _strikeSide = 0;
  double _strikeT = 0;

  /// Show a strike ("7 x 3 = 21") in place of the running tally for a beat.
  void strike(String text, int side) {
    _strike = text;
    _strikeSide = side;
    _strikeT = 1.1;
  }

  void flash(Spot s) {
    _flash = s;
    _flashT = 0.22;
  }

  @override
  void update(double dt) {
    _time += dt;
    fx.update(dt);
    if (_flashT > 0) _flashT = max(0, _flashT - dt);
    if (_strikeT > 0) _strikeT = max(0, _strikeT - dt);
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
      }
    }

    // Pigment soaking into the wood, then the stones, then light in the air.
    fx.paintUnder(canvas);
    for (var side = 0; side < 2; side++) {
      final sc = centreOf(Spot.store(side));
      final store = b.stores[side];
      final shown = min(store.length, 40);
      for (var k = 0; k < shown; k++) {
        final o = stoneSlot(k, shown);
        _stone(
            canvas,
            sc + Offset(o.dx * srx * 1.15, o.dy * sry * 1.3),
            store[store.length - shown + k],
            k,
            Spot.store(side),
            k == shown - 1);
      }
      for (var i = 0; i < Board.pitsPerSide; i++) {
        final spot = Spot(side, i);
        final pc = centreOf(spot);
        final stones = b.pits[side][i];
        for (var k = 0; k < stones.length; k++) {
          final o = stoneSlot(k, stones.length);
          _stone(canvas, pc + o * (_pitR * 0.8) + Offset(0, -_pitR * 0.06),
              stones[k], k + i * 7, spot, k == stones.length - 1);
        }
      }
    }
    fx.paintMotes(canvas);
    fx.paintOver(canvas);

    // Numbers and runes go on last so no spell can hide them.
    for (var side = 0; side < 2; side++) {
      final sc = centreOf(Spot.store(side));
      final lc = Offset(sc.dx + (side == 0 ? -1 : 1) * srx * 1.35,
          sc.dy + (side == 0 ? 1 : -1) * sry * 0.95);
      wash(canvas, blob(lc, 13, 12, 90 + side), Pal.paper, alpha: 0.92);
      _label(canvas, '${b.stores[side].length}', lc, 15, bold: true);
      for (var i = 0; i < Board.pitsPerSide; i++) {
        final pc = centreOf(Spot(side, i));
        final ly = side == 0 ? pc.dy + _pitR + 9 : pc.dy - _pitR - 9;
        _label(canvas, '${b.pits[side][i].length}', Offset(pc.dx, ly), 14);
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
    if (_strikeT > 0) {
      final pop = 1 + 0.25 * max(0, _strikeT - 0.9) / 0.2;
      canvas.save();
      canvas.translate(_body.center.dx, _body.center.dy);
      canvas.scale(pop);
      _label(canvas, _strike!, Offset.zero, 34,
          bold: true,
          color: darken(_strikeSide == 0 ? Pal.teal : Pal.blood, 0.35));
      canvas.restore();
    } else {
      _label(canvas, '${v.bank} × ${v.mult}', _body.center, 28,
          bold: true,
          color: darken(v.current == 0 ? Pal.teal : Pal.blood, 0.35));
    }
    canvas.restore();
  }

  final _ring = Paint()..style = PaintingStyle.stroke;

  /// The glow on a pit you may play. [hint] 0: a plain gold ring. 1: earns an
  /// extra turn, a bright double ring with stars circling. 2: captures, a red
  /// ring. -1: a spell target, teal.
  void _enchant(Canvas canvas, Offset pc, int i, int hint, double pulse) {
    final col = hint < 0
        ? Pal.teal
        : hint == 2
            ? Pal.blood
            : Pal.gold;
    final strong = hint > 0;
    final inner = blob(pc, _pitR + 3, _pitR + 2, i + 60, wobble: 0.04);
    // A soft halo of wash under a crisper ring.
    canvas.drawPath(
        inner,
        _ring
          ..strokeWidth = strong ? 11 : 8
          ..color = lighten(col, 0.3).withValues(alpha: 0.14 + 0.12 * pulse));
    canvas.drawPath(
        inner,
        _ring
          ..strokeWidth = strong ? 4.5 : 3
          ..color = col.withValues(alpha: (strong ? 0.7 : 0.4) + 0.3 * pulse));
    if (hint == 1) {
      canvas.drawPath(
          blob(pc, _pitR + 9, _pitR + 8, i + 61, wobble: 0.04),
          _ring
            ..strokeWidth = 2.5
            ..color = Pal.gold.withValues(alpha: 0.5 + 0.4 * pulse));
    }
    // Little lights circling the rim: stars for an extra turn, motes else.
    final n = strong ? 3 : 2;
    final rr = _pitR + (hint == 1 ? 9 : 3);
    for (var k = 0; k < n; k++) {
      final a = _time * (strong ? 0.9 : 0.6) + i * 1.7 + k * 2 * pi / n;
      final tw = 0.6 + 0.4 * sin(_time * 2.3 + k * 2.1 + i);
      fx.star(canvas, pc.dx + cos(a) * rr, pc.dy + sin(a) * rr * 0.97,
          hint == 1 ? 5.5 : 3.6, col, tw,
          turn: a);
    }
  }

  void _stone(
      Canvas canvas, Offset at, Stone s, int seed, Spot spot, bool newest) {
    var r = _pitR * 0.2;
    if (newest && _flashT > 0 && _flash == spot) r *= 1 + _flashT * 3;
    paintStone(canvas, at, r, s, seed);
  }

  void _label(Canvas canvas, String text, Offset centre, double size,
      {bool bold = false, Color? color}) {
    final tp = _labels.putIfAbsent('$text/$size/$color', () {
      return TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: size,
            color: color ?? Pal.ink.withValues(alpha: bold ? 0.95 : 0.75),
            shadows: !bold
                ? null
                : const [
                    Shadow(color: Pal.paper, blurRadius: 5),
                    Shadow(color: Pal.paper, blurRadius: 2),
                  ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    });
    tp.paint(canvas, centre - Offset(tp.width / 2, tp.height / 2));
  }
}
