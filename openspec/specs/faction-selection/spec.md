# Faction selection
## Purpose
Show the actual starting band before creating a campaign.
## Requirements
### Requirement: Preview and confirm a band
New campaigns SHALL offer all three factions using the same starting roster and piece renderer as deployment.
#### Scenario: Confirm
- WHEN a player selects a band and stamps its card
- THEN tutorial-01 starts with the selected faction and its special piece.
#### Scenario: Return
- WHEN a player backs out of selection
- THEN the menu remains available and the saved game is unchanged.
#### Scenario: Resume
- WHEN a player loads a campaign
- THEN its stored faction is restored directly.

#### Scenario: Browser observes picker changes
- WHEN a player opens the picker, chooses a faction, clears the choice or returns to the menu
- THEN browser diagnostics reflect the current screen and visible controls after layout without requiring a camera movement.
