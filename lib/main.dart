import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/run_controller.dart';
import 'ui/art.dart';
import 'ui/screens.dart';
import 'ui/watercolor.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(
      [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await Art.load();
  runApp(MancalaWizardsApp(RunController()));
}

class MancalaWizardsApp extends StatelessWidget {
  const MancalaWizardsApp(this.controller, {super.key});
  final RunController controller;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Mancala Wizards',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          fontFamily: hand,
          scaffoldBackgroundColor: Pal.paper,
          colorScheme: ColorScheme.fromSeed(seedColor: Pal.gold),
        ),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => switch (controller.phase) {
              Phase.title => TitleScreen(controller),
              Phase.pick => PickScreen(controller),
              Phase.duel || Phase.won => DuelScreen(controller,
                  key: ValueKey(controller.run.rivalIndex)),
              Phase.shop => ShopScreen(controller),
              Phase.victory || Phase.defeat => EndScreen(controller),
            },
          ),
        ),
      );
}
