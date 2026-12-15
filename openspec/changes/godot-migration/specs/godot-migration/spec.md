## ADDED Requirements

### Requirement: Official browser distribution
The migrated game SHALL remain playable from its existing GitHub Pages URL using Godot 4.8 Compatibility and single-thread Web export without requiring custom cross-origin isolation headers.

#### Scenario: Release loads on supported browsers
- **WHEN** a player opens the release URL on a browser in the approved test matrix
- **THEN** the game loads, receives mouse or touch input as applicable, and allows a campaign encounter to complete without installing a native app.

#### Scenario: Direct 3D development entrypoint
- **WHEN** the current development build starts in Godot or the browser
- **THEN** the 3D table opens without a 2D launcher, alternative rules scene or return link; existing playtest modes remain available in that table.

#### Scenario: Preview does not replace production
- **WHEN** CI builds a migration branch or pull request
- **THEN** it publishes a separate preview under the Pages subpath and preserves the last validated main deployment. The owner requested Godot-only development distribution at the existing Pages URL; this is not final release certification.

### Requirement: Zoomable tabletop presentation
The 3D table SHALL provide space outside the unchanged logical 8×8 board for independently authored props, with bounded orthographic zoom, mouse wheel and two-finger pinch gestures, without on-screen zoom buttons.

#### Scenario: Camera zoom
- **WHEN** the player changes zoom or resizes the viewport
- **THEN** the camera retains its bounded pan position, picking uses the current projection, and game state is unaffected; the initial centered framing is restored when starting an encounter.

#### Scenario: Touch and mouse navigation
- **WHEN** a player drags the tabletop with a finger or mouse or pinches with two fingers
- **THEN** the camera pans or zooms without selecting or moving a piece; a stationary tap or click retains normal picking.

### Requirement: Logical parity
The Godot engine SHALL preserve the baseline's legal actions, rules, objectives, deployment, campaign transitions, RNG semantics and documented exceptions without changing balance.

#### Scenario: Identical deterministic fixture
- **WHEN** both engines receive the same resolved data, initial state, seed and sequence of legal commands
- **THEN** legal action sets and normalized logical states agree at each transition, or an intentional version incompatibility is explicitly approved before release.

#### Scenario: All campaign objectives
- **WHEN** destruction, escort, capture and survival fixtures run with boundary conditions
- **THEN** the engine reproduces baseline victory/defeat, skip/draw, closure, roster and reset semantics.

### Requirement: Shared AI and responsive web input
The AI SHALL consume the same authoritative transitions as the player, enforce a bounded search and return a legal action or valid pass without freezing the interface beyond approved performance budgets.

#### Scenario: Interrupted search
- **WHEN** a search expires, is cancelled or its state becomes obsolete
- **THEN** it cannot apply an obsolete or illegal action and the game remains responsive with a bounded recovery path.

### Requirement: Data-driven content and presentation
The migration SHALL preserve CSV sources and stable identifiers, localization keys, mission and notebook workflows, animations, input and accessible options already supported by the baseline.

#### Scenario: Balance edit
- **WHEN** a valid cost, formation, obstacle or level value changes in its canonical CSV
- **THEN** the next supported load/build consumes that value without changing game logic code, and invalid values are rejected with diagnostics.

#### Scenario: Campaign playtest
- **WHEN** a user opens a supported level URL with lab mode
- **THEN** the configured preset loads, and playtest results do not modify normal progress or session.

### Requirement: Save and replay continuity
The migrated game SHALL preserve existing supported browser saves, settings and replay verification or provide a validated versioned recovery path without silently deleting data.

#### Scenario: Legacy session migration
- **WHEN** a valid schema 6 or 7 session and associated progress exist in the stable browser origin
- **THEN** the migrated release restores supported logical state, retains the original data and can repeat migration safely without duplicating progress.

#### Scenario: Storage unavailable or preview
- **WHEN** browser persistence is unavailable or the player opens a preview
- **THEN** the game reports unavailable persistence where applicable, provides a recovery/export path and never overwrites stable campaign data from a preview.

