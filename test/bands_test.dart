import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/bands.dart';
import 'package:pshhhhh/noise/noise_settings.dart';

void main() {
  test('narrow window', () {
    final w = NoiseWindow.of(1000, 1);
    expect(w.lo, closeTo(707.1, 0.1));
    expect(w.hi, closeTo(1414.2, 0.1));
  });

  test('window is clipped at 20 Hz', () {
    final w = NoiseWindow.of(20, 4);
    expect(w.lo, 20);
    expect(w.hi, 80);
  });

  test('window is clipped at Nyquist', () {
    expect(NoiseWindow.of(10000, 4, nyquist: 22050).hi, 22050);
  });

  test('bands divide the window', () {
    final w = NoiseWindow.of(1000, 8);
    expect(w.edges, hasLength(9));
    expect(w.edges.first, closeTo(62.5, 0.01));
    expect(w.edges.last, closeTo(16000, 0.1));
    expect(w.bandCenter(0), closeTo(88.4, 0.1));
  });

  test('log frequency slider', () {
    expect(hzFromSlider(0), 20);
    expect(hzFromSlider(0.5), closeTo(632.5, 0.1));
    expect(hzFromSlider(1), closeTo(20000, 0.01));
    expect(sliderFromHz(hzFromSlider(0.3)), closeTo(0.3, 1e-9));
  });

  test('window slider thumbs sit at the window edges', () {
    final (lo, hi) = windowToSlider(NoiseSettings(centerHz: 1000, windowOct: 2));
    expect(hzFromSlider(lo), closeTo(500, 0.01));
    expect(hzFromSlider(hi), closeTo(2000, 0.01));
    final (a, b) = windowToSlider(NoiseSettings());
    expect((a, b), (0.0, 1.0), reason: 'default spans the whole slider');
  });

  test('moving the thumbs sets centre and width', () {
    final s = windowFromSlider(NoiseSettings(), sliderFromHz(100), sliderFromHz(1600));
    expect(s.centerHz, closeTo(400, 0.01));
    expect(s.windowOct, closeTo(4, 1e-9));
    final (lo, hi) = windowToSlider(s);
    expect(lo, closeTo(sliderFromHz(100), 1e-9));
    expect(hi, closeTo(sliderFromHz(1600), 1e-9));
  });

  test('thumbs keep the narrowest window apart, the moved one stops', () {
    final s = NoiseSettings(centerHz: 1000, windowOct: 2);
    final (lo, hi) = windowToSlider(s);
    // Low thumb dragged past the high one: it stops half an octave below.
    final a = windowFromSlider(s, hi + 0.1, hi);
    expect(a.windowOct, closeTo(NoiseSettings.minWindowOct, 1e-9));
    expect(windowToSlider(a).$2, closeTo(hi, 1e-9));
    // High thumb dragged onto the low one.
    final b = windowFromSlider(s, lo, lo);
    expect(b.windowOct, closeTo(NoiseSettings.minWindowOct, 1e-9));
    expect(windowToSlider(b).$1, closeTo(lo, 1e-9));
    // At the very top the window still fits.
    final c = windowFromSlider(s, 1, 1);
    expect(windowToSlider(c).$2, closeTo(1, 1e-9));
    expect(c.windowOct, closeTo(NoiseSettings.minWindowOct, 1e-9));
  });
}
