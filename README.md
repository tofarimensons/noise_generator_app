# pshhhhh...

An Android noise generator that's easy on the battery, with a visual mode
that turns the noise into a moving gasoline-spill picture.

- **Sound tab:** shape the noise with 8 vertical sliders that cut parts of
  the sound (lowest on the left, highest on the right) and one **frequency
  window** slider whose two thumbs set its low and high end. No numbers: the
  slider positions are the settings. Save what you like as named noises,
  then update, rename or delete them. The classic colours (White, Pink,
  Brown, Blue, Violet, Grey) come as starting noises.
- **Visualise tab:** the playing noise drawn as pixels over the whole screen
  above the tab bar, with a flowing palette showing through where values are
  high. The tab bar flows through the same colours. Tap to pause sound and
  picture (everything turns brass monochrome); tap again to resume.
- **Files tab:** export the noises you tick to a JSON file, and import them
  again on this or another phone.
- **Settings tab:** the generator **algorithm** (True random, Gaussian,
  Perlin, Value, Blue or Velvet) and **Mono / Stereo** (two independent
  noises, one per ear), both saved with each noise; and the visualiser's
  **palette** (Oil, Brass, Ember, Verdigris, Copper, Aurora).
- Keeps playing with the screen off. A notification offers play/pause.
  Playback pauses for calls and when headphones or a Bluetooth speaker
  disconnect.

Android 8.0 (API 26) or newer. Other platforms aren't supported.

The project layout follows the LED Music app
(`led_control_esp32/phone_app/led_music_ble_app`). The look is dark academia /
steampunk: brown-black, dirty bronze and golden brown, serif type, and a
static pixel texture behind the pages (`lib/ui/theme.dart`,
`lib/ui/backdrop.dart`).

---

## 1. Setup

Same as the LED Music app (see its README for the details):

- **Flutter** is at `C:\Users\Tofa\source\tools\Flutter\flutter`; its `bin`
  folder must be on PATH.
- **Android SDK:** install Android Studio, then accept the licences with
  `flutter doctor --android-licenses`.
- **Phone:** turn on USB debugging and check that `flutter devices` lists it.

## 2. Run while developing

From this folder:

```powershell
flutter pub get      # download packages
flutter run          # build, install and start a debug version
flutter analyze      # static checks
flutter test         # unit and widget tests, on the PC
```

Changes to Kotlin code, `AndroidManifest.xml` or the shader need a full
`flutter run` again; hot reload covers Dart only.

## 3. Build an installer

```powershell
flutter build apk --release
```

This writes `build\app\outputs\flutter-apk\app-release.apk`. Install it with
`adb install -r build\app\outputs\flutter-apk\app-release.apk`, or copy it to
the phone and open it. Release builds are signed with the debug key, as in the
LED Music app. Its README explains how to set up your own key.

Raise the `+1` build number in `pubspec.yaml` for every release you install.

## 4. How it works

### Sound

When a setting changes, the app computes one **loop** of noise and hands it
to Android's audio output. Playing then only copies that loop into the output
in quarter-second chunks, so the phone does almost nothing during long
sessions.

1. **Generate** a source loop with the chosen algorithm (`lib/noise/generators.dart`).
   Every generator is periodic over the loop length, so the loop has no seam.
   - True random reads OS entropy from `/dev/urandom`.
   - Perlin and Value use a lattice whose grain follows the frequency slider.
2. **Shape it in the frequency domain** (`lib/noise/synth.dart`, `lib/noise/fft.dart`):
   - Apply the window: full level inside it, a half-octave raised-cosine
     fall-off outside it, and nothing below 20 Hz.
   - Normalise to −18 dBFS.
   - Apply the 8 band cuts: a slider level *l* gives a gain of *l*³.
   - Soft-clip below −1 dBFS.
3. **Run in the background**: synthesis runs in two background isolates
   (`lib/noise/synth_worker.dart`). Slider drags are throttled and only the
   latest request is computed.
4. **Stereo**: the left loop is 2²⁰ samples (≈21.8 s) and the right one is
   15·2¹⁶ (≈20.5 s). The pair only lines up again after about 5.5 minutes.
5. **Playback in Kotlin** (`android/app/src/main/kotlin/com/example/pshhhhh/`):
   - `NoiseEngine.kt` plays the loop on an `AudioTrack` in power-saving mode
     with about a 1 s buffer. It crossfades to a new loop with
     `VolumeShaper`s, and handles audio focus and headphones being unplugged.
   - `NoiseService.kt` is the foreground media service and notification.

### Visualiser

`lib/ui/pixel_field.dart` keeps a coarse grid of values (at most 160 cells
across) taken from the playing loop. Each frame lays fresh noise over a
random band of rows. `shaders/spill.frag` colours the grid: brass
monochrome for low values, the chosen cosine palette (a + b·cos(2π(c·t + d)),
see `SpillPalette` in `lib/ui/spill.dart`) flowing over the high ones.
It runs at no more than 30 fps, only while the tab is shown, the app is in
the foreground and noise is playing.

### Icon

`tool/make_icon.dart` dithers a radial glow with void-and-cluster blue noise
into four golden-brown tones. To change it:

```powershell
dart run tool/make_icon.dart          # writes assets/icon/icon.png
dart run flutter_launcher_icons       # makes the Android launcher icons
```

## 5. Battery tips

Some phone makers stop background apps aggressively, even media apps. If the
noise stops after a while with the screen off, go to **Settings → Apps →
pshhhhh... → Battery** and choose **Unrestricted** (the name varies by
phone). See <https://dontkillmyapp.com> for your model.

To check the app's own CPU use during screen-off playback (with the phone
on USB):

```powershell
adb shell top -b -n 1 | findstr pshhhhh
```
