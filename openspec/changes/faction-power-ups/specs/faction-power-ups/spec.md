## ADDED Requirements

### Requirement: Encounter-scoped faction abilities
The game SHALL make the selected player's faction ability available during play, independently from piece-origin faction and evolution charges, with configurable encounter-scoped charges and duration. Defaults SHALL be yellow: one use for two own turns; red: three uses, one per own turn; green: two uses. A successful activation SHALL NOT consume the ordinary move.

#### Scenario: Mixed-origin band
- WHEN a player controls recruited pieces of another origin faction
- THEN the selected player's faction determines the ability for all eligible controlled pieces; their art and movement profiles remain unchanged.

#### Scenario: Wrong phase or repeated input
- WHEN activation is attempted outside the player's stable play turn, with insufficient charges or while resolving another action
- THEN it is rejected without changing state or spending a charge, except the specified Kundora defeat recovery.

#### Scenario: Encounter boundary
- WHEN a new encounter begins
- THEN charges reset to that encounter's configuration and no active effect or undo checkpoint carries over.

### Requirement: Yg Gwol Tsung obstacle flyover
While the ability is active, movement SHALL ignore terrain blockers, including permanent, destructible and encroachment closure cells, along otherwise legal trajectories but SHALL retain the existing movement profiles and legal destination rules. Closed cells SHALL remain closed and illegal as destinations.

#### Scenario: Sliding over terrain
- WHEN a controlled rook, queen or bishop has obstacles along its legal path
- THEN it may reach an otherwise legal destination beyond the blockers, without altering the obstacles or crossing an active unit.
- THEN a blocked obstacle cell is never an ordinary move destination; an existing legal destroy-obstacle action may still remove destructible terrain before the attacker occupies its cell.

#### Scenario: Fly over encroachment
- WHEN an active yellow sliding piece has a closed arena cell on an otherwise legal trajectory
- THEN it may pass over that cell to a valid destination past it, without reopening or destroying the closed cell.
- THEN the normal closure consequences still apply to pieces on a cell when it closes; the power confers no immunity.

#### Scenario: Other pieces and evolution
- WHEN a pawn, king, knight or evolved piece moves during flyover
- THEN its existing range, geometry, evolution, bounce and capture restrictions remain in effect; the power adds no new patterns.

#### Scenario: Duration
- WHEN yellow activates the default duration before making its move
- THEN the effect covers that own turn and the next own turn, including an omitted own turn; rival turns do not decrement it.
- THEN all terrain, including encroachment closure cells, blocks trajectories again after expiration.

### Requirement: Tolias Sol destructible terrain creation
The game SHALL allow the player to place a normal destructible blocker at a valid empty cell without consuming a move, with a maximum of one successful placement per own turn and three per encounter by default.

#### Scenario: Successful placement
- WHEN a legal empty cell is confirmed
- THEN the obstacle exists for both sides until destroyed by established rules; one charge is spent and the player retains their move.

#### Scenario: Rejected placement or cancellation
- WHEN the cell is outside the board, occupied (including prisoners or neutral flags), already contains terrain, belongs to a protected mission/deployment zone or is the announced closure cell, or placement would disconnect required routes or create artificial immobility
- THEN placement is rejected without spending a charge or changing the turn, board or RNG.
- WHEN the player cancels selection or attempts a second placement the same turn
- THEN the board and remaining charges do not change.

#### Scenario: Destruction and limit
- WHEN created terrain is destroyed
- THEN normal destruction rules apply and the creation charge is not refunded.
- WHEN all charges are spent
- THEN no further obstacle may be created in that encounter.

### Requirement: Kundora single-round rollback
Kundora SHALL provide a one-round rollback to the beginning of the player's immediately preceding own turn, including the intervening enemy response and automatic effects, and SHALL NOT permit a chain into earlier rounds. It SHALL NOT consume a move.

#### Scenario: Restore previous turn
- WHEN the player has completed an own turn and the rival response has resolved or been skipped
- THEN activation restores the prior turn's initial logical state, including units, prisoners, terrain, flags, evolution, turn count, objective result and pending closure/RNG, and the player may choose a new move.
- THEN exactly one temporal charge is spent and no campaign transition occurs.

#### Scenario: Boundaries and repeated rollback
- WHEN the player has not yet completed an own turn, has no charge, is deploying, or just restored a turn without subsequently completing a new turn
- THEN rollback is unavailable.
- WHEN a different own turn has subsequently completed
- THEN a new immediately preceding-turn checkpoint may become available, never an older history.
- THEN previous temporal charges spent remain spent.

#### Scenario: Pending defeat
- WHEN the previous own move or its response causes a defeat and an eligible checkpoint and charge exist
- THEN the engine records the defeat immediately but the player may roll back before accepting it; accepting the result or leaving the encounter irrevocably closes that opportunity.

### Requirement: Consistent simulation and persistence
The game SHALL use shared rule validation for real and simulated moves and preserve the ability state in encounter saves, with bounded rollback memory and no stale asynchronous actions.

#### Scenario: Resume
- WHEN an active encounter is saved and reloaded
- THEN charges, duration, once-per-turn limits and eligible rollback checkpoint retain their values; an older compatible save without a checkpoint cannot invent one.

#### Scenario: Restore and re-render
- WHEN Kundora rolls back
- THEN outstanding stale decisions, selection, effects and callbacks are invalidated, the board and UI reflect the restored state, and no movement, campaign reward or closure is duplicated.

#### Scenario: Laboratory and platform parity
- WHEN a configured test encounter is played using mouse or touch
- THEN the same legal effects and visible availability apply in Godot and its browser export, without altering campaign saves.
