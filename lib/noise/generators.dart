import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'algorithm.dart';

/// Returns [count] bytes of secure randomness.
typedef EntropySource = Uint8List Function(int count);

/// Reads OS entropy from `/dev/urandom` in one go, falling back to
/// [Random.secure] where that file can't be read.
Uint8List osEntropy(int count) {
  try {
    final f = File('/dev/urandom').openSync();
    try {
      final bytes = f.readSync(count);
      if (bytes.length == count) return bytes;
    } finally {
      f.closeSync();
    }
  } on FileSystemException {
    // Not available (e.g. Windows): use the fallback.
  }
  return secureRandomEntropy(count);
}

/// Entropy from [Random.secure], one call per 32 bits.
Uint8List secureRandomEntropy(int count) {
  final r = Random.secure();
  final out = Uint8List(count);
  final words = out.buffer.asUint32List(0, count ~/ 4);
  for (var i = 0; i < words.length; i++) {
    words[i] = r.nextInt(1 << 32);
  }
  for (var i = words.length * 4; i < count; i++) {
    out[i] = r.nextInt(256);
  }
  return out;
}

/// Velvet noise impulses per second.
const velvetDensity = 2000;

/// Octaves summed by the Perlin and Value generators.
const latticeOctaves = 4;

/// Source samples for one loop of length [n]. Every generator is periodic over
/// [n], so the loop joins up without a seam. [centerHz] sets the grain of the
/// lattice generators. Blue returns a Gaussian source; its +3 dB/octave tilt
/// is applied in the spectrum by the synthesiser.
Float64List generate(
  NoiseAlgorithm algorithm, {
  required int n,
  required int sampleRate,
  required double centerHz,
  required int seed,
  EntropySource entropy = osEntropy,
}) =>
    switch (algorithm) {
      NoiseAlgorithm.random => trueRandom(n, entropy),
      NoiseAlgorithm.gaussian || NoiseAlgorithm.blue => gaussian(n, seed),
      NoiseAlgorithm.perlin => lattice(n, latticeCount(n, sampleRate, centerHz), seed, gradient: true),
      NoiseAlgorithm.value => lattice(n, latticeCount(n, sampleRate, centerHz), seed, gradient: false),
      NoiseAlgorithm.velvet => velvet(n, sampleRate, seed),
    };

/// Uniform samples in [−1, 1) from secure entropy.
Float64List trueRandom(int n, EntropySource entropy) {
  final bytes = entropy(n * 4);
  final words = bytes.buffer.asUint32List(bytes.offsetInBytes, n);
  final out = Float64List(n);
  for (var i = 0; i < n; i++) {
    out[i] = words[i] / 2147483648.0 - 1;
  }
  return out;
}

/// Normally distributed samples (Box–Muller) from a seeded generator.
Float64List gaussian(int n, int seed) {
  final r = Random(seed);
  final out = Float64List(n);
  for (var i = 0; i < n; i += 2) {
    final u = 1 - r.nextDouble(); // (0, 1]
    final v = r.nextDouble();
    final m = sqrt(-2 * log(u));
    out[i] = m * cos(2 * pi * v);
    if (i + 1 < n) out[i + 1] = m * sin(2 * pi * v);
  }
  return out;
}

/// Lattice points per loop for a base grain at [centerHz], so the lattice
/// tiles the loop exactly.
int latticeCount(int n, int sampleRate, double centerHz) => max(1, (n * centerHz / sampleRate).round());

/// Perlin (gradient) or Value noise: [latticeOctaves] octaves with lattice
/// counts k, 2k, 4k…, each half as loud as the one before. Wraps around [n].
Float64List lattice(int n, int k, int seed, {required bool gradient}) {
  final r = Random(seed);
  final out = Float64List(n);
  var amp = 1.0;
  for (var o = 0; o < latticeOctaves; o++) {
    final count = min(k << o, n ~/ 2);
    final points = Float64List.fromList([for (var i = 0; i < count; i++) r.nextDouble() * 2 - 1]);
    final step = count / n;
    for (var i = 0; i < n; i++) {
      final x = i * step;
      final cell = x.floor();
      final f = x - cell;
      final a = points[cell % count], b = points[(cell + 1) % count];
      if (gradient) {
        final fade = f * f * f * (f * (f * 6 - 15) + 10);
        final va = a * f, vb = b * (f - 1);
        out[i] += amp * (va + (vb - va) * fade);
      } else {
        final s = f * f * (3 - 2 * f);
        out[i] += amp * (a + (b - a) * s);
      }
    }
    amp /= 2;
  }
  return out;
}

/// Velvet noise: one ±1 impulse at a random position in each cell of
/// sampleRate/[velvetDensity] samples, zeros elsewhere.
Float64List velvet(int n, int sampleRate, int seed) {
  final r = Random(seed);
  final cell = max(1, (sampleRate / velvetDensity).round());
  final out = Float64List(n);
  for (var start = 0; start < n; start += cell) {
    final pos = start + r.nextInt(min(cell, n - start));
    out[pos] = r.nextBool() ? 1 : -1;
  }
  return out;
}
