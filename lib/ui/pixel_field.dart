import 'dart:math';
import 'dart:typed_data';

/// The visualiser's pixels: a coarse grid of values 0–1 taken from the noise
/// loops. Each [step] lays fresh noise over a random band of rows, blended
/// with what was there, so the picture keeps changing without being
/// replaced all at once.
class PixelField {
  /// Most cells across, to keep the work small.
  static const maxWidth = 160;
  static const blend = 0.6;

  final int width;
  final int height;
  final Float32List values;
  final Random _random;

  List<Int16List> _pools = const [];
  List<double> _sigmas = const [];
  int _nextPool = 0;

  PixelField(this.width, this.height, {int? seed})
      : values = Float32List(width * height),
        _random = Random(seed);

  /// Grid size for a canvas of [widthDp] × [heightDp]: about 3 dp per cell,
  /// at most [maxWidth] across.
  static (int, int) gridFor(double widthDp, double heightDp) {
    final w = max(8, min(maxWidth, (widthDp / 3).round()));
    final h = max(8, (w * heightDp / widthDp).round());
    return (w, h);
  }

  bool get hasNoise => _pools.isNotEmpty;

  /// The loops to take samples from: one in mono, left and right in Multi
  /// (alternate bands then come from each). Fills the whole field at once
  /// the first time.
  void setPools(List<Int16List> pools) {
    final first = !hasNoise;
    _pools = [for (final p in pools) if (p.isNotEmpty) p];
    _sigmas = [for (final p in _pools) _rms(p)];
    _nextPool = 0;
    if (first && hasNoise) _write(0, height, 1);
  }

  static double _rms(Int16List p) {
    final n = min(p.length, 65536);
    var s = 0.0;
    for (var i = 0; i < n; i++) {
      s += p[i] * p[i].toDouble();
    }
    return max(1, sqrt(s / n));
  }

  /// Lays new noise over 15–25% of the rows.
  void step() {
    if (!hasNoise) return;
    final rows = max(1, (height * (0.15 + 0.1 * _random.nextDouble())).round());
    final top = _random.nextInt(height);
    _write(top, rows, blend);
  }

  void _write(int top, int rows, double amount) {
    final pool = _pools[_nextPool];
    final sigma = _sigmas[_nextPool];
    _nextPool = (_nextPool + 1) % _pools.length;
    var src = _random.nextInt(pool.length);
    for (var r = 0; r < rows; r++) {
      final row = ((top + r) % height) * width;
      for (var x = 0; x < width; x++) {
        final v = (0.5 + pool[src] / (5 * sigma)).clamp(0.0, 1.0);
        final i = row + x;
        values[i] += (v - values[i]) * amount;
        if (++src == pool.length) src = 0;
      }
    }
  }

  /// The values as an RGBA image (value in every channel).
  Uint8List toRgba() {
    final out = Uint8List(width * height * 4);
    for (var i = 0; i < values.length; i++) {
      final b = (values[i] * 255).round();
      out[4 * i] = b;
      out[4 * i + 1] = b;
      out[4 * i + 2] = b;
      out[4 * i + 3] = 255;
    }
    return out;
  }
}
