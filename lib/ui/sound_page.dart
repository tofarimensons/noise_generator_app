import 'package:flutter/material.dart';

import '../app_controller.dart';
import '../noise/algorithm.dart';
import '../noise/bands.dart';
import '../noise/noise_settings.dart';
import 'presets.dart';
import 'widgets.dart';

/// Where the noise is shaped: play button, 8 band sliders, frequency and
/// window, algorithm and Multi, saved noises. Every change is heard at once.
class SoundPage extends StatelessWidget {
  final AppController c;
  const SoundPage(this.c, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final s = c.settings;
          final window = NoiseWindow.forSettings(s, nyquist: c.sampleRate / 2);
          return ListView(
            key: const PageStorageKey('sound'),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const SizedBox(height: 16),
              Center(child: _PlayButton(c)),
              const SizedBox(height: 8),
              BandSliders(settings: s, window: window, onChanged: c.setSettings),
              const SizedBox(height: 8),
              LabeledSlider(
                key: const Key('frequency'),
                label: 'Frequency',
                valueText: formatHz(s.centerHz),
                help: 'Centre of the window',
                value: sliderFromHz(s.centerHz),
                min: 0,
                max: 1,
                onChanged: (t) => c.setSettings(s.copyWith(centerHz: hzFromSlider(t))),
              ),
              LabeledSlider(
                key: const Key('window'),
                label: 'Window',
                valueText: '${s.windowOct.toStringAsFixed(1)} oct',
                help: window.label,
                value: s.windowOct,
                min: NoiseSettings.minWindowOct,
                max: NoiseSettings.maxWindowOct,
                divisions: 95,
                onChanged: (v) => c.setSettings(s.copyWith(windowOct: (v * 10).round() / 10)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(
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
                    const SizedBox(width: 8),
                    InkWell(
                      key: const Key('multi'),
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => c.setSettings(s.copyWith(multi: !s.multi)),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Checkbox(value: s.multi, onChanged: (v) => c.setSettings(s.copyWith(multi: v ?? false))),
                            const Text('Multi'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SectionTitle('Saved noises'),
              SavedNoises(c),
            ],
          );
        },
      );
}

class _PlayButton extends StatelessWidget {
  final AppController c;
  const _PlayButton(this.c);

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 80,
        child: IconButton.filled(
          key: const Key('play'),
          tooltip: c.playing ? 'Pause' : 'Play',
          iconSize: 44,
          onPressed: c.togglePlay,
          icon: Icon(c.playing ? Icons.pause : Icons.play_arrow),
        ),
      );
}

/// Eight vertical sliders, 1 (lowest band) to 8 (highest), each cutting its
/// part of the window. Labels show each band's current frequency range.
class BandSliders extends StatelessWidget {
  final NoiseSettings settings;
  final NoiseWindow window;
  final ValueChanged<NoiseSettings> onChanged;

  const BandSliders({super.key, required this.settings, required this.window, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.labelSmall;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          for (var i = 0; i < NoiseSettings.bandCount; i++)
            Expanded(
              child: Column(
                children: [
                  Text('${i + 1}', style: theme.textTheme.titleSmall),
                  Text(
                    '${(settings.levels[i] * 100).round()}%',
                    style: small?.copyWith(color: theme.colorScheme.primary),
                  ),
                  SizedBox(
                    height: 200,
                    child: RotatedBox(
                      quarterTurns: 3,
                      child: Slider(
                        key: Key('band-${i + 1}'),
                        value: settings.levels[i],
                        onChanged: (v) => onChanged(settings.withLevel(i, v)),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 34,
                    child: Text(
                      window.bandLabelShort(i),
                      key: Key('band-label-${i + 1}'),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: small?.copyWith(fontSize: 9, color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
