# Design

## Context

The project folder contains only `openspec/`. This is a new app. The template is `C:\Users\Tofa\source\PetProjects\led_control_esp32\phone_app\led_music_ble_app`, referred to below as "the reference", from which we copy:

- **Stack**: Flutter (Dart SDK `^3.13.5`), Android only, Kotlin `MainActivity`, Gradle Kotlin DSL, `flutter_lints`, `flutter_launcher_icons`. Flutter is at `C:\Users\Tofa\source\tools\Flutter\flutter` (see the reference README for PATH setup).
- **Structure**: `lib/main.dart` (runs `AppController.load()` before `runApp`, then a `HomePage` with an `IndexedStack` of pages and a `NavigationBar` under a `Divider`), `lib/app_controller.dart` (one `ChangeNotifier` that owns all state, persists JSON in `shared_preferences` with a debounced save timer), `lib/ui/theme.dart` (`flatTheme(Brightness)`, seeded from `goldenBrown = Color(0xFF996515)` with `DynamicSchemeVariant.fidelity` and every elevation removed), and `lib/ui/widgets.dart` (`SectionTitle`, `LabeledSlider`, `NameDialog`).
- **Preset UX**: `_Presets` in `lib/ui/effect_page.dart`: `ChoiceChip`s, long-press bottom sheet with Apply / Update / Rename / Delete, "Save "X"" when modified, "Save as new" with `NameDialog`. Controller methods `savePreset`, `renamePreset`, `deletePreset`, `applyPreset`, and the `presetModified` getter.
- **Native audio**: `MicCapture.kt` and `MicService.kt` show the channel and foreground-service pattern: a Kotlin `object` registered in `MainActivity.configureFlutterEngine`, a worker thread, posting to Dart on the main looper, and a foreground service with a notification.

Requirements are in `specs/`. This document only explains how they are met.

## Goals / Non-Goals

**Goals:**

- Near-zero CPU during long screen-off playback.
- All sound logic (generators, spectral shaping, band layout, normalisation, colour presets) in pure Dart so `flutter test` covers it on the PC.
- Look and code layout close enough to the reference that patterns and widgets can be copied directly.

**Non-Goals:**

- More than two channels, or panning one noise between the ears.
- An in-app volume control (the system media volume is used), sleep timer, or mixing several noises.
- Per-sample real-time DSP. The sound only changes when settings change.
- iOS, desktop, web.

## Decisions

### 1. Precomputed seamless loops, shaped in the frequency domain

On every settings change, Dart computes one loop per channel at the device's native output rate:

- **Left (and mono)**: `N_L = 2^20` samples (≈21.8 s at 48 kHz).
- **Right (Multi only)**: `N_R = 15·2^16 = 983 040` samples (≈20.5 s), which is 6.25% shorter.

`lcm(N_L, N_R) = 15·2^20` samples, so the left/right pair only lines up again after ≈5.5 min at 48 kHz (≈5.9 min at 44.1 kHz). This meets the "≥5 minutes" Multi requirement.

Each loop is made like this:

1. **Generate** `N` source samples with the chosen algorithm (below). Each channel has its own seed; True random draws fresh entropy for each channel.
2. **Real FFT.**
3. **Shape**: multiply each bin by `tilt(f) · window(f)`, with bins below 20 Hz and DC set to 0. Compute the RMS from the bins (Parseval) and scale to −18 dBFS RMS.
4. **Band cuts**: multiply by `bands(f)`, then inverse FFT.
5. **Output**: soft-clip above −1 dBFS (tanh knee) and convert to `Int16List`.

Filtering in the FFT domain is circular, so every loop is exactly periodic and the end joins the start with no seam. Normalising before the band cuts gives the EQ-like behaviour in the spec.

**Generators** (`lib/noise/generators.dart`; all produce exactly periodic sources so step 3 adds no seam):

