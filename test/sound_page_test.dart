import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/bands.dart';

import 'fakes/app.dart';

void main() {
  testWidgets('controls in order from top to bottom', (tester) async {
    await pumpApp(tester);
    double y(String key) => tester.getTopLeft(find.byKey(Key(key))).dy;
    final order = ['play', 'band-1', 'window'];
    for (var i = 1; i < order.length; i++) {
      expect(y(order[i]), greaterThan(y(order[i - 1])), reason: order[i]);
    }
    await tester.scrollUntilVisible(find.text('SAVED NOISES'), 200);
    expect(tester.getTopLeft(find.text('SAVED NOISES')).dy, greaterThan(y('window')));
    // Sliders 1–8 from left to right.
    for (var i = 2; i <= 8; i++) {
      expect(tester.getCenter(find.byKey(Key('band-$i'))).dx, greaterThan(tester.getCenter(find.byKey(Key('band-${i - 1}'))).dx));
    }
    // Algorithm and stereo live in Settings now.
    expect(find.byKey(const Key('algorithm')), findsNothing);
    expect(find.byKey(const Key('multi')), findsNothing);
    await finish(tester);
  });

  testWidgets('no numbers, units or percents', (tester) async {
    await pumpApp(tester);
    expect(find.textContaining(RegExp(r'\d|%|Hz|oct')), findsNothing);
    expect(find.text('Frequency window'), findsOneWidget);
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
    await finish(tester);
  });

  testWidgets('one slider with two thumbs sets the window', (tester) async {
    final (c, _) = await pumpApp(tester);
    final slider = find.byKey(const Key('window'));
    expect(tester.widget<RangeSlider>(slider).values, const RangeValues(0, 1));
    // Drag the low thumb (at the left end) towards the middle.
    final rect = tester.getRect(slider);
    await tester.dragFrom(Offset(rect.left + 24, rect.center.dy), Offset(rect.width * 0.4, 0));
    await tester.pumpAndSettle();
    expect(c.settings.windowOct, lessThan(9));
    final (lo, hi) = windowToSlider(c.settings);
    expect(lo, greaterThan(0.2));
    expect(hi, closeTo(1, 1e-6), reason: 'high thumb stays');
    expect(tester.widget<RangeSlider>(slider).values.start, closeTo(lo, 1e-9));
    await finish(tester);
  });
}
