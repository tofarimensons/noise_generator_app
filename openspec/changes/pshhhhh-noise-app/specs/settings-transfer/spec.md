# Spec Delta

## Purpose

The Files tab, which exports saved noises to a file and imports them from one. Noises can then be backed up or moved to another phone.

## ADDED Requirements

### Requirement: Files tab
The app SHALL have a separate Files tab with an export section and an import section.

#### Scenario: Opening the tab
- **WHEN** the user opens the Files tab
- **THEN** it shows the list of saved noises with checkboxes, an Export button and an Import button

### Requirement: Export selected noises
The Files tab SHALL let the user choose which saved noises to export (all are ticked by default) and save them to a file whose location and name the user picks. The suggested file name is `pshhhhh-noises.json`. Export SHALL be disabled when nothing is ticked.

#### Scenario: Export two noises
- **WHEN** the user ticks only "Pink" and "Brown", taps Export and picks a location
- **THEN** a file is written there with exactly those two noises, and the app confirms how many noises were exported

#### Scenario: Export cancelled
- **WHEN** the user taps Export and cancels the file chooser
- **THEN** no file is written and no error is shown

### Requirement: Export file format
The export file SHALL be UTF-8 JSON containing an app marker `"app": "pshhhhh"`, a format version number (1), and a list of noises. Each noise SHALL have its name, algorithm (by stable lowercase id: `random`, `gaussian`, `perlin`, `value`, `blue` or `velvet`), centre frequency in Hz, window width in octaves, exactly 8 band levels from 0 to 1 from lowest to highest, and `multi` (true or false).

#### Scenario: Round trip
- **WHEN** noises are exported and the file is imported on a device with no saved noises
- **THEN** the imported noises have the same names and settings, including Multi, as the exported ones

#### Scenario: Multi missing
- **WHEN** an imported noise has no `multi` field
- **THEN** it is imported with Multi off

### Requirement: Import noises
The Files tab SHALL let the user pick a file and add its noises to the saved noises. Importing SHALL not change the current settings, the sound or which noise is active. The app SHALL report how many noises were imported.

#### Scenario: Import adds noises
- **WHEN** the user imports a valid file containing 3 noises whose names are not in use
- **THEN** the 3 noises are added at the end of the saved list and the app reports "Imported 3 noises"

### Requirement: Name conflicts on import
When an imported noise has the same name as an existing saved noise, the app SHALL keep both: the imported one gets the first free name of the form "Name (2)", "Name (3)", and so on.

#### Scenario: Duplicate name
- **WHEN** a file with a noise named "Rain" is imported and "Rain" already exists
- **THEN** the existing "Rain" is unchanged and the imported one is saved as "Rain (2)"

### Requirement: Invalid import files
The app SHALL reject a file that is not valid JSON, lacks the app marker, or has a newer format version, and SHALL change nothing. Within a valid file, a noise with a missing name or unknown algorithm SHALL be skipped and reported. Out-of-range numbers SHALL be clamped to the allowed ranges.

#### Scenario: Not a noise file
- **WHEN** the user imports a text file that is not a pshhhhh export
- **THEN** the app shows "This is not a pshhhhh noise file" and saved noises are unchanged

#### Scenario: Partly broken file
- **WHEN** a file contains 4 noises, one of which has the algorithm "purple"
- **THEN** 3 noises are imported and the app reports that 1 was skipped because its algorithm is unknown

#### Scenario: Out of range values
- **WHEN** an imported noise has a centre frequency of 50000 Hz and a band level of 1.5
- **THEN** it is imported with a centre of 20000 Hz and that band at 1.0
