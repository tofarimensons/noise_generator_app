import 'package:flutter/foundation.dart';

import 'algorithm.dart';

/// Everything that defines how a noise sounds.
@immutable
class NoiseSettings {
  static const bandCount = 8;
  static const minCenterHz = 20.0;
  static const maxCenterHz = 20000.0;
  static const minWindowOct = 0.5;
  static const maxWindowOct = 10.0;

  /// Geometric middle of the audible range (20 Hz – 20 kHz).
  static const defaultCenterHz = 632.4555320336759;

  final NoiseAlgorithm algorithm;
  final double centerHz;
  final double windowOct;

  /// Level of each band from lowest to highest: 0 = cut, 1 = unchanged.
  final List<double> levels;

  /// Two independent noises, one per ear, instead of one in both.
  final bool multi;

  NoiseSettings({
    this.algorithm = NoiseAlgorithm.random,
    double centerHz = defaultCenterHz,
    double windowOct = maxWindowOct,
    List<double>? levels,
    this.multi = false,
  })  : centerHz = centerHz.clamp(minCenterHz, maxCenterHz).toDouble(),
        windowOct = windowOct.clamp(minWindowOct, maxWindowOct).toDouble(),
        levels = List.unmodifiable(_levels(levels));

  static List<double> _levels(List<double>? l) =>
      [for (var i = 0; i < bandCount; i++) (l != null && i < l.length ? l[i] : 1.0).clamp(0.0, 1.0).toDouble()];

  NoiseSettings copyWith({
    NoiseAlgorithm? algorithm,
    double? centerHz,
    double? windowOct,
    List<double>? levels,
    bool? multi,
  }) =>
      NoiseSettings(
        algorithm: algorithm ?? this.algorithm,
        centerHz: centerHz ?? this.centerHz,
        windowOct: windowOct ?? this.windowOct,
        levels: levels ?? this.levels,
        multi: multi ?? this.multi,
      );

  /// A copy with band [index] set to [level].
  NoiseSettings withLevel(int index, double level) => copyWith(levels: [...levels]..[index] = level);

  Map<String, Object?> toJson() => {
        'algorithm': algorithm.id,
        'centerHz': centerHz,
        'windowOct': windowOct,
        'levels': levels,
        'multi': multi,
      };

  /// Reads settings saved by [toJson]. Numbers out of range are clamped and
  /// missing values get their defaults. Throws [FormatException] for an
  /// unknown algorithm.
  factory NoiseSettings.fromJson(Map<String, dynamic> j) {
    final id = j['algorithm'];
    final algorithm = id == null ? NoiseAlgorithm.random : NoiseAlgorithm.fromId(id as String);
    if (algorithm == null) throw FormatException('unknown algorithm "$id"');
    double? num_(Object? v) => v is num ? v.toDouble() : null;
    final levels = j['levels'];
    return NoiseSettings(
      algorithm: algorithm,
      centerHz: num_(j['centerHz']) ?? defaultCenterHz,
      windowOct: num_(j['windowOct']) ?? maxWindowOct,
      levels: levels is List ? [for (final v in levels) num_(v) ?? 1.0] : null,
      multi: j['multi'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NoiseSettings &&
      other.algorithm == algorithm &&
      other.centerHz == centerHz &&
      other.windowOct == windowOct &&
      other.multi == multi &&
      listEquals(other.levels, levels);

  @override
  int get hashCode => Object.hash(algorithm, centerHz, windowOct, multi, Object.hashAll(levels));

  @override
  String toString() => 'NoiseSettings(${algorithm.id}, ${centerHz.toStringAsFixed(1)} Hz, '
      '${windowOct.toStringAsFixed(1)} oct, $levels${multi ? ', multi' : ''})';
}
