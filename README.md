# Turn Over

Turn Over is a browser-based tactical board game built around chess-derived movement, faction-specific bands, capture/destroy choices, campaign recruitment, piece facing and persistent evolution.

The active implementation is Godot 3D (`game/`), exported to Web using Compatibility and single-thread mode. The former JavaScript implementation is retained as a parity-test reference, not an alternative published game. The current Godot UI is still a manual playtest; AI, legacy saves and final UX remain migration tasks.

[Ruta de optimización y límites de campaña](docs/OPTIMIZATION.md) · [Plan de trabajo en OpenSpec](openspec/changes/optimize-turn-performance/tasks.md)

## Source of truth

GitHub `main` is the canonical project state. Before implementation work, sync `main` and read:

- `PROJECT_CONTEXT.md` for durable architecture/product decisions;
- `CURRENT_WORK.md` for the current implementation baseline;
- the relevant contract under `docs/`;
- the source files for the subsystem being changed.

Do not treat an old local checkout or chat transcript as authoritative over the repository.

## Running locally

Stage canonical data with `python3 scripts/stage-godot-content.py`, open `game/project.godot` in Godot 4.8 and run F5. The 3D table opens immediately. See [Godot development and web export](game/README.md).

## Distribution

GitHub Pages serves the successful main Godot export at the existing root URL and same-repository PR exports under `/preview/pr-<number>/`. The separate `/lab/` view (for example `/preview/pr-45/lab/`) opens the mechanics testing selector with the AI opponent. Legacy JS commands and contracts below are retained for parity and historical reference.

The [level editor](docs/level-editor.md) at `/editor/` supports touch editing, isolated Godot playtests and ZIP exchange.

## Legacy reference structure

- `src/main.js` — app/encounter controller and UI orchestration.
- `src/core/GameState.js` — encounter state, deployment lifecycle and reusable state operations.
- `src/core/rules.js` — legal movement/action generation.
- `src/core/TurnEngine.js` — shared combat and turn lifecycle for live play and search, including exact seeded arena closure, skips and terminal outcomes.
- `src/core/evolution.js` — generic evolution capabilities and team-evolution state.
- `src/core/campaign.js` — between-level carried-roster evolution/recruitment.
- `src/ai/AIController.js` — minimax-style opponent using the shared rules/state contract.
- `src/content/factions.js` — playable factions and art/palette metadata.
- `src/content/bands.js` — chess-derived piece definitions and starting-band creation.
- `src/content/balance.js` — runtime parser/accessor for editable point-balance data.
- `src/content/levels/` — production encounters and independent development scenarios.
- `src/systems/ProgressionStore.js` — persistent campaign progression/carried band.
- `src/systems/GameSessionStore.js` — resumable in-progress encounter snapshot.
- `balance/` — five production balancing CSV tables (including AI profiles), plus a sixth editable playtest roster CSV.

## Current gameplay model

A new game begins by choosing Verde, Roja or Amarilla. Each starts with Rey, Reina, Peón and the faction's special piece (Alfil, Torre or Caballo respectively).

Before budgeted encounters the player's complete carried roster starts in reserve. The player chooses which pieces participate, places them in legal deployment rows and spends the encounter's point budget. Base and evolved versions have separate costs configured in the `balance/` CSV files. Pieces left in reserve remain in the campaign but are inactive for that encounter.

Captured pieces are frozen prisoners on the board until resolved; capture/destroy remains an explicit choice. Blocking board elements are separate from frozen prisoners. The AI and human player use the same legal-action generator.

After a victorious encounter, participating survivors evolve according to their profiles and captured enemy survivors may join the carried roster. Reserve pieces carry forward unchanged rather than receiving evolution for encounters they skipped.

## Piece evolution

The current complete evolution set is:

- Peón+ — can move both vertical directions and capture on all four diagonals; a base pawn also evolves immediately on reaching the opposite edge.
- Caballo+ — may deploy inside the first four friendly rows.
- Alfil+ — may rebound once from a non-corner board edge.
- Torre+ — rejects the first incoming attack of each encounter.
- Rey+ / Reina+ — if both are evolved and active in the lineup, they may exchange positions once per encounter.

See [`docs/EVOLUTION.md`](docs/EVOLUTION.md).

## Deployment and balance

Budgeted deployment is declarative per level. In alternating deployment, each of the three rounds allows any number of pieces up to one third of the level's total point budget; unused points do not carry over. `GameState` owns reserve participation, affordability, placement legality, refunds and the transition into play. Spending the entire allowance is optional, but at least one piece must participate.

Costs, budgets, enemy formations, victory objectives, obstacle locations and AI tactical profiles live in the five production CSVs under [`balance/`](balance/). The browser loads them at runtime, so tweaking encounters does not require code edits. Test-only carried rosters live in a sixth CSV, `balance/player-presets.csv`. See [`docs/BALANCE.md`](docs/BALANCE.md) for validation rules.

