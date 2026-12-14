import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/algorithm.dart';
import 'package:pshhhhh/noise/generators.dart';

void main() {
  const n = 1 << 14, fs = 48000;

  test('true random uses the given entropy source', () {
    var asked = 0;
    Uint8List fake(int count) {
      asked = count;
      return Uint8List(count)..fillRange(0, count, 0xFF);
    }

    final x = generate(NoiseAlgorithm.random, n: n, sampleRate: fs, centerHz: 632, seed: 1, entropy: fake);
    expect(asked, n * 4);
    expect(x.every((v) => v > 0.999 && v < 1), isTrue);
  });

  test('true random spreads over [-1, 1) with the OS source or the fallback', () {
    for (final source in [osEntropy, secureRandomEntropy]) {
      final x = trueRandom(n, source);
      expect(x.reduce((a, b) => a < b ? a : b), lessThan(-0.99));
      expect(x.reduce((a, b) => a > b ? a : b), greaterThan(0.99));
      final mean = x.reduce((a, b) => a + b) / n;
      expect(mean.abs(), lessThan(0.03));
    }
  });

  test('gaussian is reproducible per seed', () {
    expect(gaussian(64, 5), gaussian(64, 5));
    expect(gaussian(64, 5), isNot(gaussian(64, 6)));
    final x = gaussian(n, 1);
    final variance = x.map((v) => v * v).reduce((a, b) => a + b) / n;
    expect(variance, closeTo(1, 0.05));
  });

  for (final gradient in [true, false]) {
    test('${gradient ? 'perlin' : 'value'} lattice wraps around the loop', () {
      final k = latticeCount(n, fs, 200);
      final x = lattice(n, k, 3, gradient: gradient);
      // Sample n would equal sample 0: the step from the last sample to the
      // first is as small as any other step.
      var maxStep = 0.0;
      for (var i = 1; i < n; i++) {
        maxStep = (x[i] - x[i - 1]).abs() > maxStep ? (x[i] - x[i - 1]).abs() : maxStep;
      }
      expect((x[0] - x[n - 1]).abs(), lessThanOrEqualTo(maxStep));
      expect(x.any((v) => v != 0), isTrue);
    });
  }

  test('lattice count follows the centre frequency', () {
    expect(latticeCount(48000, 48000, 200), 200);
    expect(latticeCount(100, 48000, 20), 1);
  });

  test('velvet has about 2000 impulses per second', () {
    final x = velvet(fs * 2, fs, 1);
    final impulses = x.where((v) => v != 0).length;
    expect(impulses, closeTo(4000, 2));
    expect(x.every((v) => v == 0 || v.abs() == 1), isTrue);
  });
}
