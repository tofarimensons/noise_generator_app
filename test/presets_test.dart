import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/app.dart';

void main() {
  Future<void> show(WidgetTester tester, Finder f) async {
    await tester.scrollUntilVisible(f, 200);
    await tester.pumpAndSettle();
  }

  testWidgets('save as new, then save again after editing', (tester) async {
    final (c, _) = await pumpApp(tester);
    await show(tester, find.byKey(const Key('save-new')));
    await tester.tap(find.byKey(const Key('save-new')));
    await tester.pumpAndSettle();
    expect(find.text('My noise'), findsWidgets); // pre-filled
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(c.activePreset, 'My noise');
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'My noise')).selected, isTrue);

    c.setSettings(c.settings.withLevel(5, 0.2));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('save-again')), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('save-again')));
    expect(find.byKey(const Key('save-again')), findsNothing);
    expect(c.presets['My noise']!.levels[5], 0.2);
    await finish(tester);
  });

  testWidgets('taken names are refused', (tester) async {
    await pumpApp(tester);
    await show(tester, find.byKey(const Key('save-new')));
    await tester.tap(find.byKey(const Key('save-new')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Pink');
    await tester.pump();
    expect(find.text('This name is already used'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save')).onPressed, isNull);
    await finish(tester);
  });

  testWidgets('rename and delete from the long-press menu', (tester) async {
    final (c, _) = await pumpApp(tester);
    c.applyPreset('Brown');
    await tester.pumpAndSettle();
    await show(tester, find.byKey(const ValueKey('noise-Brown')));
    await tester.longPress(find.byKey(const ValueKey('noise-Brown')));
    await tester.pumpAndSettle();
    for (final t in ['Apply', 'Update with current settings', 'Rename', 'Delete']) {
      expect(find.text(t), findsOneWidget);
    }
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Deep');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(c.presets.keys.toList()[2], 'Deep');
    expect(c.activePreset, 'Deep');

    await tester.ensureVisible(find.byKey(const ValueKey('noise-Deep')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const ValueKey('noise-Deep')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(c.presets.containsKey('Deep'), isTrue);

    await tester.ensureVisible(find.byKey(const ValueKey('noise-Deep')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const ValueKey('noise-Deep')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(c.presets.containsKey('Deep'), isFalse);
    expect(c.activePreset, isNull);
    await finish(tester);
  });
}