- **True random**: uniform samples in [−1, 1] from OS entropy. It reads `/dev/urandom` in bulk (4 bytes per sample), because `Random.secure()` makes one call per number and is too slow for 1M samples. If reading fails, it falls back to `Random.secure()`. `tilt = 1`.
- **Gaussian**: a seeded xorshift128+ generator with Box–Muller. `tilt = 1`.
- **Perlin**: 1D gradient noise with quintic fade, summed over 4 octaves (lattice ×2 and amplitude ×½ per octave). The base lattice frequency is the centre frequency. The lattice count per loop is `K = max(1, round(N·f_c/fs))`, then 2K, 4K, 8K for the higher octaves, so the lattice tiles the loop exactly. `tilt = 1`; the character comes from the generator.
- **Value**: the same lattice and octaves, with random values at the lattice points and smoothstep interpolation. `tilt = 1`.
- **Blue**: a Gaussian source with `tilt = f^0.5` (+3 dB/octave).
- **Velvet**: one ±1 impulse at a random position in each `fs/2000`-sample cell, zeros elsewhere. `tilt = 1`. The last cell is shorter when `N` isn't a multiple of the cell size, which is inaudible.

**Shaping:**

- `window`: 1 between `lo` and `hi`, then a half-octave raised-cosine skirt in log₂ f down to 0. One octave outside the window is therefore fully zero, well past the required 24 dB.
- `bands`: edges `e_k = lo·(hi/lo)^(k/8)`, k = 0…8. Each band's gain is `level³`: 0 → silent, 0.5 → −18 dB, 1 → unity. This cubic taper feels natural on a fader. Neighbouring gains blend with a raised cosine over ±1/16 of a band (in log f) around each inner edge, which keeps neighbours within 1 dB outside that zone.

The band layout (`lo`, `hi`, the 9 edges, label formatting) lives in `lib/noise/bands.dart` and is used by both the UI labels and the synthesiser, so there is one source of truth.

**Colour presets** (`lib/noise/colour_presets.dart`) are ordinary `NoiseSettings` with a full 10-octave window, centred at 632 Hz, so each band is 1.25 octaves:

- White, Pink, Brown and Grey use True random; Blue and Violet use Blue.
- Band levels set the slope: target dB at each band centre relative to the loudest band, then `level = 10^(dB/60)` (the inverse of the cubic taper).
  - Pink: −3.75 dB per band.
  - Brown: −7.5 dB per band.
  - Violet: Blue algorithm plus +3.75 dB per band.
  - Grey: the inverse A-weighting at the band centres, capped at 20 dB.
- Unit tests check the ±2 dB-at-band-centres requirement.

*Alternatives considered:*

- **Real-time time-domain IIR filtering in native code.** Works, but it wakes the CPU for every audio buffer for hours, which is the main battery cost we are avoiding.
- **Random-walk or time-domain filtered generators.** They don't line up at the loop point, so there would be a click.
- **Colours as a separate "tilt" control.** More controls; the user asked for colours as saved noises.
- **Both channels of equal length with different seeds.** The pair would repeat every 22 s, which is easier to hear.
- **C plus JNI for the FFT, like the reference's `led_analysis.c`.** Faster, but it adds CMake/NDK work and can't be tested with `flutter test`. Synthesis only runs on changes, so Dart's speed is enough.

### 2. Synthesis in background isolates, latest request wins

`lib/noise/fft.dart` is a pure-Dart mixed-radix (2, 3, 5) iterative FFT on `Float64List`, with plans and twiddles cached per isolate per length. The real transform of length `N` uses the `N/2` complex trick: `N_L/2 = 2^19` and `N_R/2 = 15·2^15` are both 2·3·5-smooth.

The controller sends settings to two long-lived worker isolates (`lib/noise/synth_worker.dart`), one per channel. With Multi off, only the left worker runs. In Multi both run in parallel, so the time per change stays about that of one loop. Each worker has a single pending "latest wins" slot, so drags skip intermediate states. Slider drags are also throttled on the Dart side to one request per 100 ms, with a trailing request. The controller only forwards a stereo pair when both halves have the same generation number. Expected time: about 100–250 ms per loop on a mid-range phone, which leaves room in the 500 ms budget.

