import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/app.dart';

void main() {
  testWidgets('four tabs in order, opening on Sound', (tester) async {
    await pumpApp(tester);
    final labels = tester.widgetList<NavigationDestination>(find.byType(NavigationDestination)).map((d) => d.label);
    expect(labels, ['Sound', 'Visualise', 'Files', 'Settings']);
    expect(find.byKey(const Key('play')), findsOneWidget);
    await finish(tester);
  });

  testWidgets('tabs keep their state', (tester) async {
    await pumpApp(tester);
    tester.view.physicalSize = const Size(1080, 1500); // short screen: Sound scrolls
    await tester.pump();
    await tester.drag(find.byKey(const Key('play')), const Offset(0, -300)); // not on a band slider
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

  testWidgets('the visualiser fills the screen above the tab bar', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 72); // status bar
    await pumpApp(tester);
    await tester.tap(find.text('Visualise'));
    await tester.pumpAndSettle();
    final pic = tester.getRect(find.byKey(const Key('visualiser')));
    final divider = tester.getRect(find.byType(Divider).last);
    expect(pic.top, 0, reason: 'runs under the status bar');
    expect(pic.left, 0);
    expect(pic.width, tester.view.physicalSize.width / tester.view.devicePixelRatio);
    expect(pic.bottom, divider.top);
    // The other tabs keep clear of the status bar.
    await tester.tap(find.text('Sound'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(const Key('play'))).dy, greaterThan(24));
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
