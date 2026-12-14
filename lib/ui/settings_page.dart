import 'package:flutter/material.dart';

import '../app_controller.dart';
import '../noise/algorithm.dart';
import 'spill.dart';
import 'theme.dart';
import 'widgets.dart';

/// Less used settings: the noise's algorithm and mono/stereo (saved with the
/// noise), and the visualiser's palette (for the whole app).
class SettingsPage extends StatelessWidget {
  final AppController c;
  const SettingsPage(this.c, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final s = c.settings;
          return ListView(
            key: const PageStorageKey('settings'),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const SectionTitle('Noise'),
              const HelpText('Saved with each noise.'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Algorithm',
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<NoiseAlgorithm>(
                      key: const Key('algorithm'),
                      value: s.algorithm,
                      isExpanded: true,
                      items: [
                        for (final a in NoiseAlgorithm.values) DropdownMenuItem(value: a, child: Text(a.label)),
                      ],
                      onChanged: (a) {
                        if (a != null) c.setSettings(s.copyWith(algorithm: a));
                      },
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: SegmentedButton<bool>(
                  key: const Key('multi'),
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Mono'), icon: Icon(Icons.circle_outlined)),
                    ButtonSegment(value: true, label: Text('Stereo'), icon: Icon(Icons.join_full)),
                  ],
                  selected: {s.multi},
                  onSelectionChanged: (v) => c.setSettings(s.copyWith(multi: v.first)),
                ),
              ),
              const SizedBox(height: 8),
              const HelpText('Stereo plays two different noises, one in each ear.'),
              const SectionTitle('Visualiser palette'),
              for (final p in SpillPalette.all) _PaletteTile(p, selected: p.id == c.palette, onTap: () => c.setPalette(p.id)),
            ],
          );
        },
      );
}

/// A palette's name over a strip of its colours.
class _PaletteTile extends StatelessWidget {
  final SpillPalette palette;
  final bool selected;
  final VoidCallback onTap;

  const _PaletteTile(this.palette, {required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      key: ValueKey('palette-${palette.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: selected ? brass : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            SizedBox(width: 84, child: Text(palette.label, style: theme.textTheme.bodyLarge)),
            Expanded(
              child: Container(
                height: 20,
                decoration: BoxDecoration(
                  border: Border.all(color: selected ? brass : dirtyBronze),
                  gradient: LinearGradient(colors: [for (var i = 0; i <= 12; i++) palette.at(i / 12)]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
