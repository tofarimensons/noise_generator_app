import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/algorithm.dart';
import 'package:pshhhhh/ui/spill.dart';

import 'fakes/app.dart';

Future<void> openSettings(WidgetTester tester) async {
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('algorithm dropdown lists all six and changes the sound', (tester) async {
    final (c, _) = await pumpApp(tester);
    await openSettings(tester);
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

  testWidgets('mono / stereo toggle', (tester) async {
    final (c, _) = await pumpApp(tester);
    await openSettings(tester);
    await tester.tap(find.text('Stereo'));
    await tester.pump();
    expect(c.settings.multi, isTrue);
    await tester.tap(find.text('Mono'));
    await tester.pump();
    expect(c.settings.multi, isFalse);
    await finish(tester);
  });

  testWidgets('every palette is listed and picking one selects it', (tester) async {
    final (c, _) = await pumpApp(tester);
    await openSettings(tester);
    for (final p in SpillPalette.all) {
      expect(find.byKey(ValueKey('palette-${p.id}')), findsOneWidget);
    }
    await tapVisible(tester, find.byKey(const ValueKey('palette-verdigris')));
    expect(c.palette, 'verdigris');
    await finish(tester);
  });

  testWidgets('no numbers, units or percents', (tester) async {
    await pumpApp(tester);
    await openSettings(tester);
    expect(find.textContaining(RegExp(r'\d|%|Hz|oct')), findsNothing);
    await finish(tester);
  });
}