The finished `Int16List`s (2 MB, plus ≈1.9 MB in Multi) go to Kotlin once over a `MethodChannel` (binary typed-data codec, so a single copy). The same buffers also feed the visualiser (decision 6).

### 3. Playback: `AudioTrack` stream with large buffers; crossfade between tracks

Kotlin `NoiseEngine` (an `object`, registered like `MicCapture`):

- Each loop (or stereo pair) gets its own `AudioTrack`: `MODE_STREAM`, `ENCODING_PCM_16BIT`, mono, or stereo when Multi is on, native sample rate (`AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE`, so nothing is resampled), `USAGE_MEDIA`/`CONTENT_TYPE_MUSIC`, `PERFORMANCE_MODE_POWER_SAVING` (API 26), and a buffer of about 1 s. A feeder thread does blocking `write`s of 250 ms chunks copied from the loop with a wrapping read index, so the process wakes about 4×/s and only copies data. Mono uses `System.arraycopy`. Stereo interleaves the two loops, each with its own wrapping index (`N_L` and `N_R`), which is a trivial loop of ~96k samples per second. A power-saving deep buffer may be larger, which only makes wakeups rarer.
- **Setting change** (including ticking Multi, which switches between a mono and a stereo track): create a new track for the new loop, start it with a `VolumeShaper` fade-in, and fade the old track out with a 250 ms equal-power `VolumeShaper`, then release it. `VolumeShaper` acts at the mixer, so the change is heard immediately even though up to 1 s of old audio is still queued. That is why large buffers and fast changes can coexist.
- **Play/pause**: `VolumeShaper` fade of 150 ms, then `pause()` and the feeder thread parks. Resuming reuses the same track and loop.

*Alternatives considered:*

- **`MODE_STATIC` with `setLoopPoints`.** Zero app wakeups, but 2 MB static buffers fail or skip the deep-buffer path on some devices, and they can't be crossfaded.
- **AAudio/Oboe.** Needs native code, for no gain at these buffer sizes.

### 4. Background service, focus and notification in Kotlin

`NoiseService` is a foreground service with `foregroundServiceType="mediaPlayback"`. It starts on the first play, holds a framework `MediaSession` (no AndroidX media dependency) and a `Notification.MediaStyle` notification with the app name, the active noise name (or "Custom") and a play/pause action. While paused, it calls `stopForeground(STOP_FOREGROUND_DETACH)`: the notification stays with a play action and becomes dismissible, and dismissing it stops the service. While playing, it holds a partial wake lock. Audio is playing anyway, so the device is awake; the lock guards against OEM quirks.

`NoiseEngine` requests `AUDIOFOCUS_GAIN`:

- On `LOSS`, it pauses.
- On `LOSS_TRANSIENT` (calls), it pauses and remembers to resume.
- On `GAIN` after a transient loss, it resumes.

An `ACTION_AUDIO_BECOMING_NOISY` receiver pauses. Every state change is posted on an `EventChannel` (`pshhhhh/events`: `{playing: bool}`), and Dart can ask for it with `state()`, so the UI resyncs after the activity is recreated. Playback state is owned by Kotlin; Dart only mirrors it.

Dart asks for `POST_NOTIFICATIONS` with `permission_handler` on the first play (Android 13+) and plays whatever the answer is.

### 5. Dart app structure (mirrors the reference)

```text
lib/
  main.dart                  // HomePage: IndexedStack(Sound, Visualise, Files) + NavigationBar; TickerMode per tab
  app_controller.dart        // settings, presets, active, playing; persistence; talks to engine + synth worker
  noise/
    noise_settings.dart      // immutable: algorithm, centerHz, windowOct, levels[8], multi; ==, copyWith, toJson/fromJson(clamping)
    algorithm.dart           // enum NoiseAlgorithm { random, gaussian, perlin, value, blue, velvet } with stable ids/labels
    generators.dart          // periodic source generators (urandom, xorshift, Perlin/Value lattice, velvet)
    colour_presets.dart      // White/Pink/Brown/Blue/Violet/Grey starting noises
    bands.dart               // window/band math + Hz formatting
    synth.dart, fft.dart     // pure DSP (mixed-radix FFT)
    synth_worker.dart        // two isolates (L/R), latest-wins, generation-matched pairs
    engine_channel.dart      // MethodChannel/EventChannel wrapper, swappable fake for tests
  transfer.dart              // export JSON encode, import parse/validate/merge (pure)
  ui/ theme.dart, widgets.dart (copied), sound_page.dart, band_sliders.dart,
      presets.dart (adapted _Presets), files_page.dart, visualise_page.dart, spill.dart
shaders/spill.frag
tool/make_icon.dart
```

