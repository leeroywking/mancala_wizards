import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'dart:convert';

import 'game/access.dart';
import 'game/feel.dart';
import 'game/run_controller.dart';
import 'ui/art.dart';
import 'ui/journey.dart';
import 'ui/opening.dart';
import 'ui/screens.dart';
import 'ui/watercolor.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(
      [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await Art.load();
  final prefs = await SharedPreferences.getInstance();
  feel
    ..restore(
        sound: prefs.getBool('sound') ?? true,
        haptics: prefs.getBool('haptics') ?? true)
    ..onChange = (sound, haptics) {
      prefs.setBool('sound', sound);
      prefs.setBool('haptics', haptics);
    }
    ..backend = (DeviceFeel()..warmUp());
  Map<String, Object?>? saved;
  try {
    saved = (jsonDecode(prefs.getString('access') ?? 'null') as Map?)
        ?.cast<String, Object?>();
  } catch (_) {}
  access
    ..restore(saved)
    ..onChange = (j) => prefs.setString('access', jsonEncode(j));
  runApp(MancalaWizardsApp(RunController(store: PrefsStore(prefs)),
      opening: true));
}

class MancalaWizardsApp extends StatefulWidget {
  const MancalaWizardsApp(this.controller, {super.key, this.opening = false});
  final RunController controller;

  /// Whether to play the short opening before the title screen.
  final bool opening;

  @override
  State<MancalaWizardsApp> createState() => _MancalaWizardsAppState();
}

class _MancalaWizardsAppState extends State<MancalaWizardsApp> {
  late bool _opening = widget.opening;
  RunController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    access.addListener(_optionsChanged);
  }

  @override
  void dispose() {
    access.removeListener(_optionsChanged);
    super.dispose();
  }

  /// A new font or text size touches every screen, so all of them are
  /// built again, including the ones that never change otherwise.
  void _optionsChanged() {
    if (!mounted) return;
    setState(() {});
    void again(Element e) {
      e.markNeedsBuild();
      e.visitChildren(again);
    }

    context.visitChildElements(again);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Mancala Wizards',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          fontFamily: hand,
          scaffoldBackgroundColor: Pal.paper,
          colorScheme: ColorScheme.fromSeed(seedColor: Pal.gold),
        ),
        builder: (context, child) => frameApp(child!, web: kIsWeb),
        home: Scaffold(
          body: _opening
              ? OpeningScene(
                  scene: errandFor(controller.difficulty).intro,
                  onDone: () => setState(() => _opening = false))
              : ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) => switch (controller.phase) {
                    Phase.title => TitleScreen(controller),
                    Phase.pick => PickScreen(controller),
                    Phase.intro => IntroScreen(controller),
                    Phase.boon => BoonScreen(controller),
                    Phase.duel ||
                    Phase.won =>
                      DuelScreen(controller, key: ValueKey(controller.duel)),
                    Phase.shop => ShopScreen(controller),
                    Phase.victory || Phase.defeat => EndScreen(controller),
                  },
                ),
        ),
      );
}

/// What every screen is wrapped in: the browser's fixed-shape stage where
/// there is one, and inside it the text size the player is given.
Widget frameApp(Widget child, {required bool web}) {
  final sized = TextSized(child);
  return web ? BrowserStage(sized) : sized;
}

/// Follows the device's text size only as far as the screens can hold it,
/// with the player's own options laid over it. It reads the screen it is
/// given, so inside the browser stage it keeps the stage's size.
class TextSized extends StatelessWidget {
  const TextSized(this.child, {super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final query = MediaQuery.of(context);
    access.systemText = query.textScaler.scale(100) / 100;
    access.systemStill = query.disableAnimations;
    return MediaQuery(
      data: query.copyWith(textScaler: TextScaler.linear(access.textFactor)),
      child: child,
    );
  }
}

/// The size the game is laid out at inside a browser window of [window]:
/// a phone held sideways. The picture is then scaled to fit the window, so a
/// big monitor shows a bigger phone screen, not a stretched layout.
Size stageSize(Size window) {
  const phoneHeight = 440.0;
  final height = window.height < phoneHeight ? window.height : phoneHeight;
  final shape = (window.width / window.height).clamp(16 / 9, 19.5 / 9);
  return Size(height * shape, height);
}

/// Frames the game for a browser, which has no fixed screen shape and
/// cannot be turned for the player the way the app is.
class BrowserStage extends StatelessWidget {
  const BrowserStage(this.child, {super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final query = MediaQuery.of(context);
    final window = query.size;
    if (window.width < window.height) {
      return Paper(
        child: Center(
          child: Text('Turn your phone sideways to play.',
              textAlign: TextAlign.center, style: ink(22, title: true)),
        ),
      );
    }
    final stage = stageSize(window);
    return ColoredBox(
      color: Pal.paperDark,
      child: SizedBox.expand(
        child: FittedBox(
          child: SizedBox.fromSize(
            size: stage,
            child: ClipRect(
              child: MediaQuery(
                data: query.copyWith(size: stage),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps the run in progress in the platform's app preferences.
class PrefsStore implements SaveStore {
  PrefsStore(this.prefs);
  final SharedPreferences prefs;
  static const _key = 'run';

  @override
  String? read() => prefs.getString(_key);

  @override
  void write(String? data) {
    if (data == null) {
      prefs.remove(_key);
    } else {
      prefs.setString(_key, data);
    }
  }

  @override
  String? readMeta() => prefs.getString('meta');

  @override
  void writeMeta(String data) => prefs.setString('meta', data);
}
