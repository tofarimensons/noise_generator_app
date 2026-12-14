import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/app_controller.dart';
import 'package:pshhhhh/main.dart';
import 'package:pshhhhh/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// A controller wired to fakes, loaded and started.
Future<(AppController, FakeEngine)> fakeController() async {
  SharedPreferences.setMockInitialValues({});
  final engine = FakeEngine();
  final c = AppController(
    engine: engine,
    synth: FakeSynth(),
    prefs: await SharedPreferences.getInstance(),
    askNotifications: () async {},
  )..load();
  await c.start();
  return (c, engine);
}

/// Pumps the whole app on a phone-sized screen.
Future<(AppController, FakeEngine)> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final (c, engine) = await fakeController();
  await tester.pumpWidget(MaterialApp(theme: flatTheme(Brightness.light), home: HomePage(c)));
  await tester.pump();
  return (c, engine);
}

/// Lets the controller's save and throttle timers run out before the test ends.
Future<void> finish(WidgetTester tester) => tester.pump(const Duration(seconds: 1));

/// Scrolls [f] into view and taps it.
Future<void> tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}