### Requirement: Verified and reversible release
The final production release SHALL NOT be certified until regression, differential, real-browser/device, data migration and approved performance gates are satisfied and the owner authorizes release. The owner has authorized the Godot 3D development build as the sole navigation and Pages development distribution before final certification.

#### Scenario: Gate fails
- **WHEN** any mandatory migration gate fails
- **THEN** the last validated development build remains available (JS until the first validated Godot main export), or the previous build is restored if necessary, and the failure is recorded.

#### Scenario: Release candidate approved
- **WHEN** all migration gates have evidence and the owner approves release
- **THEN** CI can publish the Godot build at the existing URL and verify it, with a tested legacy rollback and data recovery procedure.

### Requirement: Contextual attack selection
When the player selects a legal enemy-occupied destination with multiple attack options, the game SHALL display an anchored contextual menu instead of static capture/destroy buttons.

#### Scenario: Confirm or cancel attack
- **WHEN** a legal attack destination is selected
- **THEN** a green Capturar button appears to the left of the target and a red Destruir button to its right, without executing an action until confirmation. Tapping the table outside these controls dismisses them without spending a turn and preserves the attacking piece selection. Buttons follow the camera, remain reachable near screen edges and do not appear for ordinary movement.

### Requirement: Physical turn coin
The 3D table SHALL display a non-interactive two-sided coin next to the board. The face colors SHALL use the encounter's actual faction palette (with distinct relief marks even if colors match), not fixed team colors.

#### Scenario: Turn transition
- **WHEN** the authoritative deployment or combat turn changes
- **THEN** the coin animates to the matching face without changing rules or blocking input; a reset immediately restores the initial face and a finished encounter hides the coin.

#### Scenario: Future AI thinking feedback
- **WHEN** the future AI controller explicitly signals that an enemy combat search is running
- **THEN** the coin spins on its rim until the search ends, is cancelled or the turn changes, and settles to the authoritative face. Manual enemy turns do not spin. This effect SHALL use lightweight Godot geometry and animation compatible with single-thread Web export.

### Requirement: Physical tabletop deployment
During deployment the 3D table SHALL show actual reusable figures in stable reserve slots outside the logical board, using each unit's faction palette and cost. Unaffordable pieces and pieces belonging to another team or wave are muted and cannot be deployed.

#### Scenario: Select or drag a reserve
- **WHEN** a player taps an eligible reserve and a legal cell, or drags it onto a legal cell
- **THEN** the authoritative deployment rules place it and the same figure animates onto the board; invalid destinations leave state unchanged.

#### Scenario: Withdraw or reposition
- **WHEN** an uncommitted eligible piece is moved to another legal cell or returned to its own reserve strip
- **THEN** the authoritative rules update its position or refund its cost, the figure returns to its stable slot, and committed pieces cannot be moved. Pinching or panning the table shall not deploy a piece.

#### Scenario: Deployment ends
- **WHEN** the last wave is confirmed
- **THEN** unselected reserves disappear from presentation and normal combat picking resumes; the same renderer handles future automated deployment using state updates.

#### Scenario: Confirm a deployment wave using the coin
- **WHEN** the current side completes a valid deployment wave and taps the physical turn coin using mouse or touch
- **THEN** the existing deployment controller confirms that wave (or starts combat on the final player wave), the coin flips when the active side changes, and its brass rim highlights when confirmation is possible. There is no separate confirm-wave button.
- **WHEN** the wave is not valid, the coin is flipping, or combat is active
- **THEN** tapping the coin cannot advance or skip a turn; an invalid deployment tap gives feedback.

### Requirement: Campaign-only navigation
The standard 3D entrypoint SHALL open the real continuous campaign at Destruction. The visible mission selector offers Destruction, Escort, Capture and Survival, and direct selection starts a new band at that mission. A player victory continues to the next campaign mission with the inherited band. No game-mode selector is shown. Synthetic combat remains an explicit QA fixture, not a visible gameplay option.

#### Scenario: Minimal tabletop interface
- **THEN** the interface omits the title, persistent piece-selection instructions, withdrawal button, all zoom buttons and numeric zoom indicator. Withdrawal remains possible through the physical reserve strip, and zoom remains available exclusively through mouse wheel and touch pinch gestures. Retain the budget/round status and contextual error feedback.
