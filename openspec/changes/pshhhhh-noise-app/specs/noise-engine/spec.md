# Spec Delta

## Purpose

Generates and plays shaped noise from the current sound settings. It plays smoothly while settings change, keeps playing in the background, and uses as little battery as possible.

## ADDED Requirements

### Requirement: Noise generator algorithms
The engine SHALL offer these generators: True random (independent samples from the OS secure random source, flat spectrum), Gaussian (pseudo-random, normally distributed, flat spectrum), Perlin (smooth gradient noise, 4 layered octaves, grain at the centre frequency), Value (smoothly joined random values, grain at the centre frequency), Blue (+3 dB/octave, little low-frequency energy) and Velvet (about 2000 sparse ±1 impulses per second).

#### Scenario: True random is flat
- **WHEN** True random plays with the full window and all bands at 100%
- **THEN** its level is the same in every octave between 100 Hz and 10 kHz, within ±2 dB

#### Scenario: True random uses the secure source
- **WHEN** a True random loop is generated
- **THEN** every sample comes from the operating system's cryptographically secure random source, not from a seeded pseudo-random generator

#### Scenario: Perlin follows the frequency slider
- **WHEN** Perlin plays with the centre at 200 Hz and the full window, compared with True random at the same settings
- **THEN** Perlin has at least 10 dB more energy below 400 Hz than above 3.2 kHz, relative to True random

#### Scenario: Blue rises
- **WHEN** Blue plays with the full window and all bands at 100%
- **THEN** its level rises by about 3 dB per octave, within ±2 dB between 100 Hz and 10 kHz

#### Scenario: Velvet is sparse
- **WHEN** Velvet is selected with the full window and all bands at 100%
- **THEN** the noise is made of separate impulses at random positions, about 2000 per second, rather than continuous noise

### Requirement: Frequency window
The engine SHALL band-pass the noise to a window defined by a centre frequency and a width in octaves. The window spans from centre ÷ 2^(width/2) to centre × 2^(width/2), clipped to 20 Hz and to the highest frequency the output can play. Outside the window, the level SHALL fall smoothly, without audible ringing.

#### Scenario: Narrow window
- **WHEN** the centre is 1000 Hz and the width is 1 octave
- **THEN** content between about 707 Hz and 1414 Hz passes at full level, and content one octave or more outside that range is at least 24 dB lower

#### Scenario: Window clipped at the edges
- **WHEN** the centre is 20 Hz and the width is 4 octaves
- **THEN** the window runs from 20 Hz to 80 Hz, and nothing below 20 Hz is produced

### Requirement: Eight band cuts
The engine SHALL split the current window into 8 equal bands on a logarithmic frequency scale, numbered 1 (lowest) to 8 (highest), and scale each band by its level from 0% to 100%. At 100% a band is unchanged; at 0% it is removed (at least 48 dB lower). Neighbouring bands SHALL blend smoothly at their shared edge.

#### Scenario: Cutting one band
- **WHEN** band 3 is set to 0% and all other bands are at 100%
- **THEN** content in band 3's frequency range is at least 48 dB lower than with band 3 at 100%, and bands 1–2 and 4–8 keep their level within 1 dB, except within 1/8 of a band of band 3's edges

#### Scenario: Bands follow the window
- **WHEN** the centre or width changes
- **THEN** all 8 bands move and stretch to divide the new window, and each keeps its own level

### Requirement: Consistent loudness
The engine SHALL normalise each algorithm and window setting to the same target loudness before the band cuts are applied. Cutting bands then lowers the overall level, as on an equaliser, and does not raise the other bands. The output SHALL never clip.

#### Scenario: Changing algorithm keeps loudness
- **WHEN** the algorithm changes from True random to Perlin with all bands at 100%
- **THEN** the overall RMS level stays within 1 dB of what it was

#### Scenario: Cutting bands lowers level
- **WHEN** bands 5–8 are set to 0%
- **THEN** the overall level goes down, and bands 1–4 stay at the same level

