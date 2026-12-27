/// Procedural watercolour-and-ink drawing. Placeholder art: every shape here
/// is meant to be swapped for painted assets later.
library;

import 'dart:math';
import 'dart:ui';

import '../core/board.dart';
import '../core/content.dart';
import 'art.dart';

class Pal {
  static const paper = Color(0xFFF4ECD8);
  static const paperDark = Color(0xFFE6D8B8);
  static const ink = Color(0xFF3B2F2A);
  static const wood = Color(0xFFC9A77C);
  static const pit = Color(0xFF9C7B5B);
  static const gold = Color(0xFFD9A441);
  static const blood = Color(0xFFC4574E);
  static const teal = Color(0xFF4F8F96);
  static const arcane = Color(0xFF5A3FB0);
  static const glow = Color(0xFFFFF8E1);
  static const sky = Color(0xFF8FB7CF);
  static const ember = Color(0xFFE2572B);
  static const stones = [
    Color(0xFF5B7DB1),
    Color(0xFF7FA58A),
    Color(0xFFC97B84),
    Color(0xFFB58A3C),
    Color(0xFF8E6C9E),
  ];
  static const rivalRobes = [
    Color(0xFF7FA58A),
    Color(0xFF8E6C9E),
    Color(0xFF7A3E48),
    Color(0xFFC9A03C),
    Color(0xFF6FA36B),
    Color(0xFFC0703A),
    Color(0xFF3F4F8A),
    Color(0xFFB5483F),
    Color(0xFF8A7A5A),
    Color(0xFF7D8088),
    Color(0xFF8C2F3A),
    Color(0xFFA68CC4),
    Color(0xFF6E8B4E),
    Color(0xFF4C7A78),
    Color(0xFF9CC3D9),
  ];
}

Color darken(Color c, [double t = 0.3]) => Color.lerp(c, Pal.ink, t)!;
Color lighten(Color c, [double t = 0.4]) =>
    Color.lerp(c, const Color(0xFFFFFFFF), t)!;

double _noise(int seed, int i) {
  final x = sin(seed * 127.1 + i * 311.7) * 43758.5453;
  return (x - x.floorToDouble()) * 2 - 1;
}

/// A closed, slightly irregular hand-painted ellipse.
Path blob(Offset c, double rx, double ry, int seed,
    {double wobble = 0.07, int points = 9}) {
  final pts = <Offset>[
    for (var i = 0; i < points; i++)
      () {
        final a = i / points * 2 * pi + _noise(seed, 99) * 0.5;
        final k = 1 + wobble * _noise(seed, i);
        return c + Offset(cos(a) * rx * k, sin(a) * ry * k);
      }()
  ];
  Offset mid(Offset a, Offset b) => (a + b) / 2;
  final path = Path();
  final start = mid(pts.last, pts.first);
  path.moveTo(start.dx, start.dy);
  for (var i = 0; i < points; i++) {
    final p = pts[i];
    final m = mid(p, pts[(i + 1) % points]);
    path.quadraticBezierTo(p.dx, p.dy, m.dx, m.dy);
  }
  return path..close();
}

final _fill = Paint()..isAntiAlias = true;
final _stroke = Paint()
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..isAntiAlias = true;

/// Fill [path] like a wet wash: translucent body, pigment pooled at the edge.
void wash(Canvas canvas, Path path, Color color,
    {double alpha = 0.72, double edge = 1.6}) {
  canvas.drawPath(path, _fill..color = color.withValues(alpha: alpha));
  if (edge > 0) {
    canvas.drawPath(
        path,
        _stroke
          ..color = darken(color, 0.25).withValues(alpha: alpha * 0.7)
          ..strokeWidth = edge);
  }
}

void inkLine(Canvas canvas, Path path,
    {double width = 1.2, double alpha = 0.8}) {
  canvas.drawPath(
      path,
      _stroke
        ..color = Pal.ink.withValues(alpha: alpha)
        ..strokeWidth = width);
}

/// Paper with a few faint stains. Deterministic for a given size.
void paintPaper(Canvas canvas, Size size) {
  final paper = Art.of('paper');
  if (paper != null) {
    Art.cover(canvas, paper, Offset.zero & size);
    return;
  }
  canvas.drawRect(Offset.zero & size, _fill..color = Pal.paper);
  const tints = [Pal.gold, Pal.sky, Pal.blood, Pal.wood, Pal.teal];
  for (var i = 0; i < 9; i++) {
    final c = Offset((_noise(3, i) * 0.5 + 0.5) * size.width,
        (_noise(5, i) * 0.5 + 0.5) * size.height);
    final r = size.shortestSide * (0.25 + 0.2 * _noise(7, i).abs());
    canvas.drawPath(blob(c, r * 1.4, r, i + 11, wobble: 0.25),
        _fill..color = tints[i % tints.length].withValues(alpha: 0.055));
  }
  for (var i = 0; i < 140; i++) {
    final c = Offset((_noise(13, i) * 0.5 + 0.5) * size.width,
        (_noise(17, i) * 0.5 + 0.5) * size.height);
    canvas.drawCircle(c, 0.7, _fill..color = Pal.ink.withValues(alpha: 0.06));
  }
}