See [`docs/DEPLOYMENT.md`](docs/DEPLOYMENT.md).

## Temporary campaign playtests

**Ajustes → Pruebas de campaña** uses the former mechanics-lab dropdown to launch the four **real** production encounters in isolated test mode. Open the selector or visit `?level=tutorial-02&lab=1` (optionally `&faction=red` or `&faction=yellow`). Normal `?level=tutorial-02` continues to use the carried campaign roster.

In playtest mode the starting roster is read from `balance/player-presets.csv` instead of campaign progression. It models evolved survivors and recruits separately for each level; deployment and point limits still apply. Testing does not overwrite the normal in-progress session or campaign progression. Legacy mechanics labs are retired; `scenario-*` development scenarios remain available directly through their URLs.

Escort missions mark unblocked squares on the target row with gold destination flags.

See [`docs/MECHANICS_LABS.md`](docs/MECHANICS_LABS.md) and [`docs/BALANCE.md`](docs/BALANCE.md).

## Progression and local session

`ProgressionStore` tracks completed/unlocked levels, recruits and the complete carried player roster. The encounter lineup is selected separately during deployment; reserve pieces remain part of that carried roster.

Session schema `7` saves in-progress units (including facing, evolution and reserve state), turn, lifecycle phase and team evolution uses. **Continuar partida** can resume an interrupted lineup/deployment. Completed encounters clear the in-progress session while campaign progression remains.

## Useful development URLs

- `?level=tutorial-01&tutorial=1` — force tutorial tooltips.
- `?level=<level-id>` — open a normal campaign encounter or a development `scenario-*` directly.
- `?level=tutorial-02&lab=1` — isolated campaign level 2 playtest using the CSV roster.
- `?level=tutorial-02&faction=<green|red|yellow>` — direct evolved-band development shortcut when there is no saved carried roster.
- `?level=tutorial-03` / `?level=tutorial-04` — directly test the capture/survival campaign encounters.

## Project documentation

- [`PROJECT_CONTEXT.md`](PROJECT_CONTEXT.md) — durable architecture/product decisions and workflow.
- [`CURRENT_WORK.md`](CURRENT_WORK.md) — current merged baseline and remaining work.
- [`docs/BALANCE.md`](docs/BALANCE.md) — guide to the four runtime-editable balancing CSVs.
- [`docs/DEPLOYMENT.md`](docs/DEPLOYMENT.md) — deployment, lineup/reserve and budget contract.
- [`docs/EVOLUTION.md`](docs/EVOLUTION.md) — evolution and carried-roster contract.
- [`docs/FACTIONS_AND_BANDS.md`](docs/FACTIONS_AND_BANDS.md) — faction/band/facing/artwork contract.
- [`docs/MECHANICS_LABS.md`](docs/MECHANICS_LABS.md) — mechanics-lab workflow.

AI behavior is configured per campaign level with `ai_profile` in `balance/levels.csv`. Reusable `balanced`, `defensive`, `interceptor`, `hunter` and `aggressive` profiles are edited in `balance/ai-profiles.csv`; individual levels retain their `ai_depth`, `ai_randomness`, `ai_think_delay_ms` and `ai_aggression` controls. See `docs/BALANCE.md`.

## Verifying exported matches

Run `npm run replay -- path/to/log.json` from a compatible checkout to reapply recorded deployment and combat commands and identify the first divergent state. See [docs/REPLAY.md](docs/REPLAY.md).

Run `npm run test:invariants` for seeded generative rule checks and reproducible reduced counterexamples. See [docs/INVARIANTS.md](docs/INVARIANTS.md).


## Games of Tag — documentación y SDD

Estructura alineada con [Game Design Toolkit @ 53c38e8](https://github.com/diegosdlc/game-design-toolkit/tree/53c38e88dfa88249a5a028c9f482478010195c58).

- [Game Pitch](design-docs/GamePitch.md)
- [GDD](design-docs/GDD.md)
- [Art Bible](design-docs/ArtBible.md)
- [Technical Design Document](design-docs/TechnicalDesignDocument.md)
- [Plan de migración a Godot](design-docs/GodotMigrationPlan.md) (propuesta, no implementada)
- [Directrices de diseño](guidelines/GameDesign.md) y [desarrollo](guidelines/Development.md)
- [OpenSpec: godot-migration](openspec/changes/godot-migration/proposal.md)

La producción sigue siendo JavaScript. Los contratos de docs/ y los comandos de desarrollo actuales siguen vigentes. La migración no modifica reglas ni balance y el navegador continúa como plataforma oficial.


## Godot migration branch

On migration/godot only: see [game/README.md](game/README.md) for staging, opening Godot 4.8, running the technical probe and exporting Web. [M0 evidence](docs/GODOT_MIGRATION_BASELINE.md). The root JS game remains the reference; this is not a replacement release.
