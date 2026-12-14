import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/algorithm.dart';
import 'package:pshhhhh/noise/bands.dart';
import 'package:pshhhhh/noise/noise_settings.dart';
import 'package:pshhhhh/noise/synth.dart';

import 'spectrum.dart';

const fs = 48000;

void main() {
  for (final n in [1 << 16, 15 << 12]) {
    group('n=$n', () {
      Spectrum spectrumOf(NoiseSettings s, {int seed = 1}) =>
          Spectrum(synthesize(s, sampleRate: fs, n: n, seed: seed), fs);

      /// Mean density per octave from 100 Hz to 12.8 kHz, relative to the first.
      List<double> octaves(Spectrum sp) {
        final d = [for (var f = 100.0; f < 12800; f *= 2) sp.densityDb(f, f * 2)];
        return [for (final v in d) v - d.first];
      }

      for (final a in [NoiseAlgorithm.random, NoiseAlgorithm.gaussian]) {
        test('${a.label} is flat', () {
          for (final o in octaves(spectrumOf(NoiseSettings(algorithm: a)))) {
            expect(o, closeTo(0, 2));
          }
        });
      }

      test('Blue rises 3 dB per octave', () {
        final o = octaves(spectrumOf(NoiseSettings(algorithm: NoiseAlgorithm.blue)));
        for (var i = 0; i < o.length; i++) {
          expect(o[i], closeTo(3.0 * i, 2));
        }
      });

      test('Perlin follows the frequency slider', () {
        double ratio(NoiseAlgorithm a) {
          final sp = spectrumOf(NoiseSettings(algorithm: a, centerHz: 200));
          return db(sp.energy(20, 400) / sp.energy(3200, 6400));
        }

        expect(ratio(NoiseAlgorithm.perlin) - ratio(NoiseAlgorithm.random), greaterThanOrEqualTo(10));
      });

      test('narrow window keeps its range and cuts an octave outside', () {
        final sp = spectrumOf(NoiseSettings(algorithm: NoiseAlgorithm.gaussian, centerHz: 1000, windowOct: 1));
        final inside = sp.densityDb(720, 1400);
        expect(inside - sp.densityDb(100, 353), greaterThanOrEqualTo(24));
        expect(inside - sp.densityDb(2828, 8000), greaterThanOrEqualTo(24));
      });

      test('nothing below 20 Hz', () {
        final sp = spectrumOf(NoiseSettings(algorithm: NoiseAlgorithm.gaussian, centerHz: 20, windowOct: 4));
        expect(sp.energy(0, 19.9), lessThan(sp.energy(20, 80) * 1e-6));
      });

      test('cutting band 3 removes it and leaves the others', () {
        final base = NoiseSettings(algorithm: NoiseAlgorithm.gaussian);
        final cut = base.withLevel(2, 0);
        final a = spectrumOf(base), b = spectrumOf(cut);
        final e = NoiseWindow.forSettings(base, nyquist: fs / 2).edges;
        expect(db(a.energy(e[2], e[3]) / b.energy(e[2], e[3])), greaterThanOrEqualTo(48));
        for (final i in [0, 1, 3, 4, 5, 6, 7]) {
          // Leave out 1/8 of a band next to band 3's edges.
          var lo = e[i], hi = e[i + 1];
          final eighth = pow(hi / lo, 1 / 8);
          if (i == 1) hi /= eighth;
          if (i == 3) lo *= eighth;
          expect(db(a.energy(lo, hi) / b.energy(lo, hi)).abs(), lessThan(1), reason: 'band ${i + 1}');
        }
      });

      test('changing algorithm keeps loudness', () {
        final a = synthesize(NoiseSettings(algorithm: NoiseAlgorithm.random), sampleRate: fs, n: n, seed: 1);
        final b = synthesize(NoiseSettings(algorithm: NoiseAlgorithm.perlin), sampleRate: fs, n: n, seed: 1);
        expect(rmsDb(a), closeTo(-18, 0.5));
        expect(rmsDb(b) - rmsDb(a), closeTo(0, 1));
      });

      test('cutting bands lowers the level', () {
        final base = NoiseSettings(algorithm: NoiseAlgorithm.gaussian);
        final cut = base.copyWith(levels: [1, 1, 1, 1, 0, 0, 0, 0]);
        expect(rmsDb(synthesize(cut, sampleRate: fs, n: n, seed: 1)),
            lessThan(rmsDb(synthesize(base, sampleRate: fs, n: n, seed: 1)) - 1));
      });

      test('never clips and has no seam', () {
        for (final a in NoiseAlgorithm.values) {
          for (final s in [
            NoiseSettings(algorithm: a),
            NoiseSettings(algorithm: a, centerHz: 60, windowOct: 0.5),
            NoiseSettings(algorithm: a, centerHz: 15000, windowOct: 1, levels: [1, 0, 1, 0, 1, 0, 1, 0]),
          ]) {
            final x = synthesize(s, sampleRate: fs, n: n, seed: 2);
            var maxAbs = 0, maxStep = 0;
            for (var i = 0; i < n; i++) {
              maxAbs = max(maxAbs, x[i].abs());
              if (i > 0) maxStep = max(maxStep, (x[i] - x[i - 1]).abs());
            }
            expect(maxAbs, lessThan(32767), reason: '$s');
            expect((x[0] - x[n - 1]).abs(), lessThanOrEqualTo(maxStep), reason: '$s');
          }
        }
      });
    });
  }
}
