import 'dart:math';

import 'noise_settings.dart';

/// Default Nyquist frequency used for labels before the output rate is known.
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

  /// "63–125 Hz", "8–16 kHz" or "500 Hz – 2 kHz" for band [i] (0-based).
  String bandLabel(int i) => rangeLabel(edges[i], edges[i + 1]);

  /// Two short lines for narrow slider columns: "63–125" / "Hz",
  /// "8–16" / "kHz", or "636–1.5k" / "Hz" when the units differ.
  String bandLabelShort(int i) {
    final a = edges[i], b = edges[i + 1];
    if ((a < 1000) == (b < 1000)) return '${_number(a)}–${_number(b)}\n${a < 1000 ? 'Hz' : 'kHz'}';
    return '${_number(a)}–${_number(b)}k\nHz';
  }

  String get label => rangeLabel(lo, hi);
}

/// Centre frequency for a position [t] (0–1) on the log frequency slider.
double hzFromSlider(double t) => NoiseSettings.minCenterHz * pow(1000, t.clamp(0.0, 1.0));

/// Position (0–1) of [hz] on the log frequency slider.
double sliderFromHz(double hz) => (log(hz / NoiseSettings.minCenterHz) / log(1000)).clamp(0.0, 1.0);

/// The number part of [hz]: "707" below 1 kHz, "1.4", "16" in kHz above.
String _number(double hz) {
  if (hz < 1000) return '${hz.round()}';
  final k = hz / 1000;
  final s = k >= 10 ? '${k.round()}' : k.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

/// "707 Hz" or "1.4 kHz".
String formatHz(double hz) => '${_number(hz)} ${hz < 1000 ? 'Hz' : 'kHz'}';

/// "63–125 Hz", "8–16 kHz" or "500 Hz – 2 kHz".
String rangeLabel(double lo, double hi) {
  final sameUnit = (lo < 1000) == (hi < 1000);
  return sameUnit ? '${_number(lo)}–${formatHz(hi)}' : '${formatHz(lo)} – ${formatHz(hi)}';
}
