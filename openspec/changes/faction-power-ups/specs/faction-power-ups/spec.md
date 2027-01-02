## ADDED Requirements

### Requirement: Encounter-scoped faction abilities
The game SHALL make the selected player's faction ability available during play, independently from piece-origin faction and evolution charges, with configurable encounter-scoped charges and duration. Defaults SHALL be yellow: one use for two own turns; red: three uses, one per own turn; green: two uses. A successful activation SHALL NOT consume the ordinary move. In this release only the player SHALL have faction abilities; AI opponents SHALL NOT activate them.

#### Scenario: Mixed-origin band
- WHEN a player controls recruited pieces of another origin faction
- THEN the selected player's faction determines the ability for all eligible controlled pieces; their art and movement profiles remain unchanged.

#### Scenario: Wrong phase or repeated input
- WHEN activation is attempted outside the player's stable play turn, with insufficient charges, after any terminal result or while resolving another action
- THEN it is rejected without changing state or spending a charge.

#### Scenario: Encounter boundary
- WHEN a new encounter begins
- THEN charges reset to that encounter's configuration and no active effect or undo checkpoint carries over.

### Requirement: Yg Gwol Tsung unrestricted flyover
While the ability is active, movement SHALL ignore all intermediate blockers, including permanent, destructible and encroachment closure cells and units of any allegiance, along otherwise legal trajectories but SHALL retain the existing movement profiles and legal destination rules. Closed cells SHALL remain closed and illegal as destinations.

#### Scenario: Sliding over terrain
- WHEN a controlled rook, queen or bishop has obstacles along its legal path
- THEN it may reach an otherwise legal destination beyond the blockers, without altering the obstacles.
- THEN a blocked obstacle cell is never an ordinary move destination; an existing legal destroy-obstacle action may still remove destructible terrain before the attacker occupies its cell.

#### Scenario: Fly over units
- WHEN a piece of any allegiance (player, enemy or neutral), or a prisoner lies on an intermediate cell of an otherwise legal yellow trajectory
- THEN the moving unit may pass over it without affecting it; normal rules for the final cell (including allied occupation, capture, prisoner and shield rules) still apply.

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
- THEN normal terrain and unit blocking rules apply again after expiration.

### Requirement: Tolias Sol destructible terrain creation
The game SHALL allow the player to place a normal destructible blocker at any empty board cell without a designated gameplay function, without consuming a move, with a maximum of one successful placement per own turn and three per encounter by default.

#### Scenario: Successful placement
- WHEN a legal empty cell is confirmed
- THEN the obstacle exists for both sides until destroyed by established rules; one charge is spent and the player retains their move.

#### Scenario: Rejected placement or cancellation
- WHEN the cell is outside the board, occupied (including prisoners or neutral flags), already contains terrain, has a designated gameplay function (including objective, delivery, deployment or another special zone), or is the announced closure cell
- THEN placement is rejected without spending a charge or changing the turn, board or RNG.
- WHEN the player cancels selection or attempts a second placement the same turn
- THEN the board and remaining charges do not change.

#### Scenario: Tactical blocking
- WHEN an otherwise valid placement reduces mobility or cuts a route
- THEN the placement is allowed; if no legal movement remains, existing skip/draw rules apply without counting the placement as a normal movement.

#### Scenario: Destruction and limit
- WHEN created terrain is destroyed
- THEN normal destruction rules apply and the creation charge is not refunded.
- WHEN all charges are spent
- THEN no further obstacle may be created in that encounter.

### Requirement: Kundora single-round rollback
While the battle is active, Kundora SHALL provide a one-round rollback to the beginning of the player's immediately preceding own turn, including the intervening enemy response and automatic effects, and SHALL NOT permit a chain into earlier rounds. It SHALL NOT consume a move.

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

#### Scenario: Terminal result
- WHEN victory, defeat or draw is adjudicated, even if its presentation or confirmation has not occurred
- THEN rollback is immediately unavailable regardless of remaining charges or stored checkpoint; the result and normal end-of-battle flow cannot be reversed.

### Requirement: Diegetic faction power controls
The game SHALL provide three faction-specific physical control designs beside the board, identifying the power and remaining charges, with accessible mouse and touch interaction. The controls SHALL reflect the authoritative ability state without granting additional activations.

#### Scenario: Kundora hourglass
- WHEN Kundora is selected
- THEN its hourglass displays remaining charges on both bases; a successful activation triggers a rotation animation and both counts reflect the spent charge.
- WHEN the encounter is terminal or rollback is unavailable
- THEN activating the hourglass does not trigger a rollback or spend a charge.

#### Scenario: Tolias Sol obstacle reserve
- WHEN Tolias Sol is selected
- THEN unspent obstacle charges are represented by physical obstacles beside the board that can be placed in valid cells using deployment-like interaction.
- WHEN a placement succeeds
- THEN that obstacle leaves the reserve and becomes destructible terrain; further placement is unavailable until the following own turn. Cancellation or an invalid drop leaves the reserve unchanged.

#### Scenario: Yg Gwol Tsung wing token
- WHEN Yg Gwol Tsung is selected
- THEN a wing-design token shows its charges and active duration.
- WHEN flyover is activated
- THEN all active player-controlled pieces display wings and a levitation animation; rival, neutral and reserve pieces are unaffected.
- WHEN the effect expires or the encounter resets
- THEN the power presentation ends and the selected faction control reflects the current ability state.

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

### Requirement: Global faction power preference
The physical notebook settings SHALL offer a localized on/off option for faction powers, enabled by default and persisted independently of campaign saves. The preference SHALL apply to all encounters without overriding level-specific restrictions.

#### Scenario: Disable during play
- WHEN the player disables faction powers
- THEN all power controls are hidden and activations rejected; active flight ends immediately, rewind history is discarded, and no new rewind is recorded while disabled.
- THEN already-created obstacles, remaining charges and once-per-turn limits are unchanged; if flight removal leaves no legal move, normal turn resolution applies.

#### Scenario: Enable again or reload
- WHEN the player enables faction powers again
- THEN only the remaining permitted charges become available; no cancelled flight or prior rewind checkpoint is restored.
- WHEN a new encounter begins or a save resumes
- THEN the current global preference applies, including to older saves; a level that prohibits powers remains prohibited.
