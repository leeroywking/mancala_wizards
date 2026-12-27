import 'dart:math';

import 'package:flame/components.dart' hide Snapshot;
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame/particles.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

import '../core/board.dart';
import '../core/content.dart';
import '../core/duel.dart';
import '../game/run_controller.dart';
import 'art.dart';
import 'watercolor.dart';

const fontFamily = 'Hand';

/// The Flame scene for a duel: the board, stones, floating numbers, sparks.
class DuelGame extends FlameGame {
  DuelGame(this.controller);

  final RunController controller;
  late final BoardComponent board;
  final _rng = Random();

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
    switch (e.type) {
      case EvType.pickup || EvType.drop:
        board.flash(e.spot!);
      case EvType.capture:
        board.flash(Spot.store(e.side));
        _float(e.text, board.centreOf(e.spot!), Pal.ink, 20);
      case EvType.tally:
        if (e.spot != null) {
          _float(e.text, board.centreOf(e.spot!) + const Offset(0, -30),
              e.side == 0 ? Pal.teal : Pal.blood, 18);
        }
      case EvType.score:
        board.strike(e.text, e.side);
        _sparks(board.centreOf(Spot.store(1 - e.side)),
            e.side == 0 ? Pal.gold : Pal.blood, 10 + min(e.amount, 50));
      case EvType.extraTurn:
        _float('Extra turn!', centre + const Offset(0, -34), Pal.gold, 20);
      case EvType.sweep || EvType.refill:
        break; // told in the banner
      case EvType.spell:
        final at = e.spot == null ? centre : board.centreOf(e.spot!);
        _float(e.text, at, Pal.teal, 22);
        _sparks(at, Pal.sky, 14);
      case EvType.turn || EvType.win:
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

  void _sparks(Offset at, Color color, int count) {
    add(ParticleSystemComponent(
      priority: 9,
      particle: Particle.generate(
        count: count,
        lifespan: 0.7,
        generator: (i) {
          final a = _rng.nextDouble() * 2 * pi;
          final v = 40 + _rng.nextDouble() * 110;
          return AcceleratedParticle(
            position: Vector2(at.dx, at.dy),
            speed: Vector2(cos(a) * v, sin(a) * v),
            acceleration: Vector2(0, 160),
            child: ComputedParticle(
              renderer: (canvas, p) => canvas.drawCircle(
                Offset.zero,
                3.5 * (1 - p.progress),
                Paint()
                  ..color = color.withValues(alpha: 0.8 * (1 - p.progress)),
              ),
            ),
          );
        },
      ),
    ));
  }
}

class BoardComponent extends PositionComponent with TapCallbacks {
  BoardComponent(this.c);

  final RunController c;
  double _time = 0;
  Spot? _flash;
  double _flashT = 0;

  Rect _body = Rect.zero;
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

    final body = Path()
      ..addRRect(RRect.fromRectAndRadius(
          _body.deflate(2), Radius.circular(_body.height * 0.22)));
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
    final pitArt = Art.of('pit');
    final storeArt = Art.of('store');

    final pulse = 0.5 + 0.5 * sin(_time * 3.2);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    for (var side = 0; side < 2; side++) {
      // Stores.
      final sc = centreOf(Spot.store(side));
      final srx = _storeW * 0.36, sry = _body.height * 0.36;
      if (storeArt != null) {
        Art.contain(canvas, storeArt,
            Rect.fromCenter(center: sc, width: srx * 2.5, height: sry * 2.35),
            turn: side == 1 ? pi : 0);
      } else {
        final sp = blob(sc, srx, sry, 40 + side, wobble: 0.04, points: 12);
        wash(canvas, sp, Pal.pit, alpha: 0.6, edge: 2.2);
      }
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
      final lc = Offset(sc.dx + (side == 0 ? -1 : 1) * srx * 1.35,
          sc.dy + (side == 0 ? 1 : -1) * sry * 0.95);
      wash(canvas, blob(lc, 13, 12, 90 + side), Pal.paper, alpha: 0.92);
      _label(canvas, '${store.length}', lc, 15, bold: true);

      // Pits.
      for (var i = 0; i < Board.pitsPerSide; i++) {
        final spot = Spot(side, i);
        final pc = centreOf(spot);
        if (pitArt != null) {
          Art.contain(canvas, pitArt,
              Rect.fromCircle(center: pc, radius: _pitR * 1.16));
        } else {
          final pp = blob(pc, _pitR, _pitR * 0.96, side * 10 + i, wobble: 0.05);
          wash(canvas, pp, Pal.pit, alpha: 0.62, edge: 2.2);
        }
        final stones = b.pits[side][i];

        if (side == 0 && c.playerCanAct) {
          final targeting = c.targeting != null;
          final on = targeting ? _canTarget(i) : stones.isNotEmpty;
          if (on) {
            // Gold ring: playable. Bright double ring: earns an extra turn.
            // Red ring: captures.
            final hint = targeting ? 0 : _hints(v)[i];
            final col = targeting
                ? Pal.teal
                : hint == 2
                    ? Pal.blood
                    : Pal.gold;
            canvas.drawPath(
                blob(pc, _pitR + 3, _pitR + 2, i + 60, wobble: 0.04),
                ring
                  ..strokeWidth = hint == 0 ? 3 : 4.5
                  ..color = col.withValues(
                      alpha: (hint == 0 ? 0.4 : 0.7) + 0.3 * pulse));
            if (hint == 1) {
              canvas.drawPath(
                  blob(pc, _pitR + 9, _pitR + 8, i + 61, wobble: 0.04),
                  ring
                    ..strokeWidth = 2.5
                    ..color = Pal.gold.withValues(alpha: 0.5 + 0.4 * pulse));
            }
          }
        }

        for (var k = 0; k < stones.length; k++) {
          final o = stoneSlot(k, stones.length);
          _stone(canvas, pc + o * (_pitR * 0.8) + Offset(0, -_pitR * 0.06),
              stones[k], k + i * 7, spot, k == stones.length - 1);
        }
        final ly = side == 0 ? pc.dy + _pitR + 9 : pc.dy - _pitR - 9;
        _label(canvas, '${stones.length}', Offset(pc.dx, ly), 14);
        final rune = side == 0 ? c.duel?.runes[i] : null;
        if (rune != null) {
          final rc = pc + Offset(_pitR * 0.8, _pitR * 0.75);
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
