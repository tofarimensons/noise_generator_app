# Spec Delta

## Purpose

The Sound tab where the user shapes the noise: play button, 8 band sliders, frequency and window sliders, the generator algorithm and the Multi (stereo) choice. Every change is heard immediately.

## ADDED Requirements

### Requirement: Sound tab layout
From top to bottom, the Sound tab SHALL show: the play/pause button; a row of 8 vertical band sliders numbered 1 to 8 from left (lowest) to right (highest); the horizontal frequency slider; the horizontal window slider; the algorithm dropdown with the Multi checkbox beside it; and the saved-noises controls. The tab SHALL scroll when it does not fit the screen.

#### Scenario: Order on screen
- **WHEN** the user opens the Sound tab
- **THEN** the controls appear in this order from top to bottom: play button, band sliders 1–8, frequency slider, window slider, algorithm dropdown and Multi checkbox, saved noises

### Requirement: Play button
The play button SHALL start the noise when paused and pause it when playing, and its icon SHALL always match the real playback state, including changes made from the notification or caused by interruptions.

#### Scenario: Toggle
- **WHEN** the user taps the play button while the noise is paused
- **THEN** the noise starts and the button changes to a pause icon

#### Scenario: State from outside
- **WHEN** the noise is paused from the notification and the user returns to the app
- **THEN** the button shows the play icon

### Requirement: Band sliders
Each of the 8 vertical sliders SHALL set its band's level from 0% (bottom, fully cut) to 100% (top, unchanged), defaulting to 100%. Each slider SHALL show its number and the frequency range of its band for the current window, and the ranges SHALL update while the frequency or window slider moves.

#### Scenario: Labels follow the window
- **WHEN** the centre is 1000 Hz and the width is 8 octaves
- **THEN** slider 1 is labelled about 63–125 Hz and slider 8 about 8–16 kHz

#### Scenario: Cutting a band
- **WHEN** the user drags slider 4 to the bottom
- **THEN** slider 4 shows 0% and band 4 can no longer be heard in the noise

### Requirement: Frequency slider
The horizontal frequency slider SHALL set the centre frequency from 20 Hz to 20 kHz on a logarithmic scale, defaulting to 632 Hz (the geometric middle of the audible range), and SHALL show the value in Hz or kHz.

#### Scenario: Log scale
- **WHEN** the slider thumb is in the middle of the track
- **THEN** the centre frequency shown is about 632 Hz

### Requirement: Window slider
The horizontal window slider SHALL set the window width from 0.5 to 10 octaves in 0.1-octave steps, defaulting to 10 octaves (the full audible range). It SHALL show the width and the resulting low–high frequency range after clipping.

#### Scenario: Range shown
- **WHEN** the centre is 1000 Hz and the width is 2 octaves
- **THEN** the slider shows "2.0 oct" and a range of about 500 Hz – 2 kHz

### Requirement: Algorithm dropdown
A dropdown below the horizontal sliders SHALL list every noise generator algorithm by name: True random, Gaussian, Perlin, Value, Blue and Velvet. The default is True random.

#### Scenario: Choosing an algorithm
- **WHEN** the user picks "Perlin" from the dropdown
- **THEN** the dropdown shows "Perlin" and the noise changes to Perlin noise

### Requirement: Multi checkbox
A "Multi" checkbox beside the algorithm dropdown SHALL switch between one noise in both ears (unticked, the default) and two independent noises, one per ear (ticked).

#### Scenario: Ticking Multi
- **WHEN** the user ticks Multi while noise plays
- **THEN** the checkbox shows ticked and the left and right ears start hearing different noises, without a click

#### Scenario: Unticking Multi
- **WHEN** the user unticks Multi
- **THEN** both ears hear the same noise again

### Requirement: Live changes and persistence
Every control change SHALL apply to the sound immediately, including while the noise is paused, so it plays with the new settings on the next start. The current settings SHALL be restored after the app restarts.

#### Scenario: Restart
- **WHEN** the user sets band 2 to 30%, the window to 3 octaves and ticks Multi, then closes and reopens the app
- **THEN** band 2 is at 30%, the window is at 3 octaves and Multi is ticked
