# Message deck

## ADDED Requirements

### Requirement: Physical localized message deck
The game SHALL expose a physical deck next to the notebook during campaign encounters. Its top card SHALL travel in 3D from the stack to the foreground, showing localized text on its actual mesh rather than in a modal.

#### Scenario: Manipulate and return
- **WHEN** a player drags the foreground card with mouse or touch
- **THEN** its 3D orientation changes and both faces can be inspected
- **AND** tapping outside, the printed close control, or Escape animates it back to its original position.

#### Scenario: Tutorial
- **WHEN** a player opens the deck in the first encounter
- **THEN** the mission welcome and deployment, movement and capture guidance are available in order through the printed navigation controls
- **AND** the deck uses the selected notebook language and canonical CSV text.

#### Scenario: Other missions
- **WHEN** a player enters or loads another campaign encounter
- **THEN** the deck contains that encounter's welcome with current objective parameters.

#### Scenario: Read without changing game state
- **WHEN** the player opens, navigates, rotates or closes the card
- **THEN** table input cannot move pieces or confirm deployment
- **AND** the automatic opponent cannot deploy or execute an action until the card returns to the stack.
