# Piece reference

## ADDED Requirements

### Requirement: Physical two-sided reference
The game SHALL expose a landscape reference card on the gameplay table alongside the player reserve.

#### Scenario: Consult and return
- WHEN the player selects the card
- THEN it moves toward the camera, accepts drag rotation or a tap to flip, and returns to its original position when dismissed outside the card
- AND the table input remains locked during consultation

### Requirement: Catalogue-driven costs
The front SHALL display all six standard piece costs and the reverse SHALL display all six promoted costs from the current level catalogue in the selected language. Reserve miniatures SHALL NOT display floating cost labels.

#### Scenario: Balance change
- WHEN an encounter supplies updated costs
- THEN the card displays those costs without requiring a new card texture.