void paintStone(Canvas canvas, Offset c, double r, Stone s, int seed) {
  final art = Art.of(switch (s.kind) {
    StoneKind.ember => 'stone_ember',
    StoneKind.star => 'stone_star',
    StoneKind.gold => 'stone_gold',
    StoneKind.plain => Art.stoneKeys[s.tint % Art.stoneKeys.length],
  });
  if (art != null) {
    Art.contain(canvas, art, Rect.fromCircle(center: c, radius: r * 1.45),
        turn: _noise(seed, 3) * 3);
    return;
  }
  if (s.kind != StoneKind.plain) {
    canvas.drawCircle(
        c, r * 1.7, _fill..color = Pal.gold.withValues(alpha: 0.28));
    final p = blob(c, r, r, seed, wobble: 0.12, points: 7);
    wash(
        canvas,
        p,
        switch (s.kind) {
          StoneKind.star => const Color(0xFFF6EFD2),
          StoneKind.gold => Pal.gold,
          _ => Pal.ember,
        },
        alpha: 0.92,
        edge: 1.2);
    canvas.drawCircle(c + Offset(-r * 0.2, -r * 0.25), r * 0.35,
        _fill..color = const Color(0xFFFFE08A).withValues(alpha: 0.85));
    return;
  }
  final col = Pal.stones[s.tint % Pal.stones.length];
  final p = blob(c, r, r * 0.92, seed, wobble: 0.1, points: 7);
  wash(canvas, p, col, alpha: 0.88, edge: 1.2);
  canvas.drawCircle(c + Offset(-r * 0.28, -r * 0.3), r * 0.28,
      _fill..color = const Color(0xFFFFFFFF).withValues(alpha: 0.45));
}

/// Where stone [k] of [n] sits inside an ellipse (unit offsets, -1..1).
Offset stoneSlot(int k, int n) {
  final t = sqrt((k + 0.5) / max(n, 6));
  final a = k * 2.39996 + 0.7;
  return Offset(cos(a) * t, sin(a) * t) * 0.68;
}

/// A little wizard: hat, face, beard, robe.
void paintWizard(Canvas canvas, Rect r, Color robe, int seed,
    {bool beard = true}) {
  final art = Art.of(seed == 2
      ? 'wiz_player'
      : const [
          'wiz_brindle',
          'wiz_morwen',
          'wiz_quillon',
          'wiz_tutor',
          'wiz_pip',
          'wiz_garrick',
          'wiz_odalys',
          'wiz_thistle',
          'wiz_bram',
          'wiz_grimsby',
          'wiz_vesper',
          'wiz_nyx',
          'wiz_fern',
          'wiz_sedge',
          'wiz_sigrun',
        ][(seed - 5) % 15]);
  if (art != null) {
    Art.contain(canvas, art, r);
    return;
  }
  final w = r.width, h = r.height, cx = r.center.dx;
  final body = blob(Offset(cx, r.top + h * 0.86), w * 0.42, h * 0.26, seed);
  wash(canvas, body, robe);
  final face = blob(Offset(cx, r.top + h * 0.55), w * 0.2, h * 0.19, seed + 1);
  wash(canvas, face, const Color(0xFFE9C4A0), alpha: 0.95);
  if (beard) {
    final b = Path()
      ..moveTo(cx - w * 0.2, r.top + h * 0.58)
      ..quadraticBezierTo(cx, r.top + h * 1.02, cx + w * 0.2, r.top + h * 0.58)
      ..quadraticBezierTo(cx, r.top + h * 0.7, cx - w * 0.2, r.top + h * 0.58);
    wash(canvas, b, const Color(0xFFF7F3EA), alpha: 0.95, edge: 1);
  }
  final hat = Path()
    ..moveTo(cx - w * 0.36, r.top + h * 0.44)
    ..quadraticBezierTo(cx - w * 0.05, r.top + h * 0.3,
        cx + w * 0.12 + _noise(seed, 4) * w * 0.1, r.top + h * 0.02)
    ..quadraticBezierTo(
        cx + w * 0.12, r.top + h * 0.32, cx + w * 0.36, r.top + h * 0.44)
    ..quadraticBezierTo(cx, r.top + h * 0.5, cx - w * 0.36, r.top + h * 0.44);
  wash(canvas, hat, darken(robe, 0.15), alpha: 0.9);
  inkLine(canvas, hat, width: 1);
  final eye = _fill..color = Pal.ink;
  canvas.drawCircle(Offset(cx - w * 0.08, r.top + h * 0.54), w * 0.022, eye);
  canvas.drawCircle(Offset(cx + w * 0.08, r.top + h * 0.54), w * 0.022, eye);
}

