# Proposal

## Why

Phone noise generators usually offer a few fixed sounds and drain the battery by synthesising audio non-stop. "pshhhhh..." is a small Android app that lets you shape noise by frequency and save the results, while using very little power during long sessions such as sleep. It also has a visual mode that turns the noise into a moving "gasoline spill" picture. This is a new project. It reuses the framework, structure and flat golden-brown look of the existing `led_music_ble_app`.

## What Changes

- New Flutter app for Android named **pshhhhh...** (package `pshhhhh`), set up like `led_music_ble_app`: Flutter + Material 3 flat theme seeded from golden brown `#996515`, a `ChangeNotifier` app controller, bottom `NavigationBar` with tabs in an `IndexedStack`, `shared_preferences` storage, and native Kotlin code reached over platform channels.
- **Sound tab**, from top to bottom:
  - A play/pause button.
  - Eight vertical band sliders numbered 1–8, from the lowest band to the highest, that cut parts of the spectrum.
  - A horizontal **frequency** slider (centre frequency).
  - A horizontal **window** slider (bandwidth around the centre).
  - A dropdown to choose the noise generator algorithm: True random, Gaussian, Perlin, Value, Blue, Velvet.
  - Next to the dropdown, a **Multi** checkbox. When ticked, the left and right ears each get their own noise (different seeds, same settings). Their loop lengths differ slightly, so the pair doesn't line up again for minutes. When unticked, the same noise plays in both ears.
  - The saved-noises controls.
- **Saved noises**: save the current settings (including Multi) under a name, apply a saved noise, save it again after editing, rename it, and delete it. Saved noises are kept across restarts. Noise colours (White, Pink, Brown, Blue, Violet, Grey) are not algorithms: they come as starting saved noises built from the normal controls.
- **Files tab**: export saved noises to a JSON file and import them again.
- **Visualise tab**: a full-screen picture whose pixels come from the playing noise and are constantly redrawn on top of each other. A flowing oily rainbow, like a gasoline spill, shows through more where pixel values are high and less where they are low (low values stay monochrome). While this tab is shown, the app's own chrome (tab bar background, indicator and icons) slowly shifts through the same colours. Tapping pauses both sound and picture and turns everything monochrome in the app's golden-brown colours. Tapping again resumes.
- **Battery-efficient audio engine**: when settings change, the noise is computed once as a seamless loop. Playback then only copies that loop into the audio output in large blocks. The visualiser runs only while it is visible, the app is in the foreground and sound is playing, at a capped frame rate.
- **Background playback**: noise keeps playing with the screen off or the app in the background. A media notification offers play/pause, and playback pauses for calls or when headphones are unplugged.
- **App identity**: the app label is "pshhhhh..." and the launcher icon is a blue-noise (dither) pattern in golden-brown monochrome.

## Capabilities

### New Capabilities

- `noise-engine`: Generates and plays the noise. Covers the generator algorithms, the centre/window band-pass, the 8 band cuts, mono or Multi stereo output, seamless looping, glitch-free updates while editing, background playback with notification, audio-focus handling and the power-saving behaviour.
- `sound-editor`: The Sound tab layout and controls: play button, 8 vertical band sliders, frequency and window sliders, algorithm dropdown, Multi checkbox, and the value ranges and defaults.
- `noise-presets`: Saved noises: save, save again after edits, apply, rename, delete, unsaved-changes state, the colour noises it starts with, and keeping them across restarts.
- `settings-transfer`: The Files tab: export saved noises to a file and import them, including the file format, validation and name conflicts.
- `noise-visualizer`: The Visualise tab: noise-driven pixel picture, the spill colouring masked by pixel value, the flowing app chrome, tap to pause into monochrome, and its frame-rate and visibility limits.
- `app-identity`: App name, launcher icon, theme, and tab structure shared by the whole app.

### Modified Capabilities

<!-- None: this is a new project with no existing specs. -->

## Impact

- New code in `c:\Users\Tofa\source\PetProjects\noise_generator_app` (Flutter project, Android only). Nothing in `led_music_ble_app` changes; it is only used as a template.
- Dependencies (same family as the reference app): `shared_preferences`, `file_picker`, `permission_handler` (notification permission on Android 13+); dev: `flutter_lints`, `flutter_launcher_icons`, and `image` for generating the icon.
- Native Android code (Kotlin only): an audio player built on `AudioTrack`, and a foreground media service with a MediaSession notification. Noise loops are computed in Dart in a background isolate, so the DSP can be unit-tested on the PC.
- Android permissions: `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `POST_NOTIFICATIONS`, `WAKE_LOCK`.
- A Flutter fragment shader asset for the visualiser.
- iOS, desktop and web are out of scope.
