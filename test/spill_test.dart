import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/ui/spill.dart';

void main() {
  test('spill colours stay in range and flow smoothly', () {
    var prev = spillColor(0.4, 0.6, 0);
    var hueTravel = 0.0;
    for (var i = 1; i <= 1000; i++) {
      final t = i * 0.01; // 10 s
      final c = spillColor(0.4, 0.6, t);
      for (final ch in [c.r, c.g, c.b]) {
        expect(ch, inInclusiveRange(0, 1));
      }
      final jump = (c.r - prev.r).abs() + (c.g - prev.g).abs() + (c.b - prev.b).abs();
      expect(jump, lessThan(0.1), reason: 'no sudden jumps');
      hueTravel += jump;
      prev = c;
    }
    expect(hueTravel, greaterThan(0.3), reason: 'it does change over 10 s');
  });

  test('labels on any spill colour are readable', () {
    final r = Random(1);
    for (var i = 0; i < 2000; i++) {
      final c = spillColor(r.nextDouble(), r.nextDouble(), r.nextDouble() * 1000);
      expect(contrast(c, onSpillColor(c)), greaterThanOrEqualTo(4.5));
    }
  });

  test('low values are monochrome, high values take the spill', () {
    const oil = Color(0xFF00FF80);
    expect(pixelColor(0.05, oil), monoColor(0.05));
    final high = pixelColor(1, oil);
    expect(high.g, greaterThan(0.9));
    expect(pixelColor(1, oil, mono: true), monoColor(1));
  });

  test('monochrome is golden brown only', () {
    for (final v in [0.0, 0.5, 1.0]) {
      final hsv = HSVColor.fromColor(monoColor(v));
      expect(hsv.hue, closeTo(HSVColor.fromColor(const Color(0xFF996515)).hue, 3));
    }
  });
}