const familiarColors = <FamiliarId, Color>{
  FamiliarId.owl: Color(0xFF9A7B5C),
  FamiliarId.toad: Color(0xFF7FA05A),
  FamiliarId.fox: Color(0xFFD9793B),
  FamiliarId.raven: Color(0xFF4A4A5E),
  FamiliarId.cat: Color(0xFFD9A441),
  FamiliarId.moth: Color(0xFFB7A6C9),
  FamiliarId.snail: Color(0xFFC79A8A),
  FamiliarId.salamander: Color(0xFFD9553B),
  FamiliarId.rat: Color(0xFF9C7B5B),
  FamiliarId.drake: Color(0xFF6F8FB0),
  FamiliarId.hare: Color(0xFFEDE6D6),
  FamiliarId.magpie: Color(0xFF3B3F52),
  FamiliarId.hedgehog: Color(0xFF8B6B4A),
  FamiliarId.bat: Color(0xFF7B6A93),
  FamiliarId.scarab: Color(0xFF3F9A8F),
};

/// A simple creature face: body wash, ears to suit, two ink eyes.
void paintFamiliar(Canvas canvas, Rect r, FamiliarId id) {
  final art = Art.of('fam_${id.name}');
  if (art != null) {
    Art.contain(canvas, art, r);
    return;
  }
  final col = familiarColors[id]!;
  final c = r.center + Offset(0, r.height * 0.06);
  final s = r.shortestSide;
  Path ear(double dx, bool pointed) {
    final base = c + Offset(dx * s * 0.22, -s * 0.22);
    return pointed
        ? (Path()
          ..moveTo(base.dx - s * 0.1, base.dy)
          ..lineTo(base.dx + dx * s * 0.05, base.dy - s * 0.22)
          ..lineTo(base.dx + s * 0.1, base.dy)
          ..close())
        : blob(base + Offset(0, -s * 0.04), s * 0.1, s * 0.1, id.index);
  }

  switch (id) {
    case FamiliarId.owl ||
          FamiliarId.fox ||
          FamiliarId.cat ||
          FamiliarId.drake ||
          FamiliarId.hare ||
          FamiliarId.bat:
      wash(canvas, ear(-1, true), darken(col, 0.1));
      wash(canvas, ear(1, true), darken(col, 0.1));
    case FamiliarId.toad ||
          FamiliarId.salamander ||
          FamiliarId.rat ||
          FamiliarId.hedgehog ||
          FamiliarId.scarab:
      wash(canvas, ear(-1, false), col);
      wash(canvas, ear(1, false), col);
    case FamiliarId.moth:
      wash(canvas, blob(c + Offset(-s * 0.3, 0), s * 0.2, s * 0.28, 3),
          lighten(col, 0.2));
      wash(canvas, blob(c + Offset(s * 0.3, 0), s * 0.2, s * 0.28, 4),
          lighten(col, 0.2));
    case FamiliarId.snail:
      wash(canvas, blob(c + Offset(s * 0.16, -s * 0.12), s * 0.26, s * 0.26, 5),
          darken(col, 0.2));
    case FamiliarId.raven || FamiliarId.magpie:
      break;
  }
  final wide = id == FamiliarId.toad || id == FamiliarId.snail;
  wash(
      canvas,
      blob(c, s * (wide ? 0.36 : 0.3), s * (wide ? 0.26 : 0.3), id.index + 20),
      col,
      alpha: 0.9);
  final eye = _fill..color = Pal.ink;
  final big = id == FamiliarId.owl ? 0.06 : 0.035;
  if (id == FamiliarId.owl) {
    final ring = _fill..color = const Color(0xFFFFE9B0);
    canvas.drawCircle(c + Offset(-s * 0.11, -s * 0.04), s * 0.09, ring);
    canvas.drawCircle(c + Offset(s * 0.11, -s * 0.04), s * 0.09, ring);
    eye.color = Pal.ink;
  }
  canvas.drawCircle(c + Offset(-s * 0.11, -s * 0.04), s * big, eye);
  canvas.drawCircle(c + Offset(s * 0.11, -s * 0.04), s * big, eye);
  if (id == FamiliarId.raven || id == FamiliarId.owl) {
    final beak = Path()
      ..moveTo(c.dx - s * 0.05, c.dy + s * 0.04)
      ..lineTo(c.dx, c.dy + s * 0.16)
      ..lineTo(c.dx + s * 0.05, c.dy + s * 0.04)
      ..close();
    wash(canvas, beak, Pal.gold, alpha: 1, edge: 0.8);
  }
}

const spellColors = <SpellId, Color>{
  SpellId.gust: Pal.sky,
  SpellId.kindle: Pal.ember,
  SpellId.mend: Color(0xFF7FA58A),
  SpellId.mirror: Color(0xFF8E6C9E),
};

const runeColors = <RuneId, Color>{
  RuneId.power: Pal.blood,
  RuneId.plenty: Color(0xFF6E9A5B),
  RuneId.ward: Color(0xFF5B7DB1),
};
