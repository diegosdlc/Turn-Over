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
