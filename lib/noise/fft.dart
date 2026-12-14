import 'dart:math';
import 'dart:typed_data';

/// Complex FFT of any length whose only prime factors are 2, 3 and 5.
/// Stockham auto-sort (no bit reversal), radix 4/2 butterflies plus generic
/// radix 3/5 ones. Plans are cached per length, so tables are built once per
/// isolate.
class Fft {
  final int n;
  final List<int> _factors;
  final Float64List _cos;
  final Float64List _sin;
  final Float64List _wRe;
  final Float64List _wIm;

  static final _plans = <int, Fft>{};

  /// The cached plan for length [n].
  factory Fft(int n) => _plans.putIfAbsent(n, () => Fft._(n));

  Fft._(this.n)
      : _factors = factorize(n),
        _cos = Float64List(n),
        _sin = Float64List(n),
        _wRe = Float64List(n),
        _wIm = Float64List(n) {
    for (var t = 0; t < n; t++) {
      final a = -2 * pi * t / n;
      _cos[t] = cos(a);
      _sin[t] = sin(a);
    }
  }

  /// Factors of [n] in the order they are used: 4s first, then 2, 3, 5.
  /// Throws [ArgumentError] when [n] has another prime factor.
  static List<int> factorize(int n) {
    if (n < 1) throw ArgumentError.value(n, 'n', 'must be positive');
    final f = <int>[];
    var m = n;
    while (m % 4 == 0) {
      f.add(4);
      m ~/= 4;
    }
    for (final p in const [2, 3, 5]) {
      while (m % p == 0) {
        f.add(p);
        m ~/= p;
      }
    }
    if (m != 1) throw ArgumentError.value(n, 'n', 'only factors 2, 3 and 5 are supported');
    return f;
  }

  /// Forward transform (e^-iωt) of [re] + i·[im], in place.
  void forward(Float64List re, Float64List im) => _run(re, im);

  /// Inverse transform including the 1/n scale, in place.
  void inverse(Float64List re, Float64List im) {
    for (var i = 0; i < n; i++) {
      im[i] = -im[i];
    }
    _run(re, im);
    final s = 1 / n;
    for (var i = 0; i < n; i++) {
      re[i] *= s;
      im[i] *= -s;
    }
  }

  void _run(Float64List re, Float64List im) {
    var xr = re, xi = im, yr = _wRe, yi = _wIm;
    var len = n; // length of the sub-transforms at this pass
    var s = 1; // stride
    for (final r in _factors) {
      final m = len ~/ r;
      switch (r) {
        case 4:
          _radix4(xr, xi, yr, yi, m, s);
        case 2:
          _radix2(xr, xi, yr, yi, m, s);
        default:
          _radixN(r, xr, xi, yr, yi, m, s);
      }
      final tr = xr, ti = xi;
      xr = yr;
      xi = yi;
      yr = tr;
      yi = ti;
      len = m;
      s *= r;
    }
    if (!identical(xr, re)) {
      re.setAll(0, xr);
      im.setAll(0, xi);
    }
  }

  void _radix2(Float64List xr, Float64List xi, Float64List yr, Float64List yi, int m, int s) {
    for (var p = 0; p < m; p++) {
      final w = p * s;
      final wr = _cos[w], wi = _sin[w];
      for (var q = 0; q < s; q++) {
        final a = q + s * p, b = a + s * m;
        final ar = xr[a], ai = xi[a], br = xr[b], bi = xi[b];
        final o = q + s * 2 * p;
        yr[o] = ar + br;
        yi[o] = ai + bi;
        final dr = ar - br, di = ai - bi;
        yr[o + s] = dr * wr - di * wi;
        yi[o + s] = dr * wi + di * wr;
      }
    }
  }

  void _radix4(Float64List xr, Float64List xi, Float64List yr, Float64List yi, int m, int s) {
    final sm = s * m;
    for (var p = 0; p < m; p++) {
      final w1 = p * s, w2 = 2 * w1, w3 = 3 * w1;
      final c1 = _cos[w1], s1 = _sin[w1], c2 = _cos[w2], s2 = _sin[w2], c3 = _cos[w3], s3 = _sin[w3];
      for (var q = 0; q < s; q++) {
        final i0 = q + s * p, i1 = i0 + sm, i2 = i1 + sm, i3 = i2 + sm;
        final a0r = xr[i0], a0i = xi[i0], a1r = xr[i1], a1i = xi[i1];
        final a2r = xr[i2], a2i = xi[i2], a3r = xr[i3], a3i = xi[i3];
        final t0r = a0r + a2r, t0i = a0i + a2i;
        final t1r = a0r - a2r, t1i = a0i - a2i;
        final t2r = a1r + a3r, t2i = a1i + a3i;
        // t3 = -i·(a1 - a3)
        final t3r = a1i - a3i, t3i = a3r - a1r;
        final o = q + s * 4 * p;
        yr[o] = t0r + t2r;
        yi[o] = t0i + t2i;
        var ur = t1r + t3r, ui = t1i + t3i;
        yr[o + s] = ur * c1 - ui * s1;
        yi[o + s] = ur * s1 + ui * c1;
        ur = t0r - t2r;
        ui = t0i - t2i;
        yr[o + 2 * s] = ur * c2 - ui * s2;
        yi[o + 2 * s] = ur * s2 + ui * c2;
        ur = t1r - t3r;
        ui = t1i - t3i;
        yr[o + 3 * s] = ur * c3 - ui * s3;
        yi[o + 3 * s] = ur * s3 + ui * c3;
      }
    }
  }

