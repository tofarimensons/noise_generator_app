# Spec Delta

## Purpose

The Visualise tab turns the playing noise into a constantly changing picture. Its pixels come from the noise and are masked with a flowing gasoline-spill rainbow, and the app's own chrome takes on the same colours. Tapping pauses everything into the app's monochrome look.

## ADDED Requirements

### Requirement: Noise-driven pixels
The Visualise tab SHALL fill the area above the tab bar with a picture made of visible square pixels. Each pixel's value from 0 to 1 SHALL come from samples of the noise currently selected, so the algorithm and frequency settings change its texture. With Multi on, the pixels SHALL take samples from both channels.

#### Scenario: Settings shape the picture
- **WHEN** the algorithm changes from True random to Perlin while the tab is shown
- **THEN** the pixel pattern visibly changes character within one second

### Requirement: Constant regeneration on top
While running, the picture SHALL keep regenerating. Each frame, new noise values are drawn over a random part of the pixels and blended with their previous values. The picture therefore changes continuously instead of being replaced all at once.

#### Scenario: Continuous change
- **WHEN** the tab is shown and noise plays for 2 seconds
- **THEN** the picture changes every frame, and no two consecutive frames are completely different or completely identical

### Requirement: Spill colouring masked by pixel value
Each pixel's colour SHALL mix the app's monochrome golden-brown colour with an iridescent, gasoline-spill rainbow that flows slowly over the screen. Pixels with low values SHALL look nearly monochrome and pixels with high values nearly fully rainbow, with smooth changes in between.

#### Scenario: Low and high values
- **WHEN** a pixel's value is near 0
- **THEN** it is shown in the monochrome golden-brown tone matching its brightness

#### Scenario: Rainbow flows
- **WHEN** the same high-value area is watched for 10 seconds
- **THEN** its hue shifts gradually through the spill colours without jumping

### Requirement: Flowing app chrome
While the Visualise tab is shown and running, the tab bar background, its selection indicator and its icons and labels SHALL slowly flow through the same spill colours, in time with the picture, with enough contrast to stay readable. Leaving the tab SHALL bring back the normal app theme at once.

#### Scenario: Tab buttons change colour
- **WHEN** the Visualise tab is shown and noise plays for 10 seconds
- **THEN** the tab bar colours gradually change during that time, and the labels stay readable

#### Scenario: Leaving the tab
- **WHEN** the user switches to the Sound tab
- **THEN** the tab bar shows the normal golden-brown theme

### Requirement: Tap to pause into monochrome
Tapping the picture SHALL toggle playback. When paused, the noise SHALL stop, the picture SHALL freeze, and the picture and tab bar SHALL turn fully monochrome in the app's golden-brown colours. Tapping again SHALL resume the noise, the regeneration and the colours. The visual state SHALL always follow playback, including pause and play from the Sound tab or the notification.

#### Scenario: Tap to pause
- **WHEN** noise is playing and the user taps the picture
- **THEN** the noise pauses, the picture stops changing, and the picture and tab bar become golden-brown monochrome

#### Scenario: Tap to resume
- **WHEN** the visualiser is paused and the user taps the picture
- **THEN** the noise resumes and the picture starts changing and flowing in colour again

#### Scenario: Opening while paused
- **WHEN** the user opens the Visualise tab while no noise is playing
- **THEN** the picture is shown frozen in monochrome until the user taps it

### Requirement: Visualiser power limits
The visualiser SHALL do no work unless its tab is visible, the app is in the foreground and noise is playing. It SHALL be limited to 30 frames per second, and its pixel grid SHALL be coarse: no more than 160 pixels across.

#### Scenario: App in background
- **WHEN** the app goes to the background while the Visualise tab is shown
- **THEN** the visualiser stops drawing frames until the app is in the foreground again

#### Scenario: Other tab
- **WHEN** the Sound tab is shown while noise plays
- **THEN** no visualiser frames are computed
