import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../app_controller.dart';
import '../transfer.dart';
import 'widgets.dart';

/// Saves and opens files; swapped for a fake in tests.
abstract class FileAccess {
  /// Lets the user save [bytes]. Returns false if they cancelled.
  Future<bool> save(String fileName, Uint8List bytes);

  /// Lets the user pick a file. Returns null if they cancelled.
  Future<Uint8List?> open();
}

class SystemFileAccess implements FileAccess {
  const SystemFileAccess();

  @override
  Future<bool> save(String fileName, Uint8List bytes) async =>
      await FilePicker.saveFile(fileName: fileName, bytes: bytes, mimeType: 'application/json') != null;

  @override
  Future<Uint8List?> open() async {
    // Any type: a "json" filter is unreliable with Android MIME types.
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return null;
    return files.first.readAsBytes();
  }
}

/// Export saved noises to a file and import them back.
class FilesPage extends StatefulWidget {
  final AppController c;
  final FileAccess files;
  const FilesPage(this.c, {super.key, this.files = const SystemFileAccess()});

  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  /// Noises the user unticked; new noises start ticked.
  final _unticked = <String>{};
  bool _busy = false;

  AppController get c => widget.c;

  List<String> get _ticked => [
        for (final n in c.presets.keys)
          if (!_unticked.contains(n)) n,
      ];

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() work) async {
    setState(() => _busy = true);
    try {
      await work();
    } catch (e) {
      _say('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() => _run(() async {
        final names = _ticked;
        final json = encodeExport({for (final n in names) n: c.presets[n]!});
        final saved = await widget.files.save('pshhhhh-noises.json', Uint8List.fromList(utf8.encode(json)));
        if (saved) _say('Exported ${noisesCount(names.length)}');
      });

  Future<void> _import() => _run(() async {
        final bytes = await widget.files.open();
        if (bytes == null) return;
        final ImportResult result;
        try {
          result = parseImport(utf8.decode(bytes));
        } on FormatException {
          _say(notANoiseFile);
          return;
        }
        final added = mergeImported(c.presets.keys, result.noises);
        c.addPresets(added);
        final skipped = result.skipped;
        _say([
          'Imported ${noisesCount(added.length)}',
          if (skipped.isNotEmpty) 'Skipped ${skipped.length}: ${skipped.join('; ')}',
        ].join('. '));
      });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final theme = Theme.of(context);
          final ticked = _ticked;
          return ListView(
            key: const PageStorageKey('files'),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const SectionTitle('Export'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Save the ticked noises to a file, to back them up or move them to another phone.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
              for (final name in c.presets.keys)
                CheckboxListTile(
                  key: ValueKey('export-$name'),
                  title: Text(name),
                  value: !_unticked.contains(name),
                  onChanged: (v) => setState(() => v == true ? _unticked.remove(name) : _unticked.add(name)),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: FilledButton.icon(
                  key: const Key('export'),
                  onPressed: ticked.isEmpty || _busy ? null : _export,
                  icon: const Icon(Icons.upload_file),
                  label: Text('Export ${noisesCount(ticked.length)}'),
                ),
              ),
              const SectionTitle('Import'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Add the noises from an exported file. Names already in use get a number, like "Rain (2)".',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: OutlinedButton.icon(
                  key: const Key('import'),
                  onPressed: _busy ? null : _import,
                  icon: const Icon(Icons.download),
                  label: const Text('Import from file'),
                ),
              ),
            ],
          );
        },
      );
}
