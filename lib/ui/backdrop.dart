import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Worn-leather texture of square pixels behind the pages: brown-black
/// mottled with slightly lighter patches and rare bronze specks. Static, so
/// it is drawn once and then kept by its repaint boundary.
class PixelBackdrop extends StatelessWidget {
  /// Size of one texture pixel, in logical pixels.
  final double cell;
  const PixelBackdrop({super.key, this.cell = 4});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(painter: _BackdropPainter(cell), size: Size.infinite),
      );
}

/// Shades of the texture, darkest first; the background shows where a
/// pixel has none.
const backdropShades = [Color(0xFF19130E), Color(0xFF1F1811), Color(0xFF282015), Color(0xFF4E3B22)];

/// Shade (index into [backdropShades], or -1 for bare background) of the
/// texture pixel at [x], [y]. Same everywhere for a given position.
int backdropShade(int x, int y) {
  double hash(int x, int y, int salt) {
    var h = x * 374761393 + y * 668265263 + salt * 2147483647;
    h = (h ^ (h >> 13)) * 1274126177;
    return ((h ^ (h >> 16)) & 0xFFFF) / 0xFFFF;
  }

  // Blotches: value noise over 8×8 pixel blocks, smoothly blended.
  double blotch(int x, int y) {
    final gx = x / 8, gy = y / 8;
    final x0 = gx.floor(), y0 = gy.floor();
    double s(double t) => t * t * (3 - 2 * t);
    final fx = s(gx - x0), fy = s(gy - y0);
    double v(int i, int j) => hash(x0 + i, y0 + j, 1);
    final top = v(0, 0) + (v(1, 0) - v(0, 0)) * fx;
    final bottom = v(0, 1) + (v(1, 1) - v(0, 1)) * fx;
    return top + (bottom - top) * fy;
  }

  final grain = hash(x, y, 2);
  if (grain > 0.996) return 3; // bronze speck
  final v = 0.55 * blotch(x, y) + 0.45 * grain;
  if (v > 0.74) return 2;
  if (v > 0.6) return 1;
  if (v > 0.47) return 0;
  return -1;
}

class _BackdropPainter extends CustomPainter {
  final double cell;
  _BackdropPainter(this.cell);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = brownBlack);
    final cols = (size.width / cell).ceil(), rows = (size.height / cell).ceil();
    final points = [for (final _ in backdropShades) <double>[]];
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final s = backdropShade(x, y);
        if (s >= 0) points[s].addAll([(x + 0.5) * cell, (y + 0.5) * cell]);
      }
    }
    // One square-capped point per pixel: a single draw call per shade.
    final paint = Paint()
      ..strokeWidth = cell
      ..strokeCap = StrokeCap.square
      ..isAntiAlias = false;
    for (var i = 0; i < backdropShades.length; i++) {
      canvas.drawRawPoints(ui.PointMode.points, Float32List.fromList(points[i]), paint..color = backdropShades[i]);
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.cell != cell;
}
