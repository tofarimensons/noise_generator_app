import 'package:flutter/material.dart';

import '../app_controller.dart';
import '../noise/bands.dart';
import '../noise/noise_settings.dart';
import 'presets.dart';
import 'theme.dart';
import 'widgets.dart';

/// Where the noise is shaped: play button, 8 band sliders, the frequency
/// window, saved noises. Every change is heard at once. No numbers: the
/// slider positions say it all.
class SoundPage extends StatelessWidget {
  final AppController c;
  const SoundPage(this.c, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final s = c.settings;
          return ListView(
            key: const PageStorageKey('sound'),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const SizedBox(height: 20),
              Center(child: _PlayButton(c)),
              const SizedBox(height: 16),
              BandSliders(settings: s, onChanged: c.setSettings),
              FrequencyWindowSlider(settings: s, onChanged: c.setSettings),
              const SectionTitle('Saved noises'),
              SavedNoises(c),
            ],
          );
        },
      );
}

/// Round brass button in a bronze ring.
class _PlayButton extends StatelessWidget {
  final AppController c;
  const _PlayButton(this.c);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          border: Border.fromBorderSide(BorderSide(color: dirtyBronze, width: 2)),
        ),
        child: SizedBox.square(
          dimension: 80,
          child: IconButton.filled(
            key: const Key('play'),
            tooltip: c.playing ? 'Pause' : 'Play',
            iconSize: 44,
            onPressed: c.togglePlay,
            icon: Icon(c.playing ? Icons.pause : Icons.play_arrow),
          ),
        ),
      );
}

/// Eight vertical sliders, lowest band on the left to highest on the right,
/// each cutting its part of the window.
class BandSliders extends StatelessWidget {
  final NoiseSettings settings;
  final ValueChanged<NoiseSettings> onChanged;

  const BandSliders({super.key, required this.settings, required this.onChanged});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            for (var i = 0; i < NoiseSettings.bandCount; i++)
              Expanded(
                child: SizedBox(
                  height: 220,
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: Slider(
                      key: Key('band-${i + 1}'),
                      value: settings.levels[i],
                      onChanged: (v) => onChanged(settings.withLevel(i, v)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// One slider with two thumbs: the low and high end of the frequency window.
class FrequencyWindowSlider extends StatelessWidget {
  final NoiseSettings settings;
  final ValueChanged<NoiseSettings> onChanged;

  const FrequencyWindowSlider({super.key, required this.settings, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final (lo, hi) = windowToSlider(settings);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Frequency window', style: Theme.of(context).textTheme.bodyLarge),
          RangeSlider(
            key: const Key('window'),
            values: RangeValues(lo, hi),
            onChanged: (r) => onChanged(windowFromSlider(settings, r.start, r.end)),
          ),
        ],
      ),
    );
  }
}
