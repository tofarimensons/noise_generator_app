/// Noise generator algorithms. The [id]s are stable: they are stored on the
/// device and in exported files.
enum NoiseAlgorithm {
  random('random', 'True random'),
  gaussian('gaussian', 'Gaussian'),
  perlin('perlin', 'Perlin'),
  value('value', 'Value'),
  blue('blue', 'Blue'),
  velvet('velvet', 'Velvet');

  final String id;
  final String label;
  const NoiseAlgorithm(this.id, this.label);

  /// The algorithm with [id], or null if there is none.
  static NoiseAlgorithm? fromId(String? id) {
    for (final a in values) {
      if (a.id == id) return a;
    }
    return null;
  }
}
