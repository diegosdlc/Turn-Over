# Notebook

## ADDED Requirements

### Requirement: In-world notebook
The game SHALL expose an editable physical 3D notebook with rules, options and mission bookmarks, multiple rules pages, and camera focus.

#### Scenario: Open and close
- **WHEN** a player clicks or taps the book or its shortcut
- **THEN** the camera focuses on the book and board input cannot change the encounter
- **AND** tapping the table outside the book closes it and restores the previous pan and zoom without a game action.

#### Scenario: Navigate
- **WHEN** a reader chooses a bookmark or taps the left/right physical page
- **THEN** the chosen section/page is displayed and page changes animate.

#### Scenario: Current objective
- **WHEN** the current encounter changes
- **THEN** the mission describes its authoritative victory rule and parameters.

#### Scenario: Options
- **WHEN** a reader toggles notebook language or music
- **THEN** the selected setting affects the book text or actual audio playback respectively.
