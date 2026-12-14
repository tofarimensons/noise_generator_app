import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/fft.dart';

/// Naive DFT, for checking.
(Float64List, Float64List) dft(Float64List re, Float64List im) {
  final n = re.length;
  final or = Float64List(n), oi = Float64List(n);
  for (var k = 0; k < n; k++) {
    for (var t = 0; t < n; t++) {
      final a = -2 * pi * k * t / n;
      or[k] += re[t] * cos(a) - im[t] * sin(a);
      oi[k] += re[t] * sin(a) + im[t] * cos(a);
    }
  }
  return (or, oi);
}

Float64List randomList(int n, Random r) => Float64List.fromList([for (var i = 0; i < n; i++) r.nextDouble() * 2 - 1]);

void main() {
  final r = Random(1);

  for (final n in [1, 2, 3, 4, 5, 8, 12, 15, 16, 30, 60, 64, 120, 240, 15 * 16]) {
    test('complex FFT matches DFT for n=$n', () {
      final re = randomList(n, r), im = randomList(n, r);
      final (er, ei) = dft(re, im);
      Fft(n).forward(re, im);
      for (var k = 0; k < n; k++) {
        expect(re[k], closeTo(er[k], 1e-9));
        expect(im[k], closeTo(ei[k], 1e-9));
      }
    });
  }

  for (final n in [1 << 12, 15 << 8]) {
    test('forward then inverse recovers the input, n=$n', () {
      final re = randomList(n, r), im = randomList(n, r);
      final re0 = Float64List.fromList(re), im0 = Float64List.fromList(im);
      final f = Fft(n)..forward(re, im);
      f.inverse(re, im);
      for (var i = 0; i < n; i++) {
        expect(re[i], closeTo(re0[i], 1e-9));
        expect(im[i], closeTo(im0[i], 1e-9));
      }
    });

    test('real FFT matches complex FFT and round-trips, n=$n', () {
      final x = randomList(n, r);
      final re = Float64List.fromList(x), im = Float64List(n);
      Fft(n).forward(re, im);
      final (rr, ri) = RealFft(n).forward(x);
      for (var k = 0; k <= n ~/ 2; k++) {
        expect(rr[k], closeTo(re[k], 1e-8));
        expect(ri[k], closeTo(im[k], 1e-8));
      }
      final back = RealFft(n).inverse(rr, ri);
      for (var i = 0; i < n; i++) {
        expect(back[i], closeTo(x[i], 1e-9));
      }
    });
  }

  test('a pure sine lands in its bin', () {
    const n = 15 << 8, bin = 37;
    final x = Float64List.fromList([for (var t = 0; t < n; t++) sin(2 * pi * bin * t / n)]);
    final (re, im) = RealFft(n).forward(x);
    var peak = 0;
    for (var k = 0; k <= n ~/ 2; k++) {
      if (re[k] * re[k] + im[k] * im[k] > re[peak] * re[peak] + im[peak] * im[peak]) peak = k;
    }
    expect(peak, bin);
    expect(im[bin], closeTo(-n / 2, 1e-6));
  });

  test('lengths with other prime factors are rejected', () {
    expect(() => Fft(7 * 16), throwsArgumentError);
    expect(Fft.factorize(15 << 15), containsAll([3, 5, 4, 2]));
  });
}
