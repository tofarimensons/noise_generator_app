import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/noise_settings.dart';
import 'package:pshhhhh/transfer.dart';
import 'package:pshhhhh/ui/files_page.dart';
import 'package:pshhhhh/ui/theme.dart';

import 'fakes/app.dart';

class FakeFiles implements FileAccess {
  (String, Uint8List)? saved;
  bool cancel = false;
  Uint8List? toOpen;

  @override
  Future<bool> save(String fileName, Uint8List bytes) async {
    if (cancel) return false;
    saved = (fileName, bytes);
    return true;
  }

  @override
  Future<Uint8List?> open() async => cancel ? null : toOpen;
}

void main() {
  late FakeFiles files;

  Future<dynamic> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final (c, _) = await fakeController();
    files = FakeFiles();
    await tester.pumpWidget(MaterialApp(
      theme: flatTheme(Brightness.light),
      home: Scaffold(body: FilesPage(c, files: files)),
    ));
    return c;
  }

  testWidgets('exports only the ticked noises', (tester) async {
    await pump(tester);
    for (final n in ['White', 'Blue', 'Violet', 'Grey']) {
      await tapVisible(tester, find.byKey(ValueKey('export-$n')));
    }
    expect(find.text('Export 2 noises'), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('export')));
    expect(files.saved!.$1, 'pshhhhh-noises.json');
    final r = parseImport(utf8.decode(files.saved!.$2));
    expect(r.noises.map((e) => e.$1), ['Pink', 'Brown']);
    expect(find.text('Exported 2 noises'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('export is disabled when nothing is ticked', (tester) async {
    final c = await pump(tester);
    for (final n in c.presets.keys) {
      await tapVisible(tester, find.byKey(ValueKey('export-$n')));
    }
    expect(tester.widget<ButtonStyleButton>(find.byKey(const Key('export'))).onPressed, isNull);
    await finish(tester);
  });

  testWidgets('cancelled export says nothing', (tester) async {
    await pump(tester);
    files.cancel = true;
    await tapVisible(tester, find.byKey(const Key('export')));
    expect(find.byType(SnackBar), findsNothing);
    await finish(tester);
  });

  testWidgets('import adds noises without touching the current sound', (tester) async {
    final c = await pump(tester);
    c.applyPreset('Pink');
    final before = c.settings;
    files.toOpen = Uint8List.fromList(utf8.encode(encodeExport({
      'Rain': NoiseSettings(centerHz: 3000),
      'Pink': NoiseSettings(windowOct: 2),
      'Fan': NoiseSettings(multi: true),
    })));
    await tapVisible(tester, find.byKey(const Key('import')));
    expect(find.text('Imported 3 noises'), findsOneWidget);
    expect(c.presets.keys.toList().sublist(6), ['Rain', 'Pink (2)', 'Fan']);
    expect(c.settings, before);
    expect(c.activePreset, 'Pink');
    // New noises start ticked for export.
    expect(find.text('Export 9 noises'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a file that is not a noise file changes nothing', (tester) async {
    final c = await pump(tester);
    final before = Map.of(c.presets);
    files.toOpen = Uint8List.fromList(utf8.encode('just some text'));
    await tapVisible(tester, find.byKey(const Key('import')));
    expect(find.text('This is not a pshhhhh noise file'), findsOneWidget);
    expect(c.presets, before);
    await finish(tester);
  });

  testWidgets('skipped noises are reported', (tester) async {
    await pump(tester);
    files.toOpen = Uint8List.fromList(utf8.encode(jsonEncode({
      'app': 'pshhhhh',
      'version': 1,
      'noises': [
        {'name': 'A', 'algorithm': 'random'},
        {'name': 'B', 'algorithm': 'purple'},
      ],
    })));
    await tapVisible(tester, find.byKey(const Key('import')));
    expect(find.textContaining('Imported 1 noise. Skipped 1: "B" has an unknown algorithm'), findsOneWidget);
    await finish(tester);
  });
}