#### Scenario: No clipping
- **WHEN** any combination of settings plays
- **THEN** no output sample reaches full scale

### Requirement: Mono and Multi output
With Multi off, the engine SHALL play one noise, identical in both channels. With Multi on, it SHALL play two independent noises with different seeds and the same settings, one per channel. The two channels' loops SHALL differ in length by 3–10%, so that the left/right pair only repeats after at least 5 minutes. Turning Multi on or off SHALL crossfade without a click or gap.

#### Scenario: Independent channels
- **WHEN** Multi is on
- **THEN** the left and right channels are different noises, with a correlation between them below 0.05, and the same level within 0.5 dB

#### Scenario: Mono
- **WHEN** Multi is off
- **THEN** the left and right channels are identical

#### Scenario: Loops drift apart
- **WHEN** Multi is on and noise plays for 5 minutes
- **THEN** the combination of left and right never repeats an earlier combination during that time, even though each channel loops

#### Scenario: Toggling while playing
- **WHEN** the user ticks Multi while noise plays
- **THEN** the sound crossfades to stereo within 500 ms, with no click or gap

### Requirement: Seamless continuous playback
The engine SHALL play the noise without end and without any audible repeat point, click or gap.

#### Scenario: Long playback
- **WHEN** noise plays for an hour without changes
- **THEN** there are no clicks, gaps or audible jumps at any point

### Requirement: Glitch-free setting changes
When settings change during playback, the engine SHALL switch to the new sound within 500 ms of the last change, with a crossfade and no click or gap. If changes come faster than it can compute, it SHALL skip the intermediate states and play the latest one.

#### Scenario: Dragging a slider
- **WHEN** the user drags the frequency slider continuously for 3 seconds while noise plays
- **THEN** playback never stops or clicks, and within 500 ms of releasing the slider the sound matches the final value

### Requirement: Play and pause
The engine SHALL start and stop playback on request, fading in and out over at most 300 ms to avoid clicks. Pausing SHALL stop all audio processing, so a paused engine uses no CPU.

#### Scenario: Pausing
- **WHEN** the user pauses
- **THEN** the sound fades out within 300 ms and the engine stops processing audio until playback resumes

### Requirement: Background playback with notification
While noise plays, it SHALL continue with the screen off and with the app in the background or swiped away from recents. A media notification SHALL show the app name and current noise name and offer play/pause, and remain until playback is stopped from it. On Android 13 and later, the app SHALL ask for notification permission the first time playback starts, and SHALL play even if that permission is refused.

#### Scenario: Screen off
- **WHEN** noise is playing and the screen turns off
- **THEN** the noise keeps playing until the user pauses it

#### Scenario: Pause from notification
- **WHEN** the user taps pause in the notification
- **THEN** the noise pauses, the app's play button shows the paused state the next time it is seen, and the notification offers play

#### Scenario: Notification permission refused
- **WHEN** the user refuses notification permission and then starts playback
- **THEN** the noise plays and keeps playing in the background

### Requirement: Audio interruptions
The engine SHALL pause when another app takes audio focus permanently or for a call, or when headphones or a Bluetooth audio device disconnect. It SHALL resume by itself only after a temporary focus loss that ends.

#### Scenario: Incoming call
- **WHEN** a phone call starts while noise plays
- **THEN** the noise pauses, and it resumes when the call ends

#### Scenario: Headphones unplugged
- **WHEN** wired headphones are unplugged while noise plays
- **THEN** the noise pauses and does not resume until the user presses play

### Requirement: Low power use
While playing with the screen off, the engine SHALL do no noise synthesis. It SHALL only feed already-computed audio to the output, and its app process SHALL wake no more often than about 4 times per second. Noise SHALL be computed only when settings change.

#### Scenario: Idle playback
- **WHEN** noise plays with the screen off for 10 minutes without changes
- **THEN** the app's CPU time during that period is under 1% of one core, measured with Android's per-process CPU statistics
