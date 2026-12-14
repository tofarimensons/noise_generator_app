// Generates the launcher icon: a radial glow dithered with blue noise into
// four golden-brown tones.
//
//   dart run tool/make_icon.dart
//
// Writes assets/icon/icon.png; then run `dart run flutter_launcher_icons` to
// make the Android icons (the same image is the adaptive foreground, edge to
// edge, over a golden-brown background).
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

const size = 1024;
const tile = 64; // blue-noise tile, in cells
const cell = 16; // pixels per cell: 64 cells across, so the grain survives at launcher size

/// Dark to light golden brown, the app's monochrome.
const tones = [
  [0x2B, 0x1D, 0x07],
  [0x5C, 0x3D, 0x0D],
  [0x99, 0x65, 0x15],
  [0xE3, 0xC5, 0x8F],
];

/// Void-and-cluster threshold map: each cell gets a rank 0…n-1 such that the
/// cells with the lowest ranks are always evenly spread (blue noise).
Float64List blueNoise(int w, {int seed = 7, double sigma = 1.5}) {
  final n = w * w;
  final r = Random(seed);
  // Toroidal Gaussian kernel.
  final kernel = Float64List(n);
  for (var y = 0; y < w; y++) {
    for (var x = 0; x < w; x++) {
      final dx = min(x, w - x), dy = min(y, w - y);
      kernel[y * w + x] = exp(-(dx * dx + dy * dy) / (2 * sigma * sigma));
    }
  }
  final on = List<bool>.filled(n, false);
  final energy = Float64List(n);
  void toggle(int i, bool value) {
    on[i] = value;
    final s = value ? 1.0 : -1.0;
    final ix = i % w, iy = i ~/ w;
    for (var y = 0; y < w; y++) {
      for (var x = 0; x < w; x++) {
        energy[y * w + x] += s * kernel[((y - iy) % w) * w + (x - ix) % w];
      }
    }
  }

  int extreme(bool wantOn, bool highest) {
    var best = -1;
    for (var i = 0; i < n; i++) {
      if (on[i] != wantOn) continue;
      if (best < 0 || (highest ? energy[i] > energy[best] : energy[i] < energy[best])) best = i;
    }
    return best;
  }

  // Initial pattern, then swap tightest cluster ↔ largest void until stable.
  final initial = n ~/ 10;
  while (on.where((b) => b).length < initial) {
    final i = r.nextInt(n);
    if (!on[i]) toggle(i, true);
  }
  while (true) {
    final cluster = extreme(true, true);
    toggle(cluster, false);
    final hole = extreme(false, false);
    if (hole == cluster) {
      toggle(cluster, true);
      break;
    }
    toggle(hole, true);
  }
  final rank = Float64List(n);
  final saved = List<bool>.of(on), savedEnergy = Float64List.fromList(energy);
  // Phase 1: remove from the tightest clusters, ranking downwards.
  for (var k = initial - 1; k >= 0; k--) {
    final c = extreme(true, true);
    toggle(c, false);
    rank[c] = k.toDouble();
  }
  on.setAll(0, saved);
  energy.setAll(0, savedEnergy);
  // Phase 2: fill the largest voids, ranking upwards.
  for (var k = initial; k < n; k++) {
    final v = extreme(false, false);
    toggle(v, true);
    rank[v] = k.toDouble();
  }
  return Float64List.fromList([for (final v in rank) (v + 0.5) / n]);
}

img.Image render() {
  final noise = blueNoise(tile);
  final out = img.Image(width: size, height: size, numChannels: 4);
  const c = size / 2;
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final cx = x ~/ cell, cy = y ~/ cell;
      // Radial glow, measured at the cell centre so cells stay square.
      final px = (cx + 0.5) * cell - c, py = (cy + 0.5) * cell - c;
      final d = sqrt(px * px + py * py) / (size * 0.62);
      final glow = (1 - d * d).clamp(0.0, 1.0);
      final threshold = noise[(cy % tile) * tile + (cx % tile)];
      final level = (glow * 2.6 + threshold).floor().clamp(0, tones.length - 1);
      final t = tones[level];
      out.setPixelRgba(x, y, t[0], t[1], t[2], 255);
    }
  }
  return out;
}

void main() {
  File('assets/icon/icon.png').writeAsBytesSync(img.encodePng(render()));
  stdout.writeln('Wrote assets/icon/icon.png');
}
