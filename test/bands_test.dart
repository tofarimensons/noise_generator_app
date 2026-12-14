import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/bands.dart';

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
    expect(w.bandLabel(0), '63–125 Hz');
    expect(w.bandLabel(7), '8–16 kHz');
    expect(w.bandCenter(0), closeTo(88.4, 0.1));
    expect(w.bandLabelShort(0), '63–125\nHz');
    expect(w.bandLabelShort(7), '8–16\nkHz');
    final full = NoiseWindow.of(632.5, 10);
    expect(full.bandLabelShort(4), '636–1.5k\nHz');
  });

  test('log frequency slider', () {
    expect(hzFromSlider(0), 20);
    expect(hzFromSlider(0.5), closeTo(632.5, 0.1));
    expect(hzFromSlider(1), closeTo(20000, 0.01));
    expect(sliderFromHz(hzFromSlider(0.3)), closeTo(0.3, 1e-9));
  });

  test('labels', () {
    expect(NoiseWindow.of(1000, 2).label, '500 Hz – 2 kHz');
    expect(formatHz(707.1), '707 Hz');
    expect(formatHz(1414), '1.4 kHz');
    expect(formatHz(16000), '16 kHz');
  });
}
