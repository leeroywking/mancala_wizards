/// Painted assets, decoded once at start-up so every screen can draw them
/// synchronously. Anything missing falls back to the procedural drawing.
library;

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

class Art {
  static final _img = <String, ui.Image>{};

  static const files = [
    'wood.jpg',
    'paper.jpg',
    'title.jpg',
    'pit.png',
    'store.png',
    'coin.png',
    'stone_blue.png',
    'stone_green.png',
    'stone_rose.png',
    'stone_amber.png',
    'stone_plum.png',
    'stone_ember.png',
    'wiz_player.png',
    'wiz_brindle.png',
    'wiz_morwen.png',
    'wiz_quillon.png',
    'wiz_tutor.png',
    'wiz_pip.png',
    'wiz_garrick.png',
    'wiz_odalys.png',
    'wiz_thistle.png',
    'wiz_bram.png',
    'wiz_grimsby.png',
    'wiz_vesper.png',
    'wiz_nyx.png',
    'wiz_fern.png',
    'wiz_sedge.png',
    'wiz_sigrun.png',
    'biome_wood.jpg',
    'biome_mire.jpg',
    'biome_peak.jpg',
    'intro_plain.jpg',
    'intro_wizard.jpg',
    'intro_stone.jpg',
    'intro_seat.jpg',
    'intro_long.jpg',
    'intro_archmage.jpg',
    'intro_home.jpg',
    'stone_star.png',
    'stone_gold.png',
    'boon_vigor.png',
    'boon_perch.png',
    'boon_focus.png',
    'boon_feather.png',
    'fam_owl.png',
    'fam_toad.png',
    'fam_fox.png',
    'fam_raven.png',
    'fam_cat.png',
    'fam_moth.png',
    'fam_snail.png',
    'fam_salamander.png',
    'fam_rat.png',
    'fam_drake.png',
    'fam_hare.png',
    'fam_magpie.png',
    'fam_hedgehog.png',
    'fam_bat.png',
    'fam_scarab.png',
    'spell_gust.png',
    'spell_kindle.png',
    'spell_mend.png',
    'spell_mirror.png',
    'rune_power.png',
    'rune_plenty.png',
    'rune_ward.png',
  ];

  static const stoneKeys = [
    'stone_blue',
    'stone_green',
    'stone_rose',
    'stone_amber',
    'stone_plum'
  ];

  static Future<void> load() => Future.wait(files.map((f) async {
        try {
          final data = await rootBundle.load('assets/art/$f');
          final codec =
              await ui.instantiateImageCodec(data.buffer.asUint8List());
          _img[f.split('.').first] = (await codec.getNextFrame()).image;
        } catch (_) {
          // Not shipped yet: the caller draws its fallback.
        }
      }));

  static ui.Image? of(String key) => _img[key];

  static final _paint = ui.Paint()..filterQuality = ui.FilterQuality.medium;

  /// Draw [im] fitted inside [box] (keeping its shape), optionally rotated.
  static void contain(ui.Canvas canvas, ui.Image im, ui.Rect box,
      {double turn = 0, double alpha = 1, bool multiply = false}) {
    final s = min(box.width / im.width, box.height / im.height);
    final dst = ui.Rect.fromCenter(
        center: ui.Offset.zero, width: im.width * s, height: im.height * s);
    canvas.save();
    canvas.translate(box.center.dx, box.center.dy);
    if (turn != 0) canvas.rotate(turn);
    _paint
      ..color = ui.Color.fromRGBO(255, 255, 255, alpha)
      ..blendMode = multiply ? ui.BlendMode.multiply : ui.BlendMode.srcOver;
    canvas.drawImageRect(
        im,
        ui.Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
        dst,
        _paint);
    _paint.blendMode = ui.BlendMode.srcOver;
    canvas.restore();
  }

  /// Draw [im] so it covers [box], cropping the overflow.
  static void cover(ui.Canvas canvas, ui.Image im, ui.Rect box) {
    final s = max(box.width / im.width, box.height / im.height);
    final w = box.width / s, h = box.height / s;
    _paint.color = const ui.Color(0xFFFFFFFF);
    canvas.drawImageRect(
        im,
        ui.Rect.fromLTWH((im.width - w) / 2, (im.height - h) / 2, w, h),
        box,
        _paint);
  }
}