  void _radixN(int r, Float64List xr, Float64List xi, Float64List yr, Float64List yi, int m, int s) {
    final rc = Float64List(r), rs = Float64List(r);
    for (var t = 0; t < r; t++) {
      rc[t] = cos(-2 * pi * t / r);
      rs[t] = sin(-2 * pi * t / r);
    }
    final ar = Float64List(r), ai = Float64List(r);
    for (var p = 0; p < m; p++) {
      for (var q = 0; q < s; q++) {
        for (var j = 0; j < r; j++) {
          final idx = q + s * (p + j * m);
          ar[j] = xr[idx];
          ai[j] = xi[idx];
        }
        for (var k = 0; k < r; k++) {
          var sr = 0.0, si = 0.0;
          for (var j = 0; j < r; j++) {
            final t = (j * k) % r;
            sr += ar[j] * rc[t] - ai[j] * rs[t];
            si += ar[j] * rs[t] + ai[j] * rc[t];
          }
          final w = p * k * s;
          final wr = _cos[w], wi = _sin[w];
          final o = q + s * (r * p + k);
          yr[o] = sr * wr - si * wi;
          yi[o] = sr * wi + si * wr;
        }
      }
    }
  }
}

/// FFT of a real signal of even length [n], done as a complex FFT of n/2.
/// The spectrum has bins 0…n/2.
class RealFft {
  final int n;
  final Fft _half;
  final Float64List _cos;
  final Float64List _sin;

  static final _plans = <int, RealFft>{};

  factory RealFft(int n) => _plans.putIfAbsent(n, () => RealFft._(n));

  RealFft._(this.n)
      : _half = Fft(n ~/ 2),
        _cos = Float64List(n ~/ 2 + 1),
        _sin = Float64List(n ~/ 2 + 1) {
    if (n.isOdd) throw ArgumentError.value(n, 'n', 'must be even');
    for (var k = 0; k <= n ~/ 2; k++) {
      _cos[k] = cos(-2 * pi * k / n);
      _sin[k] = sin(-2 * pi * k / n);
    }
  }

  /// Spectrum of [x] as (re, im), each of length n/2 + 1.
  (Float64List, Float64List) forward(Float64List x) {
    final m = n ~/ 2;
    final zr = Float64List(m), zi = Float64List(m);
    for (var k = 0; k < m; k++) {
      zr[k] = x[2 * k];
      zi[k] = x[2 * k + 1];
    }
    _half.forward(zr, zi);
    final re = Float64List(m + 1), im = Float64List(m + 1);
    for (var k = 0; k <= m; k++) {
      final a = k % m, b = (m - k) % m;
      // Fe = (Z[k] + conj Z[m-k]) / 2 ; Fo = (Z[k] - conj Z[m-k]) / 2i
      final fer = (zr[a] + zr[b]) / 2, fei = (zi[a] - zi[b]) / 2;
      final for_ = (zi[a] + zi[b]) / 2, foi = -(zr[a] - zr[b]) / 2;
      final wr = _cos[k], wi = _sin[k];
      re[k] = fer + for_ * wr - foi * wi;
      im[k] = fei + for_ * wi + foi * wr;
    }
    return (re, im);
  }

  /// Real signal of length n from a spectrum given by [forward].
  Float64List inverse(Float64List re, Float64List im) {
    final m = n ~/ 2;
    final zr = Float64List(m), zi = Float64List(m);
    for (var k = 0; k < m; k++) {
      final b = m - k;
      // Fe = (X[k] + conj X[m-k]) / 2 ; Fo = (X[k] - conj X[m-k]) · conj(W^k) / 2
      final fer = (re[k] + re[b]) / 2, fei = (im[k] - im[b]) / 2;
      final dr = (re[k] - re[b]) / 2, di = (im[k] + im[b]) / 2;
      final wr = _cos[k], wi = -_sin[k];
      final for_ = dr * wr - di * wi, foi = dr * wi + di * wr;
      // Z = Fe + i·Fo
      zr[k] = fer - foi;
      zi[k] = fei + for_;
    }
    _half.inverse(zr, zi);
    final x = Float64List(n);
    for (var k = 0; k < m; k++) {
      x[2 * k] = zr[k];
      x[2 * k + 1] = zi[k];
    }
    return x;
  }
}
