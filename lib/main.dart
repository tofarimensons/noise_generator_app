import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_controller.dart';
import 'noise/engine_channel.dart';
import 'noise/synth_worker.dart';
import 'ui/backdrop.dart';
import 'ui/files_page.dart';
import 'ui/settings_page.dart';
import 'ui/sound_page.dart';
import 'ui/spill.dart';
import 'ui/theme.dart';
import 'ui/visualise_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw under the status bar: the visualiser fills the whole screen.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final controller = AppController(
    engine: MethodChannelEngine(),
    synth: await LoopSynth.spawn(),
    prefs: await SharedPreferences.getInstance(),
  )..load();
  runApp(PshApp(controller));
  controller.start();
}

class PshApp extends StatelessWidget {
  final AppController controller;
  const PshApp(this.controller, {super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'pshhhhh...',
        debugShowCheckedModeBanner: false,
        theme: darkAcademiaTheme(),
        home: HomePage(controller),
      );
}

class HomePage extends StatefulWidget {
  final AppController controller;
  const HomePage(this.controller, {super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const visualiseTab = 1;
  int _tab = 0;
  late final _lifecycle = AppLifecycleListener(onPause: widget.controller.save);

  /// Flow time of the visualiser while it runs; null otherwise.
  final _chrome = ValueNotifier<double?>(null);

  @override
  void dispose() {
    _lifecycle.dispose();
    _chrome.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final pages = [
      SafeArea(bottom: false, child: SoundPage(c)),
      // No safe area: the picture runs under the status bar.
      VisualisePage(c, chrome: _chrome),
      SafeArea(bottom: false, child: FilesPage(c)),
      SafeArea(bottom: false, child: SettingsPage(c)),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(child: PixelBackdrop()),
            IndexedStack(
              index: _tab,
              children: [
                // Hidden tabs keep their state but run no animations.
                for (var i = 0; i < pages.length; i++) TickerMode(enabled: i == _tab, child: pages[i]),
              ],
            ),
          ],
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(),
            ValueListenableBuilder<double?>(
              valueListenable: _chrome,
              builder: (context, t, _) {
                final bar = NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: (i) => setState(() => _tab = i),
                  destinations: const [
                    NavigationDestination(icon: Icon(Icons.graphic_eq), label: 'Sound'),
                    NavigationDestination(icon: Icon(Icons.blur_on), label: 'Visualise'),
                    NavigationDestination(icon: Icon(Icons.folder_open), label: 'Files'),
                    NavigationDestination(icon: Icon(Icons.tune), label: 'Settings'),
                  ],
                );
                if (t == null || _tab != visualiseTab) return bar;
                // The visualiser is flowing: the tab bar takes its colours.
                final theme = Theme.of(context);
                final palette = SpillPalette.byId(c.palette);
                return Theme(
                  data: theme.copyWith(navigationBarTheme: spillNavigationTheme(theme.navigationBarTheme, t, palette)),
                  child: bar,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
