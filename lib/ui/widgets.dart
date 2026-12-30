import 'package:flutter/material.dart';

import 'dart:ui' show PathMetric;

import '../game/access.dart';
import '../game/feel.dart';

import '../core/content.dart';
import 'art.dart';
import 'watercolor.dart';

const fell = 'Fell';
const hand = 'Hand';
const plain = 'Plain';

/// The family for body text, or for titles: the plain one when the player
/// has asked for it.
String fontFor({bool title = false}) =>
    access.plainFont ? plain : (title ? fell : hand);

TextStyle ink(double size,
        {Color color = Pal.ink,
        bool italic = false,
        bool title = false,
        double? height}) =>
    TextStyle(
      fontFamily: fontFor(title: title),
      fontSize: size,
      color: color,
      height: height,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      decoration: TextDecoration.none,
    );

class _Painter extends CustomPainter {
  _Painter(this.paintFn, [this.token]);
  final void Function(Canvas, Size) paintFn;
  final Object? token;
  @override
  void paint(Canvas canvas, Size size) => paintFn(canvas, size);
  @override
  bool shouldRepaint(_Painter old) => old.token != token;
}

/// Paper backdrop for every screen.
class Paper extends StatelessWidget {
  const Paper({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          painter: _Painter(paintPaper),
          child: SafeArea(child: child),
        ),
      );
}

/// A washed panel with an ink edge.
class WashCard extends StatelessWidget {
  const WashCard(
      {super.key,
      required this.child,
      this.color = Pal.paperDark,
      this.padding = const EdgeInsets.all(10)});
  final Widget child;
  final Color color;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _Painter((canvas, size) {
          final p = Path()
            ..addRRect(RRect.fromRectAndRadius(
                (Offset.zero & size).deflate(2), const Radius.circular(14)));
          wash(canvas, p, color, alpha: 0.85, edge: 2.5);
          inkLine(canvas, p, width: 1, alpha: 0.5);
        }, color),
        child: Padding(padding: padding, child: child),
      );
}

/// A painting on white, multiplied onto the paper so the white disappears.
class PaintedScene extends StatelessWidget {
  const PaintedScene(this.name, {super.key});
  final String name;
  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.infinite,
        painter: _Painter((canvas, s) {
          final art = Art.of(name);
          if (art != null) {
            Art.contain(canvas, art, Offset.zero & s, multiply: true);
          }
        }, name),
      );
}

class InkButton extends StatelessWidget {
  const InkButton(this.label,
      {super.key,
      required this.onTap,
      this.color = Pal.gold,
      this.fontSize = 17,
      this.selected = false,
      this.says});
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final double fontSize;
  final bool selected;

  /// What a screen reader calls the button, where the label alone ("5g",
  /// "Take") would not tell it from its neighbours.
  final String? says;

  /// The least a button measures, so a thumb can find it.
  static const minHeight = 48.0, minWidth = 64.0;

  /// How faint a button that cannot be used is drawn.
  static const offOpacity = 0.6;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    void tap() {
      feel.play('tap');
      onTap!();
    }

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      selected: selected ? true : null,
      label: says ?? label,
      onTap: enabled ? tap : null,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : offOpacity,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? tap : null,
          child: CustomPaint(
            painter: _Painter((canvas, size) {
              final p = blob(size.center(Offset.zero), size.width / 2 - 2,
                  size.height / 2 - 2, label.hashCode % 97,
                  wobble: 0.03, points: 14);
              wash(canvas, p, color, alpha: selected ? 1 : 0.8, edge: 2);
              if (enabled) {
                inkLine(canvas, p, width: selected ? 2.4 : 1, alpha: 0.7);
              } else {
                // A broken outline: "not now" without leaning on colour.
                final line = Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 1.2
                  ..color = Pal.ink.withValues(alpha: 0.75);
                for (final PathMetric m in p.computeMetrics()) {
                  for (var d = 0.0; d < m.length; d += 9) {
                    canvas.drawPath(m.extractPath(d, d + 5), line);
                  }
                }
              }
            }, '$label$selected$color$enabled'),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                  minHeight: minHeight, minWidth: minWidth),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1, style: ink(fontSize)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HpBar extends StatelessWidget {
  const HpBar(this.hp, this.max, {super.key, this.color = Pal.blood});
  final int hp, max;
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox(
        // Tall enough for its own numbers at any text size.
        height: MediaQuery.textScalerOf(context).scale(13) * 1.25 + 4,
        child: CustomPaint(
          painter: _Painter((canvas, size) {
            final r = (Offset.zero & size).deflate(1.5);
            final frame = Path()
              ..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(9)));
            wash(canvas, frame, Pal.paper, alpha: 0.9, edge: 0);
            canvas.save();
            canvas.clipPath(frame);
            final w = r.width * (hp / max).clamp(0.0, 1.0);
            wash(
                canvas,
                Path()..addRect(Rect.fromLTWH(r.left, r.top, w, r.height)),
                color,
                alpha: 0.8);
            canvas.restore();
            inkLine(canvas, frame, width: 1.2);
          }, '$hp/$max'),
          child: Center(child: Text('$hp / $max', style: ink(13))),
        ),
      );
}

