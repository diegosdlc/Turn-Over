## ADDED Requirements

### Requirement: Player opens deployment
Every campaign encounter SHALL alternate player then opponent for three rounds.

#### Scenario: Confirm a round
- **WHEN** the player confirms a legal wave
- **THEN** the opponent deploys in that same round and both budgets retain their committed spend

#### Scenario: Last wave
- **WHEN** the opponent completes round three
- **THEN** the game automatically announces the play phase once and gives the player the first move
- **AND** training waits for the announcement to finish before the movement card opens

#### Scenario: Resume deployment
- **WHEN** a match resumes before or after a wave confirmation
- **THEN** locked placements are preserved and each wave is charged once

#### Scenario: Announce deployment
- **WHEN** a new encounter enters deployment
- **THEN** a matching deployment notice precedes the first placement and any opening lesson
- **AND** neither phase notice requires confirmation or replays when resuming an existing phase
