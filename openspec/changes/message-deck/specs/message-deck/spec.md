# Message deck

## ADDED Requirements

### Requirement: Physical localized message deck
The game SHALL expose a physical deck next to the notebook during campaign encounters and SHALL show messages in a readable card reader on click or tap.

#### Scenario: Tutorial
- **WHEN** a player opens the deck in the first encounter
- **THEN** the mission welcome and deployment, movement and capture guidance are available in order
- **AND** the deck uses the selected notebook language and canonical CSV text.

#### Scenario: Other missions
- **WHEN** a player enters or loads another campaign encounter
- **THEN** the deck contains that encounter's welcome with current objective parameters.

#### Scenario: Read without changing game state
- **WHEN** the player opens, navigates or closes the reader
- **THEN** table input cannot move pieces or confirm deployment while it is open
- **AND** closing returns to the encounter without changing its state.
- **AND** an automatic opponent SHALL not deploy or execute an action while a message is open; it may resume after closing.
