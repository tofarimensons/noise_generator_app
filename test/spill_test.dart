import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/ui/spill.dart';

void main() {
  for (final palette in SpillPalette.all) {
    test('${palette.label}: colours stay in range and flow smoothly', () {
      var prev = spillColor(0.4, 0.6, 0, palette);
      var travel = 0.0;
      for (var i = 1; i <= 1000; i++) {
        final t = i * 0.01; // 10 s
        final c = spillColor(0.4, 0.6, t, palette);
        for (final ch in [c.r, c.g, c.b]) {
          expect(ch, inInclusiveRange(0, 1));
        }
        final jump = (c.r - prev.r).abs() + (c.g - prev.g).abs() + (c.b - prev.b).abs();
        expect(jump, lessThan(0.1), reason: 'no sudden jumps');
        travel += jump;
        prev = c;
      }
      expect(travel, greaterThan(0.3), reason: 'it does change over 10 s');
    });

    test('${palette.label}: the gradient loops without a seam', () {
      final a = palette.at(0), b = palette.at(1 - 1e-6);
      expect((a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs(), lessThan(1e-3));
    });

    test('${palette.label}: labels on any spill colour are readable', () {
      final r = Random(1);
      for (var i = 0; i < 2000; i++) {
        final c = spillColor(r.nextDouble(), r.nextDouble(), r.nextDouble() * 1000, palette);
        expect(contrast(c, onSpillColor(c)), greaterThanOrEqualTo(4.5));
      }
    });
  }

  test('palettes differ and unknown ids fall back to oil', () {
    final ids = SpillPalette.all.map((p) => p.id).toSet();
    expect(ids, hasLength(SpillPalette.all.length));
    expect(SpillPalette.byId('nope'), SpillPalette.oil);
    expect(SpillPalette.byId('ember').id, 'ember');
    expect(SpillPalette.byId('brass').at(0.3), isNot(SpillPalette.oil.at(0.3)));
  });

  test('low values are monochrome, high values take the spill', () {
    const oil = Color(0xFF00FF80);
    expect(pixelColor(0.05, oil), monoColor(0.05));
    final high = pixelColor(1, oil);
    expect(high.g, greaterThan(0.9));
    expect(pixelColor(1, oil, mono: true), monoColor(1));
  });

  test('monochrome is brown-black to brass, one hue', () {
    for (final v in [0.0, 0.5, 1.0]) {
      final hsv = HSVColor.fromColor(monoColor(v));
      expect(hsv.hue, closeTo(HSVColor.fromColor(const Color(0xFF996515)).hue, 6));
    }
    expect(monoColor(0).computeLuminance(), lessThan(0.01));
    expect(monoColor(1).computeLuminance(), greaterThan(0.4));
  });
}
