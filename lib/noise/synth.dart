import 'dart:math';
import 'dart:typed_data';

import 'algorithm.dart';
import 'bands.dart';
import 'fft.dart';
import 'generators.dart';
import 'noise_settings.dart';

/// Loop length of the left (and mono) channel: ≈21.8 s at 48 kHz.
const loopLengthLeft = 1 << 20;

/// Loop length of the right channel in Multi: 6.25% shorter, so the pair only
/// lines up again after lcm(left, right) = 15·2^20 samples (≈5.5 min).
const loopLengthRight = 15 << 16;

/// Target loudness before the band cuts.
const targetRmsDb = -18.0;

/// Peak the soft clipper never exceeds (−1 dBFS).
const ceiling = 0.8912509381337456;

const _knee = 0.7;
const _skirtOct = 0.5;
const _blendBands = 1 / 8;

/// One loop of noise for [settings]: [n] samples at [sampleRate], exactly
/// periodic, normalised to [targetRmsDb] before the band cuts and soft-clipped
/// below [ceiling].
Int16List synthesize(
  NoiseSettings settings, {
  required int sampleRate,
  required int n,
  required int seed,
  EntropySource entropy = osEntropy,
}) {
  final source = generate(
    settings.algorithm,
    n: n,
    sampleRate: sampleRate,
    centerHz: settings.centerHz,
    seed: seed,
    entropy: entropy,
  );
  final fft = RealFft(n);
  final (re, im) = fft.forward(source);
  final w = NoiseWindow.forSettings(settings, nyquist: sampleRate / 2);
  final shape = SpectralShape(settings, w);
  final half = n ~/ 2;
  final binHz = sampleRate / n;

  // Tilt and window, then measure the loudness (Parseval).
  var energy = 0.0;
  for (var k = 0; k <= half; k++) {
    final f = k * binHz;
    final g = f < NoiseSettings.minCenterHz ? 0.0 : shape.tilt(f) * shape.window(f);
    re[k] *= g;
    im[k] *= g;
    energy += (re[k] * re[k] + im[k] * im[k]) * (k == 0 || k == half ? 1 : 2);
  }
  final rms = sqrt(energy) / n;
  if (rms == 0) return Int16List(n);
  final scale = pow(10, targetRmsDb / 20) / rms;

  // Band cuts on top, so cutting lowers the level like an equaliser.
  for (var k = 0; k <= half; k++) {
    final g = scale * shape.bandGain(k * binHz);
    re[k] *= g;
    im[k] *= g;
  }

  final x = fft.inverse(re, im);
  final out = Int16List(n);
  for (var i = 0; i < n; i++) {
    out[i] = (softClip(x[i]) * 32767).round();
  }
  return out;
}

/// Leaves samples below the knee alone and bends larger ones smoothly so they
/// never reach [ceiling].
double softClip(double x) {
  final a = x.abs();
  if (a <= _knee) return x;
  final y = _knee + (ceiling - _knee) * _tanh((a - _knee) / (ceiling - _knee));
  return x < 0 ? -y : y;
}

double _tanh(double x) {
  final e = exp(-2 * x);
  return (1 - e) / (1 + e);
}

/// The magnitude curves applied to the spectrum.
class SpectralShape {
  final NoiseSettings settings;
  final NoiseWindow w;
  final List<double> _gains;
  final double _logLo;
  final double _logSpan;

  SpectralShape(this.settings, this.w)
      : _gains = [for (final l in settings.levels) l * l * l],
        _logLo = log(w.lo) / ln2,
        _logSpan = log(w.hi / w.lo) / ln2;

  /// Spectral tilt of the algorithm: +3 dB/octave for Blue, flat otherwise.
  double tilt(double f) => settings.algorithm == NoiseAlgorithm.blue ? sqrt(f / 1000) : 1;

  /// 1 inside the window, falling to 0 over a half-octave raised cosine.
  double window(double f) {
    if (f >= w.lo && f <= w.hi) return 1;
    final d = f < w.lo ? log(w.lo / f) / ln2 : log(f / w.hi) / ln2;
    if (d >= _skirtOct) return 0;
    return 0.5 * (1 + cos(pi * d / _skirtOct));
  }

  /// Gain of the 8 band cuts at [f] (a level of l gives l³). Where two
  /// neighbouring bands differ, the louder one ramps up over its first 1/8 of
  /// a band, so the quieter band keeps its own gain right up to the edge.
  double bandGain(double f) {
    const bands = NoiseSettings.bandCount;
    final u = (log(f) / ln2 - _logLo) / _logSpan * bands;
    if (u <= 0 || u.isNaN) return _gains.first;
    if (u >= bands) return _gains.last;
    final i = u.floor();
    final g = _gains[i];
    final into = u - i; // 0…1 through band i
    if (i > 0 && _gains[i - 1] < g && into < _blendBands) {
      return _ramp(_gains[i - 1], g, into / _blendBands);
    }
    if (i < bands - 1 && _gains[i + 1] < g && into > 1 - _blendBands) {
      return _ramp(_gains[i + 1], g, (1 - into) / _blendBands);
    }
    return g;
  }

  static double _ramp(double from, double to, double t) => from + (to - from) * (0.5 - 0.5 * cos(pi * t));
}