class WizardPortrait extends StatelessWidget {
  const WizardPortrait(this.robe, this.seed, {super.key, this.size = 46});
  final Color robe;
  final int seed;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _Painter(
              (canvas, s) => paintWizard(canvas, Offset.zero & s, robe, seed),
              '$robe$seed'),
        ),
      );
}

class FamiliarIcon extends StatelessWidget {
  const FamiliarIcon(this.id, {super.key, this.size = 44});
  final FamiliarId id;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _Painter(
              (canvas, s) => paintFamiliar(canvas, Offset.zero & s, id), id),
        ),
      );
}

class SpellIcon extends StatelessWidget {
  const SpellIcon(this.id, {super.key, this.size = 44});
  final SpellId id;
  final double size;
  @override
  Widget build(BuildContext context) {
    final art = Art.of('spell_${id.name}');
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _Painter((canvas, s) {
          if (art != null) {
            Art.contain(canvas, art, Offset.zero & s);
            return;
          }
          final c = s.center(Offset.zero);
          final col = spellColors[id]!;
          wash(canvas, blob(c, s.width * 0.42, s.height * 0.36, id.index + 5),
              col,
              alpha: 0.55);
          wash(canvas, blob(c, s.width * 0.22, s.height * 0.26, id.index + 9),
              col,
              alpha: 0.9);
        }, id),
        child: art != null
            ? null
            : Center(
                child: Text(spellOf(id).name[0],
                    style: ink(size * 0.42, color: Pal.paper))),
      ),
    );
  }
}

class RuneIcon extends StatelessWidget {
  const RuneIcon(this.id, {super.key, this.size = 44});
  final RuneId id;
  final double size;
  @override
  Widget build(BuildContext context) {
    final art = Art.of('rune_${id.name}');
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _Painter((canvas, s) {
          if (art != null) {
            Art.contain(canvas, art, Offset.zero & s);
            return;
          }
          final c = s.center(Offset.zero);
          wash(canvas, blob(c, s.width * 0.4, s.height * 0.4, id.index + 31),
              runeColors[id]!,
              alpha: 0.9);
        }, id),
        child: art != null
            ? null
            : Center(
                child: Text(runeOf(id).name.split(' ').last[0],
                    style: ink(size * 0.45, color: Pal.paper))),
      ),
    );
  }
}

class BoonIcon extends StatelessWidget {
  const BoonIcon(this.id, {super.key, this.size = 44});
  final BoonId id;
  final double size;
  static const _tints = {
    BoonId.vigor: Pal.blood,
    BoonId.perch: Pal.pit,
    BoonId.focus: Pal.sky,
    BoonId.feather: Pal.ember,
    BoonId.purse: Pal.gold,
  };
  @override
  Widget build(BuildContext context) {
    final art = Art.of(id == BoonId.purse ? 'coin' : 'boon_${id.name}');
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _Painter((canvas, s) {
          if (art != null) {
            Art.contain(canvas, art, Offset.zero & s);
            return;
          }
          final c = s.center(Offset.zero);
          wash(canvas, blob(c, s.width * 0.4, s.height * 0.4, id.index + 51),
              _tints[id]!,
              alpha: 0.9);
        }, id),
        child: art != null
            ? null
            : Center(
                child: Text(boonOf(id).name[0],
                    style: ink(size * 0.45, color: Pal.paper))),
      ),
    );
  }
}

class MultBadge extends StatelessWidget {
  const MultBadge(this.mult, {super.key});
  final int mult;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 40,
        height: 34,
        child: CustomPaint(
          painter: _Painter((canvas, s) {
            wash(canvas, blob(s.center(Offset.zero), 18, 15, 77), Pal.gold,
                alpha: 0.85);
          }),
          child: Center(child: Text('×$mult', style: ink(17))),
        ),
      );
}

class GoldTag extends StatelessWidget {
  const GoldTag(this.gold, {super.key});
  final int gold;
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: CustomPaint(
              painter: _Painter((canvas, s) {
                final art = Art.of('coin');
                if (art != null) {
                  Art.contain(canvas, art, Offset.zero & s);
                  return;
                }
                final p = blob(s.center(Offset.zero), 8, 8, 5);
                wash(canvas, p, Pal.gold, alpha: 1);
                inkLine(canvas, p, width: 1);
              }),
            ),
          ),
          const SizedBox(width: 4),
          Text('$gold', style: ink(19)),
        ],
      );
}

