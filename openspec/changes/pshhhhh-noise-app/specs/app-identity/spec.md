# Spec Delta

## Purpose

The app's name, launcher icon, visual theme and tab structure, shared by every screen. It keeps the look of the earlier LED Music app: flat, golden brown.

## ADDED Requirements

### Requirement: App name
The app SHALL be called "pshhhhh..." (lowercase, five h's, three dots) on the launcher, in recent apps and in the playback notification.

#### Scenario: Launcher label
- **WHEN** the app is installed
- **THEN** the launcher shows it as "pshhhhh..."

### Requirement: Launcher icon
The launcher icon SHALL show a blue-noise (evenly spread random dither) pattern using only shades of the app's golden-brown colour, as an adaptive icon with a golden-brown background.

#### Scenario: Icon look
- **WHEN** the user looks at the app in the launcher
- **THEN** the icon is a fine, even, grain-like dot pattern in golden-brown shades only, with no other hue and no text

### Requirement: Flat golden-brown theme
Outside the Visualise tab's flowing colours, the app SHALL use the same look as the LED Music app: Material 3 colours generated from golden brown #996515 at full strength, no shadows or elevation, outlined cards, and thin dividers. It SHALL follow the phone's light or dark mode.

#### Scenario: Dark mode
- **WHEN** the phone is in dark mode
- **THEN** the app uses the dark golden-brown variant of the theme

### Requirement: Tabs
The app SHALL have a bottom tab bar with three tabs in this order: Sound, Visualise and Files. Switching tabs SHALL keep each tab's state, such as scroll position and export checkboxes. The app SHALL open on the Sound tab.

#### Scenario: Tab state is kept
- **WHEN** the user unticks a noise on the Files tab, switches to Sound and back to Files
- **THEN** that noise is still unticked

### Requirement: Platform
The app SHALL run on Android phones with Android 8.0 (API 26) or newer. Other platforms are not supported.

#### Scenario: Supported Android version
- **WHEN** the app is installed on an Android 8.0 phone
- **THEN** it installs and plays noise
