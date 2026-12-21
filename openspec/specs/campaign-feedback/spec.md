# Campaign results and survival countdown

## Purpose
Show campaign wins and the survival objective using the same state as the turn engine.

## Requirements
### Requirement: Player victory
The game SHALL present one animated result for a won campaign encounter, including a restored win.
#### Scenario: An encounter follows
- WHEN the last action has settled
- THEN the result names the next catalogue encounter and Continue carries the band into its deployment exactly once.
#### Scenario: The campaign is complete
- WHEN the player wins the final encounter
- THEN the result offers to return to the main menu through the existing save flow.
#### Scenario: Other outcomes
- WHEN the game ends in defeat or a draw
- THEN no player victory or advancement is offered.

### Requirement: Physical countdown
The board SHALL display remaining full rounds using mechanical digits in survival combat.
#### Scenario: Time advances
- WHEN a rival move or forced pass completes a round
- THEN the changed digits roll once to the remaining count, with a lower limit of zero.
#### Scenario: Restore or change encounter
- WHEN a survival combat is restored
- THEN the wheels show the saved count immediately and stay hidden during deployment and in other modes.
#### Scenario: Placement on the table
- WHEN the player views the countdown in combat
- THEN its axle is parallel to the player’s back rank, the casing shows its side and the entire counter clears the projected board rim.
