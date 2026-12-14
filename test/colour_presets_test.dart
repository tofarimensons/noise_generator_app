import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/bands.dart';
import 'package:pshhhhh/noise/colour_presets.dart';
import 'package:pshhhhh/noise/synth.dart';

import 'spectrum.dart';

void main() {
  const fs = 48000, n = 1 << 18;
  final presets = colourPresets();

  test('the six colours, in order', () {
    expect(presets.keys, ['White', 'Pink', 'Brown', 'Blue', 'Violet', 'Grey']);
    for (final s in presets.values) {
      expect(s.windowOct, 10);
      expect(s.levels.reduce(max), closeTo(1, 1e-12));
    }
  });

  for (final e in presets.entries) {
    test('${e.key} follows its slope at the band centres', () {
      final sp = Spectrum(synthesize(e.value, sampleRate: fs, n: n, seed: 3), fs);
      final w = NoiseWindow.forSettings(e.value, nyquist: fs / 2);
      // Measure the middle half of each band, away from the blends.
      double measured(int i) {
        final q = pow(w.edges[i + 1] / w.edges[i], 0.25);
        return sp.densityDb(w.edges[i] * q, w.edges[i + 1] / q);
      }

      final m0 = measured(0), ideal0 = idealColourDb(e.key, w.bandCenter(0));
      for (var i = 1; i < 8; i++) {
        final got = measured(i) - m0;
        final want = idealColourDb(e.key, w.bandCenter(i)) - ideal0;
        expect(got, closeTo(want, 2), reason: 'band ${i + 1}');
      }
    });
  }
}
