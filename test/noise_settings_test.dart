import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/algorithm.dart';
import 'package:pshhhhh/noise/noise_settings.dart';

void main() {
  test('defaults', () {
    final s = NoiseSettings();
    expect(s.algorithm, NoiseAlgorithm.random);
    expect(s.centerHz, closeTo(632, 1));
    expect(s.windowOct, 10);
    expect(s.levels, List.filled(8, 1.0));
    expect(s.multi, isFalse);
  });

  test('survives JSON and compares by value', () {
    final s = NoiseSettings(
      algorithm: NoiseAlgorithm.perlin,
      centerHz: 200,
      windowOct: 3,
      levels: [1, 0.5, 0, 1, 1, 0.3, 1, 1],
      multi: true,
    );
    expect(NoiseSettings.fromJson(s.toJson()), s);
    expect(NoiseSettings.fromJson(s.toJson()).hashCode, s.hashCode);
    expect(s.withLevel(1, 0.6), isNot(s));
    expect(s.copyWith(multi: false), isNot(s));
  });

  test('clamps out-of-range values', () {
    final s = NoiseSettings.fromJson({
      'algorithm': 'blue',
      'centerHz': 50000,
      'windowOct': 0.1,
      'levels': [1.5, -1, 0.5],
    });
    expect(s.centerHz, 20000);
    expect(s.windowOct, 0.5);
    expect(s.levels, [1.0, 0.0, 0.5, 1, 1, 1, 1, 1]);
  });

  test('missing multi means off', () {
    expect(NoiseSettings.fromJson({'algorithm': 'velvet'}).multi, isFalse);
  });

  test('unknown algorithm is rejected', () {
    expect(() => NoiseSettings.fromJson({'algorithm': 'purple'}), throwsFormatException);
  });

  test('ids are stable', () {
    expect(NoiseAlgorithm.values.map((a) => a.id), ['random', 'gaussian', 'perlin', 'value', 'blue', 'velvet']);
    expect(NoiseAlgorithm.fromId('perlin'), NoiseAlgorithm.perlin);
  });
}
