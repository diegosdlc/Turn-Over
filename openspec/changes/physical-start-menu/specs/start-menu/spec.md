# Physical start menu

## ADDED Requirements

### Requirement: Physical notebook entry
The game SHALL open on the closed notebook cover with physical new-game and load-game coins. The load coin SHALL be disabled without a supported local save. Only options SHALL be interactive; rules and mission SHALL remain visibly disabled.

### Requirement: Continuous transition
Selecting a valid coin SHALL initialize or restore the campaign and smoothly interpolate the same 3D camera to gameplay. Board gestures SHALL NOT cause game actions during the start menu or transition. Normal notebook sections SHALL be restored in play.

### Requirement: Local campaign persistence
The game SHALL maintain one versioned autosave including combat, deployment, faction and campaign progression. A new game replaces the save. QA fixtures SHALL NOT write it. Browser export compatibility SHALL be preserved.

### Requirement: Localized menu
Menu labels SHALL use the localization CSV and update on language changes.
