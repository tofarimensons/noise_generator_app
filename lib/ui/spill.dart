import 'dart:math';

import 'package:flutter/material.dart';

import 'theme.dart';

/// Low and high end of the monochrome ramp, in the app's golden brown.
final monoDark = Color.lerp(Colors.black, goldenBrown, 0.3)!;
final monoLight = Color.lerp(goldenBrown, Colors.white, 0.65)!;

/// Monochrome colour for a pixel value [v] (0–1).
Color monoColor(double v) => Color.lerp(monoDark, monoLight, v.clamp(0, 1))!;

double _fract(double x) => x - x.floorToDouble();

/// Oily rainbow at point [x], [y] (height = 1) and time [t]. Same maths as
/// spill() in shaders/spill.frag.
Color spillColor(double x, double y, double t) {
  var qx = x * 3, qy = y * 3;
  final a = sin(qx * 1.3 + t * 0.21) + sin(qy * 1.7 - t * 0.17);
  final wx = sin(qy * 2.1 + t * 0.13 + a) * 0.6, wy = cos(qx * 1.9 - t * 0.11 + a) * 0.6;
  qx += wx;
  qy += wy;
  final d = sqrt((qx - 1.5) * (qx - 1.5) + (qy - 1.5) * (qy - 1.5));
  final h = 0.5 * (sin(qx + qy * 0.7 + t * 0.09) + sin(d * 2.3 - t * 0.15));
  final phase = _fract(h * 0.6 + t * 0.03);
  double ch(double offset) => 0.5 + 0.5 * cos(2 * pi * (phase + offset));
  return Color.from(alpha: 1, red: ch(0), green: ch(0.33), blue: ch(0.67));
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
NavigationBarThemeData spillNavigationTheme(NavigationBarThemeData base, double t) {
  final bg = spillColor(0.5, 1.1, t);
  final indicator = spillColor(0.2, 1.0, t + 7);
  final fg = onSpillColor(bg);
  final fgSelected = onSpillColor(indicator);
  return base.copyWith(
    backgroundColor: bg,
    indicatorColor: indicator,
    iconTheme: WidgetStateProperty.resolveWith(
      (s) => IconThemeData(color: s.contains(WidgetState.selected) ? fgSelected : fg),
    ),
    labelTextStyle: WidgetStateProperty.all(TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w500)),
  );
}
