import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/app.dart';

void main() {
  testWidgets('three tabs in order, opening on Sound', (tester) async {
    await pumpApp(tester);
    final labels = tester.widgetList<NavigationDestination>(find.byType(NavigationDestination)).map((d) => d.label);
    expect(labels, ['Sound', 'Visualise', 'Files']);
    expect(find.byKey(const Key('play')), findsOneWidget);
    await finish(tester);
  });

  testWidgets('tabs keep their state', (tester) async {
    await pumpApp(tester);
    await tester.drag(find.byKey(const PageStorageKey('sound')), const Offset(0, -300));
    await tester.pumpAndSettle();
    final offset = tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;
    expect(offset, greaterThan(0));
    await tester.tap(find.text('Files'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sound'));
    await tester.pumpAndSettle();
    expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, offset);
    await finish(tester);
  });

  testWidgets('tab bar flows on Visualise while playing, normal elsewhere', (tester) async {
    await pumpApp(tester);
    Color? barColor() {
      final bar = find.byType(NavigationBar);
      final theme = NavigationBarTheme.of(tester.element(bar));
      return theme.backgroundColor;
    }

    final normal = barColor();
    await tester.tap(find.text('Visualise'));
    await tester.pumpAndSettle();
    expect(barColor(), normal, reason: 'paused: normal golden-brown theme');

    await tester.tap(find.byKey(const Key('visualiser')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 150));
    final flowing = barColor();
    expect(flowing, isNot(normal));
    await tester.pump(const Duration(seconds: 3));
    expect(barColor(), isNot(flowing), reason: 'colours drift');

    await tester.tap(find.text('Sound'));
    await tester.pump();
    await tester.pump();
    expect(barColor(), normal);

    await tester.tap(find.byKey(const Key('play')));
    await finish(tester);
  });
}