Persistence uses a single `shared_preferences` key `state` holding `{settings, presets: [{name, settings}], active}`, saved through a 500 ms debounce like the reference. Preset order is kept by storing presets as a list and holding them in an insertion-ordered `Map`. The first launch seeds the example noises. `presetModified` compares `NoiseSettings` by value, the same as the reference.

Vertical band sliders are `RotatedBox(quarterTurns: 3, child: Slider(...))` in an `Expanded` row of 8, with the number above and the Hz range below, so the standard themed `Slider` is reused. The frequency slider runs over `t ∈ [0,1]` with `f = 20·1000^t`.

### 6. Visualiser: Dart pixel field, GPU colouring

- **Pixel field**: a `Float32List` of `W×H` values in 0–1. `W = min(160, ~screenWidthDp/3)` and `H` follows the aspect ratio. The source is a 65 536-sample window of the current loop (`Int16List`, shared with the engine). In Multi, alternate regenerated row bands come from the left and right loops. Samples are mapped `v = clamp(0.5 + s/(5σ), 0, 1)`. Neighbouring samples go into neighbouring pixels row by row, so the spectral character shows as texture: Perlin looks smooth and blobby, Blue looks fine-grained, Velvet looks sparse and speckled.
- **Regeneration**: each frame, pick a random band of rows and a random pool offset, then blend `v ← mix(v, new, 0.6)`, covering about 15–25% of the pixels per frame. New noise is laid over old noise, as the spec describes.
- **Upload**: values go to a `W×H` single-channel RGBA buffer, then `ui.decodeImageFromPixels`. That is tiny (≤160×~300) and cheap.
- **Shader** (`shaders/spill.frag`, `FragmentProgram`): samples the field at the texel centre (snapped in the shader, which gives a crisp pixel look without relying on sampler filtering). Spill colour = a cosine "thin-film" palette `0.5+0.5·cos(2π(t+(0,.33,.67)))` driven by a slowly domain-warped sine field `t(x, y, time)`. Output = `mix(mono(v), spill·(0.35+0.65v), smoothstep(0.15, 0.9, v))`, where `mono` is a ramp between dark and light shades of the golden-brown theme passed as uniforms. A `mono` uniform of 1 forces the monochrome result.
- **Frame loop**: a `Ticker` throttled to 30 fps runs only when `TickerMode` is enabled (Visualise is the current tab), the app lifecycle is `resumed` (`AppLifecycleListener`), and `controller.playing` is true. Otherwise no ticker runs, and the last frame is drawn once with `mono=1`.
- **Tap**: `GestureDetector.onTap` calls `controller.togglePlay()`. The visual state follows `playing` (spec: the visual state always follows playback).
- **Chrome**: `lib/ui/spill.dart` has a Dart port of the palette, `spillColor(phase)`. While Visualise is active and playing, `HomePage` wraps the `NavigationBar` in a `Theme` whose `navigationBarTheme` (background, indicator, icon/label colours) comes from `spillColor` at the shader's current time. Labels and icons are black or white, whichever has more contrast. It is updated by a 10 fps listenable: smooth enough for slow flow and cheaper than 30 fps rebuilds. When paused or on another tab, the normal `flatTheme` is used.

*Alternatives considered:*

- **Full-resolution CPU rendering in Dart.** Far too costly per frame.
- **A pure-shader procedural noise.** Cheaper, but the pixels would no longer "come from the noise", which the spec asks for.

### 7. Files tab: `file_picker` save/pick, pure parser

