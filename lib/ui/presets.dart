import 'package:flutter/material.dart';

import '../app_controller.dart';
import 'widgets.dart';

/// Saved noises: tap to apply, long-press to update, rename or delete.
/// Adapted from the effect presets of led_music_ble_app.
class SavedNoises extends StatelessWidget {
  final AppController c;
  const SavedNoises(this.c, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = c.activePreset;
    final help = c.presets.isEmpty
        ? 'No saved noises yet. Save the current sound as one.'
        : c.presetModified
            ? '"$active" has unsaved changes. Long-press a noise to update, rename or delete it.'
            : 'Tap to apply. Long-press to update, rename or delete.';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in c.presets.keys)
                GestureDetector(
                  key: ValueKey('noise-$name'),
                  onLongPress: () => _actions(context, name),
                  child: ChoiceChip(
                    label: Text(name),
                    selected: name == active,
                    onSelected: (_) => c.applyPreset(name),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(help, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (c.presetModified)
                FilledButton.tonalIcon(
                  key: const Key('save-again'),
                  onPressed: () => c.savePreset(active!),
                  icon: const Icon(Icons.save_outlined),
                  label: Text('Save "$active"'),
                ),
              OutlinedButton.icon(
                key: const Key('save-new'),
                onPressed: () => _saveAsNew(context),
                icon: const Icon(Icons.add),
                label: const Text('Save as new'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _saveAsNew(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => NameDialog(title: 'Save as new noise', initial: c.suggestName(), taken: c.presets.keys.toSet()),
    );
    if (name != null) c.savePreset(name);
  }

  Future<void> _actions(BuildContext context, String name) async {
    final error = Theme.of(context).colorScheme.error;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(name, style: Theme.of(context).textTheme.titleMedium),
            ),
            ListTile(
              leading: const Icon(Icons.play_arrow),
              title: const Text('Apply'),
              onTap: () => Navigator.pop(context, 'apply'),
            ),
            ListTile(
              leading: const Icon(Icons.save_outlined),
              title: const Text('Update with current settings'),
              subtitle: const Text('Replaces this noise with the sliders as they are now'),
              onTap: () => Navigator.pop(context, 'update'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename'),
              onTap: () => Navigator.pop(context, 'rename'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: error),
              title: Text('Delete', style: TextStyle(color: error)),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'apply':
        c.applyPreset(name);
      case 'update':
        c.savePreset(name);
      case 'rename':
        final to = await showDialog<String>(
          context: context,
          builder: (_) => NameDialog(
            title: 'Rename noise',
            initial: name,
            taken: c.presets.keys.where((k) => k != name).toSet(),
          ),
        );
        if (to != null && to != name) c.renamePreset(name, to);
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Delete "$name"?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
            ],
          ),
        );
        if (ok ?? false) c.deletePreset(name);
    }
  }
}
