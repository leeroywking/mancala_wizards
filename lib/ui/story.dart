/// The story so far: what the apprentice has learned about the Long Game,
/// and the cutscenes already seen, to watch again.
library;

import 'package:flutter/material.dart';

import '../game/run_controller.dart';
import 'journey.dart';
import 'opening.dart';
import 'watercolor.dart';
import 'widgets.dart';

/// Plays [scene] over everything; a tap skips it.
Future<void> playScene(BuildContext context, Cutscene scene) =>
    Navigator.of(context).push(PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (ctx, _, __) => Scaffold(
            body: OpeningScene(
                scene: scene, onDone: () => Navigator.of(ctx).pop()))));

/// Starts a new run. The first run of a newly opened errand begins with
/// that errand's cutscene.
Future<void> startRun(BuildContext context, RunController c) async {
  final fresh = c.newlyUnlocked;
  if (fresh != null && fresh == c.difficulty && c.speed > 0) {
    await playScene(context, errandFor(fresh).intro);
  }
  c.store.write(null);
  c.newRun();
}

Future<void> showStory(BuildContext context, RunController c) =>
    Navigator.of(context).push(PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 150),
        pageBuilder: (ctx, _, __) => Scaffold(body: StoryScreen(c)),
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child)));

class StoryScreen extends StatelessWidget {
  const StoryScreen(this.c, {super.key});
  final RunController c;

  @override
  Widget build(BuildContext context) {
    // Tier 0 and the first tier share the first errand.
    final tiers = [for (var t = firstTier; t < errands.length; t++) t];
    return Paper(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                    child: Text('The story so far',
                        style: ink(30, height: 1, title: true))),
                InkButton('Back',
                    key: const Key('storyBack'),
                    color: Pal.sky,
                    onTap: () => Navigator.of(context).pop()),
              ]),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    for (final t in tiers)
                      _Chapter(
                        number: t - firstTier + 1,
                        errand: errands[t],
                        reached: c.unlocked >= t,
                        done: c.finished >= (t == firstTier ? 0 : t),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chapter extends StatelessWidget {
  const _Chapter(
      {required this.number,
      required this.errand,
      required this.reached,
      required this.done});
  final int number;
  final Errand errand;
  final bool reached, done;

  @override
  Widget build(BuildContext context) {
    final faint = Pal.ink.withValues(alpha: 0.45);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      decoration: BoxDecoration(
        color: (reached ? Pal.glow : Pal.paperDark).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: Pal.ink.withValues(alpha: reached ? 0.55 : 0.2), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(reached ? '$number. ${errand.name}' : '$number. ? ? ?',
              style: ink(22, title: true, color: reached ? Pal.ink : faint)),
          if (!reached)
            Text('Finish the errand before this one to find out.',
                style: ink(15, italic: true, color: faint))
          else ...[
            Text(errand.tagline, style: ink(16, italic: true)),
            if (done)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(errand.ending, style: ink(16)),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Not finished yet.',
                    style: ink(15, italic: true, color: faint)),
              ),
            const SizedBox(height: 8),
            Wrap(spacing: 10, runSpacing: 6, children: [
              InkButton('Watch the start',
                  key: Key('watchStart$number'),
                  fontSize: 14,
                  color: Pal.gold,
                  onTap: () => playScene(context, errand.intro)),
              if (done)
                InkButton('Watch the ending',
                    key: Key('watchEnd$number'),
                    fontSize: 14,
                    color: Pal.teal,
                    onTap: () => playScene(context, errand.outro)),
            ]),
          ],
        ],
      ),
    );
  }
}
