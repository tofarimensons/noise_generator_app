# Spec Delta

## Purpose

Lets the user keep noises they like under a name. They can bring a noise back, update it after editing, rename it, or delete it, and saved noises survive restarts.

## ADDED Requirements

### Requirement: Saved noise contents
A saved noise SHALL store a unique, non-empty name (whitespace trimmed) and the full sound settings: algorithm, centre frequency, window width, the 8 band levels and whether Multi is on. Saved noises SHALL be listed in the order they were created.

#### Scenario: Names are unique
- **WHEN** the user tries to save a new noise with a name that is already taken
- **THEN** the save is refused with the message "This name is already used" and nothing is changed

### Requirement: Save as new
The user SHALL be able to save the current settings as a new noise. The name field SHALL be pre-filled with an unused name ("My noise", "My noise 2", …). The new noise becomes the active one.

#### Scenario: Saving
- **WHEN** the user taps "Save as new", accepts the name "My noise" and confirms
- **THEN** "My noise" appears in the list, marked as active, with the current settings

### Requirement: Apply a saved noise
Tapping a saved noise SHALL load its settings into all controls and the sound, and mark it as the active noise.

#### Scenario: Applying
- **WHEN** the user taps a saved noise "Rain" while another noise plays
- **THEN** all sliders and the dropdown move to Rain's values, the sound changes to Rain without stopping, and Rain is marked active

### Requirement: Unsaved changes and saving again
When the current settings differ from the active saved noise, the app SHALL show that it has unsaved changes and offer to save it again. Saving again SHALL overwrite that noise's settings and keep its name.

#### Scenario: Edit then save again
- **WHEN** "Rain" is active and the user moves band 6
- **THEN** a "Save "Rain"" button appears, and tapping it stores the new settings in Rain and the button disappears

#### Scenario: Undo by moving back
- **WHEN** the user moves band 6 back to Rain's exact stored value
- **THEN** the unsaved-changes state disappears

### Requirement: Saved noise actions
Long-pressing a saved noise SHALL offer: Apply, Update with current settings, Rename, and Delete.

#### Scenario: Action menu
- **WHEN** the user long-presses "Rain"
- **THEN** a menu shows Apply, Update with current settings, Rename and Delete for Rain

### Requirement: Rename
Renaming SHALL change a saved noise's name and keep its settings, its place in the list and whether it is active. A name used by another saved noise SHALL be refused.

#### Scenario: Renaming the active noise
- **WHEN** the user renames the active noise "Rain" to "Soft rain"
- **THEN** the list shows "Soft rain" in the same place, still marked active, with the same settings

### Requirement: Delete
Deleting SHALL ask for confirmation, then remove the saved noise. The current settings and the sound stay as they are. If the deleted noise was active, no noise is active afterwards.

#### Scenario: Deleting the active noise
- **WHEN** the user deletes the active noise "Rain" and confirms
- **THEN** Rain disappears from the list, no noise is marked active, and the sliders and sound do not change

#### Scenario: Cancelling deletion
- **WHEN** the user chooses Delete and then cancels the confirmation
- **THEN** nothing changes

### Requirement: Persistence
Saved noises and which one is active SHALL be stored on the device and restored after the app restarts. On first launch, the app SHALL start with the colour noises described in "Colour noises to start with".

#### Scenario: Restart keeps saved noises
- **WHEN** the user saves "Night" and restarts the app
- **THEN** "Night" is in the list with the same settings

#### Scenario: First launch
- **WHEN** the app starts for the first time
- **THEN** the list contains White, Pink, Brown, Blue, Violet and Grey, in that order, and no noise is active

### Requirement: Colour noises to start with
The starting saved noises SHALL be the classic noise colours, built only from the normal controls (algorithm, full 10-octave window and the 8 band levels). Each SHALL approximate its slope at the 8 band centres: White flat, Pink −3 dB/octave, Brown −6 dB/octave, Blue +3 dB/octave, Violet +6 dB/octave, and Grey the inverse of human loudness sensitivity. They are ordinary saved noises: the user can edit, rename or delete them.

#### Scenario: Pink slope
- **WHEN** the user applies "Pink" and the level at each of the 8 band centres is measured
- **THEN** each level is within ±2 dB of a line falling 3 dB per octave

#### Scenario: Colours are editable
- **WHEN** the user deletes "Violet" and restarts the app
- **THEN** "Violet" is not brought back
