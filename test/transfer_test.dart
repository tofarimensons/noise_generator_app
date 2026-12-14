import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/algorithm.dart';
import 'package:pshhhhh/noise/colour_presets.dart';
import 'package:pshhhhh/noise/noise_settings.dart';
import 'package:pshhhhh/transfer.dart';

void main() {
  test('round trip keeps names and settings, including Multi', () {
    final noises = {
      ...colourPresets(),
      'Night': NoiseSettings(algorithm: NoiseAlgorithm.perlin, centerHz: 90, windowOct: 2, multi: true),
    };
    final r = parseImport(encodeExport(noises));
    expect(r.skipped, isEmpty);
    expect(Map.fromEntries(r.noises.map((e) => MapEntry(e.$1, e.$2))), noises);
  });

  test('file format', () {
    final j = jsonDecode(encodeExport({'Fan': NoiseSettings()})) as Map<String, dynamic>;
    expect(j['app'], 'pshhhhh');
    expect(j['version'], 1);
    final n = (j['noises'] as List).single as Map<String, dynamic>;
    expect(n.keys, containsAll(['name', 'algorithm', 'centerHz', 'windowOct', 'levels', 'multi']));
    expect(n['algorithm'], 'random');
    expect(n['levels'], hasLength(8));
  });

  test('missing multi means off', () {
    final r = parseImport('{"app":"pshhhhh","version":1,"noises":[{"name":"Old","algorithm":"blue"}]}');
    expect(r.noises.single.$2.multi, isFalse);
  });

  test('duplicate names get (2), (3)', () {
    final s = NoiseSettings();
    final merged = mergeImported(['Rain', 'Rain (2)'], [('Rain', s), ('Rain', s), ('Fan', s)]);
    expect(merged.keys, ['Rain (3)', 'Rain (4)', 'Fan']);
    expect(mergeImported(['Rain'], [('Rain', s)]).keys, ['Rain (2)']);
  });

  test('not a noise file', () {
    for (final text in [
      'hello, this is a text file',
      '[1, 2, 3]',
      '{"app":"other","version":1,"noises":[]}',
      '{"app":"pshhhhh","version":2,"noises":[]}',
      '{"app":"pshhhhh","version":1}',
    ]) {
      expect(() => parseImport(text), throwsA(isA<FormatException>().having((e) => e.message, 'message', notANoiseFile)));
    }
  });

  test('broken noises are skipped with a reason', () {
    final r = parseImport(jsonEncode({
      'app': 'pshhhhh',
      'version': 1,
      'noises': [
        {'name': 'A', 'algorithm': 'random'},
        {'name': 'B', 'algorithm': 'purple'},
        {'name': 'C', 'algorithm': 'perlin'},
        {'name': 'D', 'algorithm': 'velvet'},
      ],
    }));
    expect(r.noises.map((e) => e.$1), ['A', 'C', 'D']);
    expect(r.skipped.single, contains('unknown algorithm'));
    expect(parseImport('{"app":"pshhhhh","version":1,"noises":[{"algorithm":"blue"}]}').skipped.single, contains('no name'));
  });

  test('out-of-range numbers are clamped', () {
    final r = parseImport(jsonEncode({
      'app': 'pshhhhh',
      'version': 1,
      'noises': [
        {'name': 'Loud', 'algorithm': 'gaussian', 'centerHz': 50000, 'levels': [1.5, 1, 1, 1, 1, 1, 1, 1]},
      ],
    }));
    final s = r.noises.single.$2;
    expect(s.centerHz, 20000);
    expect(s.levels.first, 1.0);
  });
}
