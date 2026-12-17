# Deployment budget cards

## ADDED Requirements

### Requirement: Physical budget tracking
The game SHALL show separate landscape cards for player and enemy during alternating deployment, with mission budget, three actual wave limits and deployed points drawn as tallies.

#### Scenario: Live placement
- **WHEN** a piece is placed, moved or returned to reserve
- **THEN** the current wave tally reflects its authoritative cost without double counting.

#### Scenario: Wave confirmation
- **WHEN** either side confirms a wave
- **THEN** its marks are retained in the corresponding column, including on save/load.
- **AND** enemy predeployed points do not count as a wave.

### Requirement: Focus and animated pencil marks
Tapping either budget card SHALL animate the camera into a readable overhead view. Tapping outside SHALL restore the previous board view, without changing deployment. AI and gameplay input remain suspended while focused. Newly spent points SHALL draw progressively, one stroke per point; existing marks SHALL remain static, refunds remove surplus marks and loaded sessions SHALL not replay historical strokes.

### Requirement: Persistent deployment ledger in combat
When combat begins, both budget cards SHALL remain on the table and remain focusable. Their original mission budgets, wave limits and final tally marks SHALL remain unchanged by combat events and SHALL be reconstructible when loading a combat save.
