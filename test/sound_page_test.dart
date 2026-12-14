import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/algorithm.dart';

import 'fakes/app.dart';

void main() {
  testWidgets('controls in order from top to bottom', (tester) async {
    await pumpApp(tester);
    double y(String key) => tester.getTopLeft(find.byKey(Key(key))).dy;
    final order = ['play', 'band-1', 'frequency', 'window', 'algorithm'];
    for (var i = 1; i < order.length; i++) {
      expect(y(order[i]), greaterThan(y(order[i - 1])), reason: order[i]);
    }
    expect(y('multi'), closeTo(y('algorithm'), 40));
    await tester.scrollUntilVisible(find.text('Saved noises'), 200);
    expect(tester.getTopLeft(find.text('Saved noises')).dy, greaterThan(y('algorithm')));
    // Sliders 1–8 from left to right.
    for (var i = 2; i <= 8; i++) {
      expect(tester.getCenter(find.byKey(Key('band-$i'))).dx, greaterThan(tester.getCenter(find.byKey(Key('band-${i - 1}'))).dx));
    }
    await finish(tester);
  });

  testWidgets('play button follows playback', (tester) async {
    final (c, engine) = await pumpApp(tester);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    await tester.tap(find.byKey(const Key('play')));
    await tester.pumpAndSettle();
    expect(c.playing, isTrue);
    expect(find.byIcon(Icons.pause), findsOneWidget);
    engine.external(false); // paused from the notification
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    await finish(tester);
  });

  testWidgets('dragging band 4 down cuts it', (tester) async {
    final (c, _) = await pumpApp(tester);
    await tester.drag(find.byKey(const Key('band-4')), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(c.settings.levels[3], 0);
    expect(find.text('0%'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('band labels follow the window', (tester) async {
    final (c, _) = await pumpApp(tester);
    c.setSettings(c.settings.copyWith(centerHz: 1000, windowOct: 8));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('band-label-1'))).data, '63–125\nHz');
    expect(tester.widget<Text>(find.byKey(const Key('band-label-8'))).data, '8–16\nkHz');
    expect(find.text('8.0 oct'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('algorithm dropdown lists all six and changes the sound', (tester) async {
    final (c, _) = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('algorithm')));
    await tester.pumpAndSettle();
    for (final a in NoiseAlgorithm.values) {
      expect(find.text(a.label), findsWidgets);
    }
    await tester.tap(find.text('Perlin').last);
    await tester.pumpAndSettle();
    expect(c.settings.algorithm, NoiseAlgorithm.perlin);
    await finish(tester);
  });

  testWidgets('Multi checkbox', (tester) async {
    final (c, _) = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('multi')));
    await tester.pump();
    expect(c.settings.multi, isTrue);
    await tester.tap(find.byKey(const Key('multi')));
    await tester.pump();
    expect(c.settings.multi, isFalse);
    await finish(tester);
  });
}
