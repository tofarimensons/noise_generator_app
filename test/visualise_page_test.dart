import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/ui/visualise_page.dart';

import 'fakes/app.dart';

Future<ui.FragmentProgram> noShader() => Future.error(UnsupportedError('no shader in tests'));

void main() {
  Future<(dynamic, ValueNotifier<double?>)> pump(WidgetTester tester, {bool visible = true}) async {
    final (c, _) = await fakeController();
    final chrome = ValueNotifier<double?>(null);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TickerMode(
          enabled: visible,
          child: VisualisePage(c, chrome: chrome, loadShader: noShader),
        ),
      ),
    ));
    await tester.pump();
    return (c, chrome);
  }

  testWidgets('draws without the shader, frozen while paused', (tester) async {
    final (c, chrome) = await pump(tester);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(c.playing, isFalse);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(chrome.value, isNull);
    await finish(tester);
  });

  testWidgets('tap plays: frames run and the chrome flows; tap again pauses', (tester) async {
    final (c, chrome) = await pump(tester);
    await tester.tap(find.byKey(const Key('visualiser')));
    await tester.pump();
    expect(c.playing, isTrue);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.binding.hasScheduledFrame, isTrue);
    expect(chrome.value, isNotNull);
    final t1 = chrome.value!;
    await tester.pump(const Duration(milliseconds: 300));
    expect(chrome.value!, greaterThan(t1));

    await tester.tap(find.byKey(const Key('visualiser')));
    await tester.pump();
    expect(c.playing, isFalse);
    expect(chrome.value, isNull);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isFalse);
    await finish(tester);
  });

  testWidgets('hidden tab computes no frames even while playing', (tester) async {
    final (c, chrome) = await pump(tester, visible: false);
    await c.togglePlay();
    await tester.pump();
    expect(c.playing, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(chrome.value, isNull);
    await c.togglePlay();
    await finish(tester);
  });
}
