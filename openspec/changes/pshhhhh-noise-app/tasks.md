# Tasks

## 1. Project scaffold (copied from led_music_ble_app)

- [x] 1.1 Run `flutter create --platforms android --org com.example --project-name pshhhhh .` in `noise_generator_app` (with the Flutter SDK from `C:\Users\Tofa\source\tools\Flutter\flutter`). Verify `lib/main.dart`, `android/` and `pubspec.yaml` exist and `openspec/` is untouched.
- [x] 1.2 Align `pubspec.yaml` with the reference: `sdk: ^3.13.5`, version `1.0.0+1`; deps `shared_preferences`, `file_picker`, `permission_handler`; dev deps `flutter_lints`, `flutter_launcher_icons`, `image`; `flutter: shaders: [shaders/spill.frag]`. Copy `analysis_options.yaml` and `.gitignore`. Verify `flutter pub get` succeeds.
- [x] 1.3 Configure Android like the reference `android/app/build.gradle.kts`: namespace/applicationId `com.example.pshhhhh`, `minSdk = 26`, Java/Kotlin 17, release signed with the debug key. In `AndroidManifest.xml`: `android:label="pshhhhh..."` and permissions `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `POST_NOTIFICATIONS`, `WAKE_LOCK`. Verify `flutter build apk --debug` succeeds.
- [x] 1.4 Copy `lib/ui/theme.dart` (`flatTheme`, `goldenBrown`) and the needed widgets (`SectionTitle`, `LabeledSlider`, `NameDialog`) from the reference into `lib/ui/`. Verify `flutter analyze` is clean.

## 2. Sound model and band math (pure Dart)

- [x] 2.1 Add `lib/noise/algorithm.dart` (enum with stable ids `random|gaussian|perlin|value|blue|velvet`, labels True random / Gaussian / Perlin / Value / Blue / Velvet, `fromId`) and `lib/noise/noise_settings.dart` (immutable algorithm, centerHz, windowOct, levels[8], multi; value `==`/`hashCode`, `copyWith`, `toJson`, `fromJson` that clamps to 20–20000 Hz, 0.5–10 oct and 0–1, with `multi` defaulting to false when missing; defaults True random / 632 Hz / 10 oct / all 1.0 / multi off). Verify with `test/noise_settings_test.dart` (round trip including multi, equality, clamping, missing multi → false).
- [x] 2.2 Add `lib/noise/bands.dart`: window `lo/hi` with clipping to 20 Hz and Nyquist, 9 log-spaced band edges, the log frequency-slider mapping `f = 20·1000^t`, and Hz/kHz label formatting. Verify with `test/bands_test.dart` using the spec values (1000 Hz / 1 oct → ≈707–1414; 20 Hz / 4 oct → 20–80; 1000 Hz / 8 oct → band 1 ≈63–125 Hz, band 8 ≈8–16 kHz; t=0.5 → ≈632 Hz; 1000 Hz / 2 oct → "500 Hz – 2 kHz").

## 3. Noise synthesis (pure Dart, isolates)

- [x] 3.1 Implement `lib/noise/fft.dart`: a mixed-radix (2, 3, 5) iterative complex FFT plus a real-FFT wrapper using the N/2 trick, with plans and twiddles cached per length. Verify with `test/fft_test.dart` for n = 2^12 and n = 15·2^8: forward then inverse recovers random input to 1e-9, a pure sine lands in the expected bin, and a length with a factor 7 is rejected.
- [x] 3.2 Implement `lib/noise/generators.dart`, which fills a loop of length n with each algorithm:
  - True random: bulk `/dev/urandom` read with a `Random.secure()` fallback, uniform [−1, 1]
  - Gaussian: xorshift128+ with Box–Muller
  - Perlin and Value: 4-octave lattices with integer lattice counts `K = max(1, round(n·f_c/fs))`, 2K, 4K, 8K, so they tile the loop
  - Velvet: one impulse per `fs/2000` cell

  Blue uses the Gaussian source plus the +3 dB/oct tilt in the synthesiser. Verify with `test/generators_test.dart`: each generator's output wraps around (Perlin/Value: the value at n equals the value at 0, i.e. the lattice is periodic); Gaussian is reproducible with the same seed and different with another seed; True random reads from the injected entropy source (a fake in tests), and the fallback works when the file is missing; velvet has ≈2000 impulses/s.
- [x] 3.3 Implement `lib/noise/synth.dart` (`synthesize(settings, sampleRate, n, seed) → Int16List`). It generates the source with the chosen generator, applies tilt × window × normalisation to −18 dBFS RMS, then the cubic band gains with ±1/16-band raised-cosine blends, then the inverse FFT, a tanh soft clip above −1 dBFS and Int16 conversion. Verify with `test/synth_test.dart` using small n (2^16 and 15·2^12), measuring band energies from an FFT of the output:
  - Gaussian and True random flat ±2 dB per octave over 100 Hz–10 kHz
  - Blue +3 dB/oct ±2 dB
  - Perlin at 200 Hz: ≥10 dB more energy below 400 Hz than above 3.2 kHz, relative to True random
  - 1 kHz / 1 oct window: ≥24 dB down one octave outside
  - band 3 at 0 → ≥48 dB down, other bands within 1 dB
  - True random vs Perlin RMS within 1 dB
  - no sample at ±32767
  - velvet ≈2000 impulses/s at the full window
  - loop seam: the jump between the last and first sample is no bigger than typical neighbouring-sample jumps
- [x] 3.4 Implement `lib/noise/synth_worker.dart`: two long-lived isolates (left length `N_L = 2^20`, right length `N_R = 15·2^16`), each with a single pending "latest wins" slot, returning `Int16List` results with a generation number; with Multi off only the left one runs; the pair is released only when both generations match. Verify with `test/synth_worker_test.dart`: 10 rapid requests produce at most 2 computations per worker; the last result matches the last request; in Multi the L/R results have different content, lengths `N_L`/`N_R` and a correlation below 0.05; and `lcm(N_L, N_R)/48000 ≥ 300 s`.
- [x] 3.5 Implement `lib/noise/colour_presets.dart` (White, Pink, Brown, Grey on True random; Blue, Violet on Blue; 632 Hz / 10 oct; band levels from target dB via `level = 10^(dB/60)`). Verify with `test/colour_presets_test.dart`: synthesising each preset (small n) gives band-centre levels within ±2 dB of the ideal slope (Pink −3, Brown −6, Blue +3, Violet +6 dB/oct; White flat; Grey inverse A-weighting capped at 20 dB).

## 4. Native audio engine and background service (Kotlin)

- [ ] 4.1 Implement `NoiseEngine.kt`: the `pshhhhh/engine` MethodChannel (`setLoop(left: Int16List, right: Int16List?, name)`, `play`, `pause`, `state`, `sampleRate`) and the `pshhhhh/events` EventChannel (`{playing}`). Use one `AudioTrack` per loop or stereo pair (MODE_STREAM, PCM16, mono, or stereo when `right` is given, native rate, USAGE_MEDIA, PERFORMANCE_MODE_POWER_SAVING, ~1 s buffer) with a feeder thread writing 250 ms chunks. Mono copies from one wrapping index; stereo interleaves L/R, each with its own wrapping index over its own length. Register it in `MainActivity.configureFlutterEngine`. Verify on the phone with a temporary debug call that sets a loop and plays: continuous noise with no clicks for 5 minutes, in both mono and stereo; in stereo the ears clearly hear different noise.
- [ ] 4.2 Add `VolumeShaper` fades: 150 ms play/pause, and a 250 ms crossfade old track → new track on `setLoop` while playing, releasing the old track afterwards. Verify on the phone: rapidly calling `setLoop` 20 times while playing, alternating mono and stereo, gives no clicks or gaps, and pausing fades out within 300 ms.
- [ ] 4.3 Implement `NoiseService.kt`, a foreground service (`mediaPlayback`), and declare it in the manifest. It holds a framework `MediaSession` and a `Notification.MediaStyle` notification (app name, noise name, play/pause action), keeps a partial wake lock while playing, and calls `stopForeground(DETACH)` on pause; dismissing the notification stops the service. Verify on the phone: playback continues with the screen off and after swiping the app from recents, and the notification's pause/play works.
- [ ] 4.4 Add audio focus (`AUDIOFOCUS_GAIN`; pause on loss, pause+resume on transient loss) and an `ACTION_AUDIO_BECOMING_NOISY` receiver. Verify on the phone: an incoming call (or starting another music app) pauses, and unplugging headphones or disconnecting a BT speaker pauses with no automatic resume.
- [x] 4.5 Add `lib/noise/engine_channel.dart`, a Dart wrapper with an abstract interface and a fake for tests. Verify with `flutter analyze`; tests in group 5 use the fake.

## 5. App controller and persistence

- [x] 5.1 Implement `lib/app_controller.dart` (ChangeNotifier, modelled on the reference): current `NoiseSettings`, an ordered `presets` map, `activePreset`, `presetModified`, and `playing` mirrored from engine events. `setSettings` throttles synth requests to 100 ms with a trailing request and forwards each finished loop (or matched L/R pair when Multi is on) to the engine. `togglePlay` asks for the POST_NOTIFICATIONS permission on the first play and plays regardless of the answer. On startup, resync `state()` from the engine. Verify with `test/app_controller_test.dart` using the fake engine/synth: a settings change sends a loop, ticking Multi sends a stereo pair and unticking a mono loop, toggling changes `playing`, and an engine event updates `playing`.
- [x] 5.2 Add preset operations (`savePreset`, `saveAsNewName` suggestion "My noise", "My noise 2"…, `applyPreset`, `renamePreset`, `deletePreset`) with the spec semantics (rename keeps position and active; delete clears active but keeps settings; duplicate names refused). Verify with tests in `test/app_controller_test.dart` covering each noise-presets scenario.
- [x] 5.3 Add persistence: a single `state` JSON key in `shared_preferences` with a 500 ms debounced save, and on first launch the colour noises from `colour_presets.dart` (White, Pink, Brown, Blue, Violet, Grey, in that order) with no active noise; deleted ones are not re-seeded. Verify with tests using `SharedPreferences.setMockInitialValues`: restart restores settings, presets, order and active; first launch seeds the six colours in order; after deleting "Violet" and restarting, it is not back.

## 6. Sound tab UI

- [x] 6.1 Build `lib/main.dart` `HomePage` like the reference: `IndexedStack` of Sound / Visualise / Files, each wrapped in `TickerMode(enabled: index == tab)`, and a `NavigationBar` under a `Divider`, opening on Sound. Verify with a widget test that three tabs exist in order and that state is kept when switching.
- [x] 6.2 Build `lib/ui/sound_page.dart`, top to bottom:
  - a large play/pause button bound to `controller.playing`
  - `band_sliders.dart`: 8 `RotatedBox` sliders with number, % value and Hz range from `bands.dart`
  - a log frequency `LabeledSlider`
  - a window `LabeledSlider` (0.5–10, 95 divisions) showing "x.x oct" and the clipped range
  - an algorithm `DropdownButton` with a "Multi" `Checkbox` beside it in one row, all inside a scroll view

  Verify with `test/sound_page_test.dart`: widget order, the button icon follows `playing`, dragging the band 4 slider sets level 0, labels update when the window changes, the dropdown lists the 6 algorithms, and ticking Multi sets `multi` true.
- [x] 6.3 Adapt the reference `_Presets` into `lib/ui/presets.dart` (chips, long-press sheet with Apply / Update with current settings / Rename / Delete, a delete confirmation, "Save "X"" when modified, "Save as new" with `NameDialog` and the "This name is already used" check) and place it under the dropdown. Verify with a widget test: save as new → chip appears and is selected; move a slider → "Save "…"" appears; rename and delete flows.
- [ ] 6.4 Run on the phone and verify by ear: algorithms differ as expected, narrowing the window and cutting bands is audible, dragging is click-free, and the sound updates within ~0.5 s of release. Fix and record any tuning (skirt width, taper) in `design.md`.

## 7. Files tab (export/import)

- [x] 7.1 Implement `lib/transfer.dart`: `encodeExport(noises)` (`{"app":"pshhhhh","version":1,"noises":[…]}`, algorithm by id, 8 levels, `multi`) and `parseImport(text)`, which rejects non-JSON, a missing marker or a newer version with "This is not a pshhhhh noise file", skips entries with no name or an unknown algorithm with reasons, and clamps numbers. Add `mergeImported(existing, imported)` for "Name (n)" conflicts. Verify with `test/transfer_test.dart` covering every settings-transfer scenario (round trip including multi, missing multi → off, duplicate → "Rain (2)", "purple" skipped, 50000 Hz → 20000, 1.5 → 1.0, text file rejected).
- [ ] 7.2 Build `lib/ui/files_page.dart`: a checkbox list of saved noises (all ticked by default; checkbox state lives in the page state, so it survives tab switches), Export (disabled when none ticked) via `FilePicker.saveFile(fileName: 'pshhhhh-noises.json', bytes:)`, Import via `FilePicker.pickFiles(type: FileType.any, withData: true)`, and SnackBars "Exported N noises", "Imported N noises" plus any skipped reasons. Cancelling does nothing. Import must not change the current settings or the active noise. Verify with a widget test using a fake picker, and on the phone export to Downloads and import the file back.

## 8. Visualise tab

- [x] 8.1 Write `shaders/spill.frag`: uniforms for size, grid size, time, mono, and the dark/light golden-brown tones, plus the field sampler. It snaps to texel centres, uses a cosine thin-film palette over a slow domain-warped field, and outputs `mix(mono(v), spill·(0.35+0.65v), smoothstep(0.15,0.9,v))`, fully mono when `mono=1`. Add `lib/ui/spill.dart` with the matching Dart `spillColor(phase)` and `onSpillColor` (black/white by contrast). Verify `flutter build apk --debug` compiles the shader and `test/spill_test.dart` checks the palette range and that `onSpillColor` contrast is ≥4.5:1.
- [x] 8.2 Implement the pixel field in `lib/ui/visualise_page.dart`: grid width ≤160 from screen width, values from a 65 536-sample window of the current loop (`v = clamp(0.5 + s/(5σ))`; in Multi, alternate row bands from the left and right loops), and each frame a random row band blended with `mix(v, new, 0.6)`, uploaded via `decodeImageFromPixels` and disposing the previous image. Put the field update in a testable class. Verify with `test/pixel_field_test.dart`: after one step 10–40% of pixels change and values stay in 0–1; Perlin input gives higher neighbour correlation than True random; with two pools, both are used.
- [x] 8.3 Add the frame loop and power limits: a `Ticker` throttled to 30 fps, running only when `TickerMode` is enabled, the lifecycle is `resumed` and `controller.playing`; otherwise it draws one frozen frame with `mono=1`. Tapping calls `togglePlay()`. Verify with a widget test using the fake engine: no frames are scheduled when not playing or when the tab is hidden; a tap toggles playing.
- [ ] 8.4 Add the flowing chrome: while Visualise is active and playing, `HomePage` wraps the `NavigationBar` in a `Theme` built from `spillColor` at the visualiser's time, updated at 10 fps. Otherwise it uses the normal `flatTheme`. Verify on the phone: the tab bar colours drift slowly and stay readable, tapping turns the picture and tab bar golden-brown monochrome and pauses the sound, tapping again resumes, and switching tabs restores the normal theme immediately.
- [x] 8.5 Add a shader-load failure fallback (a `CustomPainter` drawing the grid with the Dart palette). Verify with a widget test that forces the load to fail and checks the page still renders.

## 9. App identity (name and icon)

- [x] 9.1 Write `tool/make_icon.dart` (`package:image`): a void-and-cluster 64×64 blue-noise threshold map, tiled and mapped to a 4-tone golden-brown ramp, writing `assets/icon/icon.png` (1024², full bleed) and `assets/icon/icon_fg.png` (with inset). Run `dart run tool/make_icon.dart` and view the PNGs to verify a fine, even grain in golden-brown shades only.
- [ ] 9.2 Configure `flutter_launcher_icons` (android only, `adaptive_icon_background: "#996515"`, foreground `icon_fg.png`) and run `dart run flutter_launcher_icons`. Verify on the phone: the launcher shows "pshhhhh..." with the blue-noise icon, and the notification shows "pshhhhh...".

## 10. Documentation and integration checks

- [x] 10.1 Write `README.md` modelled on the reference: what the app does, Flutter/Android SDK setup (point to the same Flutter path), `flutter run`/`flutter test`/`flutter build apk --release`, how to use each tab, how to regenerate the icon, and how to exempt the app from OEM battery optimisation. Verify each listed command runs as written.
- [x] 10.2 Run `flutter analyze` and `flutter test`. Verify both pass with no issues.
- [ ] 10.3 Power check on the phone: release build, play with the screen off for 10 minutes, and record the app's CPU with `adb shell top -b -n 1 | findstr pshhhhh` (or `dumpsys cpuinfo`). Verify it is under 1% and note the result in the README.
- [ ] 10.4 End-to-end pass on the phone through every spec scenario that can't be unit-tested (background playback, notification, call interruption, headphones, visualiser look and tap, export/import between two installs, light and dark mode). Verify each scenario and note any deviation.