Future<void> showInfo(BuildContext context,
    {required Widget icon,
    required String name,
    required String text,
    double maxWidth = 380,
    String? actionLabel,
    VoidCallback? onAction}) {
  final scroll = ScrollController();
  return showDialog<void>(
    context: context,
    barrierColor: Pal.ink.withValues(alpha: 0.35),
    builder: (ctx) => SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: WashCard(
              color: Pal.paper,
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(children: [
                    icon,
                    const SizedBox(width: 10),
                    Expanded(child: Text(name, style: ink(22))),
                  ]),
                  const SizedBox(height: 6),
                  Flexible(
                    child: Scrollbar(
                      controller: scroll,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: scroll,
                        padding: const EdgeInsets.only(right: 12),
                        child: Text(text, style: ink(16, height: 1.25)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (actionLabel != null) ...[
                        InkButton(actionLabel, color: Pal.blood, onTap: () {
                          Navigator.of(ctx).pop();
                          onAction?.call();
                        }),
                        const SizedBox(width: 10),
                      ],
                      InkButton('Close',
                          color: Pal.sky, onTap: () => Navigator.of(ctx).pop()),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Sound and buzz switches, for the title screen and the pause menu.
class FeelToggles extends StatelessWidget {
  const FeelToggles({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: feel,
        builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [
          InkButton('Sound: ${feel.sound ? 'on' : 'off'}',
              key: const Key('soundToggle'),
              color: Pal.paperDark,
              fontSize: 14,
              onTap: () => feel.sound = !feel.sound),
          const SizedBox(width: 10),
          InkButton('Vibration: ${feel.haptics ? 'on' : 'off'}',
              key: const Key('buzzToggle'),
              color: Pal.paperDark,
              fontSize: 14,
              onTap: () => feel.haptics = !feel.haptics),
        ]),
      );
}

/// Opens the options panel: text, font, speed, confirming moves, motion.
class OptionsButton extends StatelessWidget {
  const OptionsButton({super.key});
  @override
  Widget build(BuildContext context) => InkButton('Options',
      key: const Key('options'),
      color: Pal.paperDark,
      fontSize: 14,
      onTap: () => showOptions(context));
}

Future<void> showOptions(BuildContext context) {
  Widget row(String name, String value, VoidCallback next, Key key) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: InkButton('$name: $value',
            key: key,
            color: Pal.paperDark,
            fontSize: 15,
            says: '$name: $value. Tap to change.',
            onTap: next),
      );
  return showDialog<void>(
    context: context,
    barrierColor: Pal.ink.withValues(alpha: 0.35),
    builder: (ctx) => SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(8),
            // Solid paper behind the wash, so nothing shows through the
            // panel's own words.
            child: DecoratedBox(
              decoration: BoxDecoration(
                  color: Pal.paper, borderRadius: BorderRadius.circular(18)),
              child: WashCard(
                color: Pal.paper,
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                child: ListenableBuilder(
                  listenable: access,
                  builder: (ctx, _) => SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Options', style: ink(26, title: true)),
                        Wrap(
                          spacing: 10,
                          alignment: WrapAlignment.center,
                          children: [
                            row(
                                'Text',
                                access.largeText ? 'large' : 'normal',
                                () => access.largeText = !access.largeText,
                                const Key('optText')),
                            row(
                                'Font',
                                access.plainFont ? 'plain' : 'storybook',
                                () => access.plainFont = !access.plainFont,
                                const Key('optFont')),
                            row(
                                'Speed',
                                Access.paceNames[access.speed],
                                () => access.speed =
                                    (access.speed + 1) % Access.paces.length,
                                const Key('optSpeed')),
                            row(
                                'Confirm moves',
                                access.confirmMoves ? 'on' : 'off',
                                () =>
                                    access.confirmMoves = !access.confirmMoves,
                                const Key('optConfirm')),
                            row(
                                'Reduce motion',
                                switch (access.reduceMotion) {
                                  null => 'system',
                                  true => 'on',
                                  false => 'off',
                                },
                                () => access.reduceMotion =
                                        switch (access.reduceMotion) {
                                      null => true,
                                      true => false,
                                      false => null,
                                    },
                                const Key('optMotion')),
                          ],
                        ),
                        const SizedBox(height: 10),
                        InkButton('Close',
                            color: Pal.sky,
                            onTap: () => Navigator.of(ctx).pop()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
