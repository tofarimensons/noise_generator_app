import 'dart:math';

import 'noise_settings.dart';

/// Default Nyquist frequency, before the output rate is known.
const defaultNyquist = 24000.0;

/// The part of the spectrum a noise plays in, and its 8 bands.
class NoiseWindow {
  final double lo;
  final double hi;

  /// The 9 band edges from [lo] to [hi], evenly spaced on a log scale.
  final List<double> edges;

  NoiseWindow._(this.lo, this.hi)
      : edges = List.unmodifiable([
          for (var k = 0; k <= NoiseSettings.bandCount; k++) lo * pow(hi / lo, k / NoiseSettings.bandCount),
        ]);

  /// Window of [centerHz] ± [windowOct]/2 octaves, clipped to 20 Hz and to
  /// [nyquist].
  factory NoiseWindow.of(double centerHz, double windowOct, {double nyquist = defaultNyquist}) {
    final half = pow(2, windowOct / 2).toDouble();
    final lo = max(NoiseSettings.minCenterHz, centerHz / half);
    var hi = min(nyquist, centerHz * half);
    if (hi <= lo * 1.01) hi = lo * 1.01;
    return NoiseWindow._(lo, hi);
  }

  factory NoiseWindow.forSettings(NoiseSettings s, {double nyquist = defaultNyquist}) =>
      NoiseWindow.of(s.centerHz, s.windowOct, nyquist: nyquist);

  /// Geometric centre of band [i] (0-based).
  double bandCenter(int i) => sqrt(edges[i] * edges[i + 1]);
}

/// Frequency at position [t] (0–1) on the log frequency slider, 20 Hz–20 kHz.
double hzFromSlider(double t) => NoiseSettings.minCenterHz * pow(1000, t.clamp(0.0, 1.0));

/// Position (0–1) of [hz] on the log frequency slider.
double sliderFromHz(double hz) => (log(hz / NoiseSettings.minCenterHz) / log(1000)).clamp(0.0, 1.0);

/// Slider distance of the narrowest window.
final double minWindowSpan = NoiseSettings.minWindowOct * log(2) / log(1000);

/// Positions (0–1) of the low and high thumbs of the frequency window slider.
(double, double) windowToSlider(NoiseSettings s) {
  final half = pow(2, s.windowOct / 2);
  return (sliderFromHz(s.centerHz / half), sliderFromHz(s.centerHz * half));
}

/// [s] with the window between thumbs at [a] and [b], kept at least
/// [minWindowSpan] apart by moving whichever thumb moved.
NoiseSettings windowFromSlider(NoiseSettings s, double a, double b) {
  var (lo, hi) = (a.clamp(0.0, 1.0), b.clamp(0.0, 1.0));
  if (hi - lo < minWindowSpan) {
    final (oldLo, _) = windowToSlider(s);
    if ((lo - oldLo).abs() > 1e-9) {
      lo = max(0.0, hi - minWindowSpan);
      hi = lo + minWindowSpan;
    } else {
      hi = min(1.0, lo + minWindowSpan);
      lo = hi - minWindowSpan;
    }
  }
  final loHz = hzFromSlider(lo), hiHz = hzFromSlider(hi);
  return s.copyWith(centerHz: sqrt(loHz * hiHz), windowOct: log(hiHz / loHz) / ln2);
}
