import 'dart:math';
import 'dart:typed_data';

import 'package:pshhhhh/noise/fft.dart';

/// Power spectrum helper for tests.
class Spectrum {
  final int n;
  final int sampleRate;
  final Float64List power;

  Spectrum(Int16List x, this.sampleRate)
      : n = x.length,
        power = _power(x);

  static Float64List _power(Int16List x) {
    final (re, im) = RealFft(x.length).forward(Float64List.fromList([for (final v in x) v / 32767]));
    return Float64List.fromList([for (var k = 0; k < re.length; k++) re[k] * re[k] + im[k] * im[k]]);
  }

  /// Total power in [lo, hi) Hz.
  double energy(double lo, double hi) {
    var e = 0.0;
    for (var k = (lo * n / sampleRate).ceil(); k < hi * n / sampleRate && k < power.length; k++) {
      e += power[k];
    }
    return e;
  }

  /// Mean power per bin in [lo, hi) Hz, in dB.
  double densityDb(double lo, double hi) {
    var e = 0.0, c = 0;
    for (var k = (lo * n / sampleRate).ceil(); k < hi * n / sampleRate && k < power.length; k++) {
      e += power[k];
      c++;
    }
    return 10 * log(e / c) / ln10;
  }
}

double rmsDb(Int16List x) {
  var s = 0.0;
  for (final v in x) {
    s += (v / 32767) * (v / 32767);
  }
  return 10 * log(s / x.length) / ln10;
}

double db(double ratio) => 10 * log(ratio) / ln10;
