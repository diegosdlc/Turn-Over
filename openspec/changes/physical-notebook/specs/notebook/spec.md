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
- **AND** the turning leaf SHALL retain the outgoing text on its visible front and the incoming text on the reverse, while the incoming page is already visible underneath as the leaf lifts (mirrored for backward navigation).
- **AND** input SHALL be blocked until the leaf settles; the final spread SHALL match the new page.

#### Scenario: Current objective
- **WHEN** the current encounter changes
- **THEN** the mission describes its authoritative victory rule and parameters.

#### Scenario: Options
- **WHEN** a reader toggles notebook language or music
- **THEN** the selected setting affects the book text or actual audio playback respectively.

#### Scenario: Illustrated opening in both languages
- **WHEN** a reader opens the rules at the beginning
- **THEN** the left page SHALL be blank paper and the right page SHALL show the illustrated title and contents.
- **WHEN** the reader turns the first leaf
- **THEN** Missions SHALL face Deployment, followed by the existing reference spreads.
- **WHEN** the reader changes language and returns to the manual
- **THEN** all copy, diagram notes and example ledger labels SHALL use the staged locale and fit within their artwork in Spanish and English. The Turn Over logo SHALL remain unchanged.
