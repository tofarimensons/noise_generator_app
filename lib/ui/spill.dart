import 'dart:math';

import 'package:flutter/material.dart';

/// Low and high end of the monochrome ramp: brown-black to brass.
const monoDark = Color(0xFF19130A);
const monoLight = Color(0xFFD9AE5E);

/// Monochrome colour for a pixel value [v] (0–1).
Color monoColor(double v) => Color.lerp(monoDark, monoLight, v.clamp(0, 1))!;

/// Colours the spill flows through: a cosine gradient
/// a + b·cos(2π(c·t + d)) per channel, t running 0–1 around the loop.
class SpillPalette {
  final String id;
  final String label;
  final List<double> a, b, c, d;

  const SpillPalette(this.id, this.label, this.a, this.b, this.c, this.d);

  /// Colour at [t] along the gradient (it repeats every 1).
  Color at(double t) {
    double ch(int i) => (a[i] + b[i] * cos(2 * pi * (c[i] * t + d[i]))).clamp(0.0, 1.0);
    return Color.from(alpha: 1, red: ch(0), green: ch(1), blue: ch(2));
  }

  /// The gasoline rainbow, the default.
  static const oil = SpillPalette('oil', 'Oil', [.5, .5, .5], [.5, .5, .5], [1, 1, 1], [0, .33, .67]);

  static const all = [
    oil,
    SpillPalette('brass', 'Brass', [.55, .42, .25], [.45, .35, .22], [1, 1, 1], [0, .06, .14]),
    SpillPalette('ember', 'Ember', [.6, .3, .15], [.4, .3, .15], [1, 1, 1], [0, .1, .2]),
    SpillPalette('verdigris', 'Verdigris', [.35, .52, .45], [.3, .32, .3], [1, 1, 1], [.55, .35, .3]),
    SpillPalette('copper', 'Copper', [.5, .4, .35], [.5, .35, .3], [1, 1, 1], [0, .12, .62]),
    SpillPalette('aurora', 'Aurora', [.4, .55, .5], [.4, .45, .4], [1, 1, 1], [.3, 0, .6]),
  ];

  static SpillPalette byId(String? id) => all.firstWhere((p) => p.id == id, orElse: () => all.first);
}

double _fract(double x) => x - x.floorToDouble();

/// Spill colour at point [x], [y] (height = 1) and time [t]. Same maths as
/// spill() in shaders/spill.frag.
Color spillColor(double x, double y, double t, [SpillPalette palette = SpillPalette.oil]) {
  var qx = x * 3, qy = y * 3;
  final a = sin(qx * 1.3 + t * 0.21) + sin(qy * 1.7 - t * 0.17);
  final wx = sin(qy * 2.1 + t * 0.13 + a) * 0.6, wy = cos(qx * 1.9 - t * 0.11 + a) * 0.6;
  qx += wx;
  qy += wy;
  final d = sqrt((qx - 1.5) * (qx - 1.5) + (qy - 1.5) * (qy - 1.5));
  final h = 0.5 * (sin(qx + qy * 0.7 + t * 0.09) + sin(d * 2.3 - t * 0.15));
  return palette.at(_fract(h * 0.6 + t * 0.03));
}

/// Colour of one pixel: monochrome for low values, the spill for high ones.
Color pixelColor(double v, Color spill, {bool mono = false}) {
  final m = monoColor(v);
  if (mono) return m;
  final w = _smoothstep(0.15, 0.9, v);
  final k = 0.35 + 0.65 * v;
  final oil = Color.from(alpha: 1, red: spill.r * k, green: spill.g * k, blue: spill.b * k);
  return Color.lerp(m, oil, w)!;
}

double _smoothstep(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// Contrast ratio between two colours (WCAG).
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

/// Black or white, whichever reads better on [background].
Color onSpillColor(Color background) =>
    contrast(background, Colors.black) >= contrast(background, Colors.white) ? Colors.black : Colors.white;

/// Tab bar theme while the visualiser flows: background, indicator and
/// labels taken from the spill near the bottom of the screen at time [t].
NavigationBarThemeData spillNavigationTheme(NavigationBarThemeData base, double t, SpillPalette palette) {
  final bg = spillColor(0.5, 1.1, t, palette);
  final indicator = spillColor(0.2, 1.0, t + 7, palette);
  final fg = onSpillColor(bg);
  final fgSelected = onSpillColor(indicator);
  return base.copyWith(
    backgroundColor: bg,
    indicatorColor: indicator,
    iconTheme: WidgetStateProperty.resolveWith(
      (s) => IconThemeData(color: s.contains(WidgetState.selected) ? fgSelected : fg),
    ),
    labelTextStyle: WidgetStateProperty.all(TextStyle(fontFamily: 'serif', color: fg, fontSize: 12, letterSpacing: 0.5)),
  );
}