Export calls `FilePicker.saveFile(fileName: 'pshhhhh-noises.json', bytes: …)` (Android SAF create-document). A `null` result means cancelled. Import calls `FilePicker.pickFiles(type: FileType.any, withData: true)`. `FileType.any` is used because a `json` extension filter is unreliable with Android MIME types. `lib/transfer.dart` returns `({List<(String, NoiseSettings)> noises, List<String> skipped})` or throws `FormatException('This is not a pshhhhh noise file')`. Name conflicts are resolved with "Name (n)". No storage permissions are needed (SAF).

### 8. App identity and icon

- `pubspec` `name: pshhhhh`. `applicationId`/namespace `com.example.pshhhhh` (the user can change it for the Play Store, as in the reference README). `android:label="pshhhhh..."`, `minSdk = 26`.
- The icon is generated by `tool/make_icon.dart` (`package:image`): a void-and-cluster blue-noise threshold map (64×64, tiled), mapped to a 4-tone golden-brown ramp from `ColorScheme.fromSeed(#996515)` tones. It writes `assets/icon/icon.png` (full bleed) and `assets/icon/icon_fg.png` (inset for adaptive icons). `flutter_launcher_icons` then generates mipmaps with `adaptive_icon_background: "#996515"`. The PNGs are committed, so the script is only rerun to change the icon.

## Risks / Trade-offs

- [Dart synthesis is too slow on old phones, so a change takes more than 500 ms] → Time it on device. If it is slow, compute a short `2^17` preview loop first during drags, then the full loop when the drag ends, or use `Float32List`.
- [A ~22 s loop could be heard as repeating by an attentive listener in mono, especially with Velvet] → Multi hides it, because the channels drift apart. `N_L` and `N_R` are constants: `2^21` and `15·2^17` (≈44 s / 41 s) are options if needed. Each settings change also reseeds the noise.
- [Reading 4 MB from `/dev/urandom` for True random is slow or blocked] → Measure it in the synth timing. If needed, read 1 MB of entropy and expand it with a ChaCha20 stream: still cryptographically secure, but not "true" per sample. That deviation needs the user's approval first.
- [Colour presets play quieter than flat noises, because band cuts lower the level by design (Brown ≈ −8 dB)] → Accepted: it follows the EQ-like loudness rule. If it bothers in practice, the presets can use a narrower window instead of deep cuts.
- [The band staircase is audible on the colour presets (1.25-octave steps)] → The ±1/16-band blending smooths the steps. If needed, widen the blend for presets only. That would be a spec change, so ask first.
- [`PERFORMANCE_MODE_POWER_SAVING` or the deep buffer is ignored on some devices, so there are more wakeups] → Behaviour is still correct, and CPU stays low because the feeder only copies data. Check with `adb shell dumpsys cpuinfo` / `top` during screen-off playback, as the spec scenario requires.
- [OEM battery savers kill the foreground service] → Same exposure as any media app. The README notes how to exempt the app.
- [`VolumeShaper` misbehaves on a specific device] → Fall back to a short `setVolume` ramp on a handler, which is less smooth but safe.
- [The visualiser's `decodeImageFromPixels` every frame creates GC churn] → The images are tiny. Dispose the previous image on each frame. If profiling shows jank, upload at 15 fps and animate only the shader's time at 30 fps.
- [The fragment shader fails to compile on a device or renderer] → Catch the `FragmentProgram` load error and fall back to drawing the field with a `CustomPainter` and per-pixel `drawRect` in the Dart palette (slower, but only on such devices).
- [Chrome colours give low text contrast] → Labels and icons always use black or white, whichever has the higher contrast.

## Migration Plan

New app, no migration. Build and install it as described in the reference README (`flutter build apk --release`, signed with the debug key for now). Roll back by uninstalling.

## Open Questions

- Number of Perlin/Value octaves (4) and the Perlin grain-to-centre-frequency ratio (1:1). Tune by ear within the spec's Perlin scenario.
- Which four golden-brown tones the icon uses. Pick them visually from the generated preview.
