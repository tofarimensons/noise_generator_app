import 'dart:convert';

import 'noise/algorithm.dart';
import 'noise/noise_settings.dart';

/// Marker and version of exported noise files.
const fileApp = 'pshhhhh';
const fileVersion = 1;
const notANoiseFile = 'This is not a pshhhhh noise file';

/// JSON for exporting [noises] (name → settings, in order).
String encodeExport(Map<String, NoiseSettings> noises) => const JsonEncoder.withIndent('  ').convert({
      'app': fileApp,
      'version': fileVersion,
      'noises': [
        for (final e in noises.entries) {'name': e.key, ...e.value.toJson()},
      ],
    });

/// What an import file contained.
class ImportResult {
  /// Valid noises in file order, with their names from the file.
  final List<(String, NoiseSettings)> noises;

  /// Why each skipped noise was skipped.
  final List<String> skipped;

  const ImportResult(this.noises, this.skipped);
}

/// Reads an export file. Throws [FormatException] with [notANoiseFile] when
/// [text] isn't JSON, lacks the marker, or is from a newer version. Noises
/// without a name or with an unknown algorithm are skipped; numbers out of
/// range are clamped.
ImportResult parseImport(String text) {
  final Object? j;
  try {
    j = jsonDecode(text);
  } on FormatException {
    throw const FormatException(notANoiseFile);
  }
  if (j is! Map || j['app'] != fileApp) throw const FormatException(notANoiseFile);
  final version = j['version'];
  if (version is! int || version > fileVersion || j['noises'] is! List) {
    throw const FormatException(notANoiseFile);
  }
  final noises = <(String, NoiseSettings)>[];
  final skipped = <String>[];
  for (final (i, entry) in (j['noises'] as List).indexed) {
    if (entry is! Map<String, dynamic>) {
      skipped.add('noise ${i + 1} is not a noise');
      continue;
    }
    final name = entry['name'] is String ? (entry['name'] as String).trim() : '';
    if (name.isEmpty) {
      skipped.add('noise ${i + 1} has no name');
      continue;
    }
    final id = entry['algorithm'];
    if (id is! String || NoiseAlgorithm.fromId(id) == null) {
      skipped.add('"$name" has an unknown algorithm ($id)');
      continue;
    }
    noises.add((name, NoiseSettings.fromJson(entry)));
  }
  return ImportResult(noises, skipped);
}

/// Gives each imported noise a name not in [existing] (nor used by an earlier
/// imported one): "Rain" becomes "Rain (2)", "Rain (3)", …
Map<String, NoiseSettings> mergeImported(Iterable<String> existing, List<(String, NoiseSettings)> imported) {
  final taken = existing.toSet();
  final out = <String, NoiseSettings>{};
  for (final (name, settings) in imported) {
    var free = name;
    for (var i = 2; taken.contains(free); i++) {
      free = '$name ($i)';
    }
    taken.add(free);
    out[free] = settings;
  }
  return out;
}

/// "1 noise", "3 noises".
String noisesCount(int n) => n == 1 ? '1 noise' : '$n noises';
