import 'dart:math';

import 'algorithm.dart';
import 'bands.dart';
import 'noise_settings.dart';

/// Slope of a noise colour in dB per octave, as a function of frequency.
typedef ColourCurve = double Function(double hz);

/// A-weighting in dB (IEC 61672).
double aWeightingDb(double f) {
  final f2 = f * f;
  const c1 = 20.598997 * 20.598997, c2 = 107.65265 * 107.65265, c3 = 737.86223 * 737.86223, c4 = 12194.217 * 12194.217;
  final ra = c4 * f2 * f2 / ((f2 + c1) * sqrt((f2 + c2) * (f2 + c3)) * (f2 + c4));
  return 20 * log(ra) / ln10 + 2.0;
}

/// Most a Grey band may be boosted over the quietest one.
const greyMaxBoostDb = 20.0;

/// Target level of each colour at [hz], in dB relative to 1 kHz, before the
/// algorithm's own tilt.
double _slopeDb(double dbPerOct, double hz) => dbPerOct * log(hz / 1000) / ln2;

/// Band levels that make the band centres of [window] follow [targetDb], with
/// the loudest band at 100%. Levels map to gain as level³, so dB → 10^(dB/60).
List<double> levelsFor(NoiseWindow window, double Function(double hz) targetDb) {
  final db = [for (var i = 0; i < NoiseSettings.bandCount; i++) targetDb(window.bandCenter(i))];
  final top = db.reduce(max);
  return [for (final d in db) pow(10, (d - top) / 60).toDouble()];
}

/// The classic noise colours, as the saved noises the app starts with.
Map<String, NoiseSettings> colourPresets() {
  final w = NoiseWindow.of(NoiseSettings.defaultCenterHz, NoiseSettings.maxWindowOct);
  NoiseSettings make(NoiseAlgorithm a, double Function(double hz) db) =>
      NoiseSettings(algorithm: a, levels: levelsFor(w, db));

  final greyMin = [for (var i = 0; i < NoiseSettings.bandCount; i++) -aWeightingDb(w.bandCenter(i))].reduce(min);
  return {
    'White': NoiseSettings(),
    'Pink': make(NoiseAlgorithm.random, (f) => _slopeDb(-3, f)),
    'Brown': make(NoiseAlgorithm.random, (f) => _slopeDb(-6, f)),
    // The Blue algorithm already rises 3 dB per octave.
    'Blue': NoiseSettings(algorithm: NoiseAlgorithm.blue),
    'Violet': make(NoiseAlgorithm.blue, (f) => _slopeDb(3, f)),
    'Grey': make(NoiseAlgorithm.random, (f) => min(-aWeightingDb(f), greyMin + greyMaxBoostDb)),
  };
}

/// Ideal level of each colour at [hz] in dB (any offset), for tests.
double idealColourDb(String name, double hz) {
  final w = NoiseWindow.of(NoiseSettings.defaultCenterHz, NoiseSettings.maxWindowOct);
  final greyMin = [for (var i = 0; i < NoiseSettings.bandCount; i++) -aWeightingDb(w.bandCenter(i))].reduce(min);
  return switch (name) {
    'White' => 0,
    'Pink' => _slopeDb(-3, hz),
    'Brown' => _slopeDb(-6, hz),
    'Blue' => _slopeDb(3, hz),
    'Violet' => _slopeDb(6, hz),
    'Grey' => min(-aWeightingDb(hz), greyMin + greyMaxBoostDb),
    _ => throw ArgumentError(name),
  };
}
