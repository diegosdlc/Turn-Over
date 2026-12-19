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

#### Scenario: Travel on the existing table
- WHEN a player starts a new game
- THEN the book remains in place and the table camera moves to three groups of 3D pieces and printed cards at the far end of that same table.
- WHEN a player taps a group or card
- THEN the camera moves closer and the selected card tilts up. Back restores the lineup and a second Back returns to the book.
- WHEN a player confirms with the physical coin
- THEN a seal lands on the card and the camera travels directly to deployment. The preview pieces leave the table without entering the gameplay roster.

#### Scenario: Band props leave the frame
- WHEN the camera travels from a selected band into deployment or returns to the cover
- THEN the formations and their coins slide past the upper edge of the destination view before removal. Table planks remain in place.
