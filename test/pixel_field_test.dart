import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/algorithm.dart';
import 'package:pshhhhh/noise/noise_settings.dart';
import 'package:pshhhhh/noise/synth.dart';
import 'package:pshhhhh/ui/pixel_field.dart';

Int16List loop(NoiseAlgorithm a, int seed) =>
    synthesize(NoiseSettings(algorithm: a), sampleRate: 48000, n: 1 << 16, seed: seed);

double neighbourCorrelation(PixelField f) {
  var sxy = 0.0, sxx = 0.0;
  final v = f.values;
  final mean = v.reduce((a, b) => a + b) / v.length;
  for (var y = 0; y < f.height; y++) {
    for (var x = 0; x + 1 < f.width; x++) {
      final a = v[y * f.width + x] - mean, b = v[y * f.width + x + 1] - mean;
      sxy += a * b;
      sxx += a * a;
    }
  }
  return sxy / sxx;
}

void main() {
  test('grid is coarse', () {
    expect(PixelField.gridFor(400, 700), (133, 233));
    expect(PixelField.gridFor(1200, 800).$1, 160);
  });

  test('a step changes some of the pixels and stays in range', () {
    final f = PixelField(120, 200, seed: 1)..setPools([loop(NoiseAlgorithm.random, 1)]);
    final before = Float32List.fromList(f.values);
    f.step();
    var changed = 0;
    for (var i = 0; i < f.values.length; i++) {
      if (f.values[i] != before[i]) changed++;
      expect(f.values[i], inInclusiveRange(0, 1));
    }
    expect(changed / f.values.length, inInclusiveRange(0.10, 0.40));
  });

  test('nothing happens before there is noise', () {
    final f = PixelField(10, 10)..step();
    expect(f.values.every((v) => v == 0), isTrue);
  });

  test('Perlin looks smoother than True random', () {
    PixelField field(NoiseAlgorithm a) {
      final f = PixelField(120, 200, seed: 2)..setPools([loop(a, 3)]);
      for (var i = 0; i < 30; i++) {
        f.step();
      }
      return f;
    }

    expect(neighbourCorrelation(field(NoiseAlgorithm.perlin)), greaterThan(neighbourCorrelation(field(NoiseAlgorithm.random)) + 0.3));
  });

  test('Multi takes bands from both channels', () {
    final l = Int16List(4096)..fillRange(0, 4096, 3000);
    final r = Int16List(4096)..fillRange(0, 4096, -3000);
    final f = PixelField(16, 16, seed: 4)..setPools([l, r]);
    // The first fill comes from the left loop (0.7 everywhere); the next
    // band comes from the right one and pulls its rows down towards 0.3.
    f.step();
    final hasHigh = f.values.any((v) => v > 0.65), hasLow = f.values.any((v) => v < 0.5);
    expect(hasHigh && hasLow, isTrue);
  });

  test('rgba export', () {
    final f = PixelField(2, 1)..values.setAll(0, [0, 1]);
    expect(f.toRgba(), [0, 0, 0, 255, 255, 255, 255, 255]);
  });
}
