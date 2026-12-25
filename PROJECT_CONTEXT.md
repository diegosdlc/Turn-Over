# Turn Over — Shared Project Context

This document is the durable development context for **Turn Over** across local and cloud environments.

## Naming and source of truth

**Turn Over** is the official product/game name. Historical working names such as **Bandas del Tablero** and **Chess Project** are not product names.

**GitHub is the single source of truth** for code, assets and project documentation.

Repository: `diegosdlc/Turn-Over`  
Default branch: `main`

**Development workflow (mandatory):** Work directly on `main` by default, using focused commits. Small UI/UX refinements, text changes, visual adjustments, bug fixes and iterations on existing features MUST NOT create a new branch or pull request. If an explicitly requested PR is still open and the refinement belongs to its scope, commit to that same branch. If it has already been merged, commit the refinement directly to current `main`. Create a new PR only when the project owner explicitly requests one. OpenSpec, tests and deployment validation remain applicable; SDD does not imply a separate PR.

Before changing code, read `PROJECT_CONTEXT.md`, `CURRENT_WORK.md`, `README.md`, the relevant contract in `docs/`, and the current implementation. If conversation history conflicts with GitHub, resolve the discrepancy from the repository and Git history.

## Product direction

Turn Over is a browser strategy game derived from chess vocabulary but governed by custom rules. The architecture should support:

- multiple data-driven levels;
- custom board, faction, piece and board-element assets;
- faction-specific front/back piece artwork;
- deployment zones and lineup budgets;
- obstacles and special cells;
- music and tutorial UI;
- persistent campaign rosters and evolution;
- reusable AI over shared legal moves;
- reusable mechanics-lab levels for isolated testing;
- future piece/rule additions without rewriting the AI.

Keep authoritative rules/state separate from rendering and UI whenever practical.

## Active architecture (2026-12-15)

Godot `game/` is the active runtime. F5 and Web open `game/scenes/table_lab.tscn` directly; no 2D menu or rules-lab scene. Free scenario is the initial playtest; real presets and continuous campaign remain in the 3D UI. Pages uses validated Godot exports for main and PR previews. The JS sources below remain the differential oracle, not a second published navigation. Final campaign UX, AI, save migration and release gates are still outstanding.

## Legacy reference architecture

- `src/main.js` — application controller, lifecycle orchestration, deployment UI and turn resolution.
- `src/core/` — game state, geometry, movement rules, campaign transition and evolution mechanics.
- `src/ai/` — reusable AI consuming the shared legal-action generator.
- `src/render/` — board, piece and terrain rendering.
- `src/systems/` — assets, audio, sessions, progression and tutorial systems.
- `src/content/factions.js` — faction identity, special pieces, palettes and optional artwork definitions.
- `src/content/bands.js` — piece catalogue, starting-band factory and `FACINGS`.
- `src/content/balance.js` — runtime CSV parser/helpers for piece costs, level budgets, enemy formations and obstacles.
- `src/content/levels/` — production levels, shared boards and mechanics-lab scenarios.
- `src/content/levels/labs/` — mechanics-lab registry and test-only behavior helpers.
- `src/level-ui.js` / `src/level-ui.css` — notebook navigation and in-level composition.
- `src/deployment.css` — deployment/lineup presentation.
- `assets/` — boards, menu art, pieces, music and board elements.

Detailed contracts:

- `docs/FACTIONS_AND_BANDS.md` — factions, bands, facing, artwork and persistence.
- `docs/DEPLOYMENT.md` — deployment, lineup/reserve and point-budget lifecycle.
- `balance/*.csv` — runtime-editable piece costs, budgets/objectives, enemy formations and obstacle positions; `docs/BALANCE.md` documents the CSV contract.
- `docs/EVOLUTION.md` — evolution and carried-roster rules.
- `docs/MECHANICS_LABS.md` — reusable test-level workflow.
- `docs/MECHANICS_LABS.md` — current campaign playtest picker and CSV roster contract.

## Established game/design decisions

1. This is **not standard chess**; project rules take precedence.
2. Player and enemy pawns move in opposite directions and only use explicitly implemented pawn rules.
3. Board artwork/projection and logical coordinates must remain aligned.
4. Capture interaction uses contextual controls near the target piece.
5. Real repository assets must remain loadable independently from rule logic.
6. Level setup, assets, deployment, behavior hooks and difficulty should be data-driven.
7. Human interaction and AI must consume the same authoritative legal-action generator.
8. AI difficulty should be configurable per level without duplicating the AI.
9. New pieces/rules should primarily extend the rules/move-generation layer.
10. The current Godot development build opens directly on the 3D table. Keep in-progress session state separate from campaign progression; final UX remains pending.
11. The UI language is paper-cut collage with pencil/handmade treatment.
12. Playable factions are **Verde**, **Roja** and **Amarilla**; their special pieces are alfil, torre and caballo.
13. A new starting band contains rey, reina, peón and the faction special piece. Training mirrors the chosen faction. All matching factions use a lighter player shade.
14. `team`, origin `faction` and `facing` are independent unit properties.
15. Facing is explicit state (`north` / `south`) and changes only through explicit mechanics.
16. Piece artwork may resolve as `faction -> pieceType -> facing`; CSS tokens remain the fallback.
17. Levels may define pre-match deployment. Combat starts after deployment confirmation. The opponent deploys in waves and training cards guide deployment.
18. Blocking `boardElements` are authoritative for both movement and deployment validity.
19. Mechanics labs must use production engine operations and generic hooks, never hard-coded lab-id branches in core systems.
20. Evolution is generic per-piece state shared by player rules, AI and persistence.
21. Base pawns may evolve immediately at the opposite edge; other between-level evolution requires participation and survival in a victorious encounter.
22. Campaign transitions preserve the complete player roster: participating survivors may evolve, reserve pieces carry forward unchanged, new prisoners join without evolving, and losses are removed.
23. **Budgeted deployment chooses the encounter lineup from the carried roster.** Placed pieces consume points; reserve pieces are inactive and consume zero. The lineup may not exceed the level limit.
24. Base/evolved piece costs, campaign level budgets/objectives, rival formations and obstacles are balance data, not hard-coded rule constants. The six CSV tables in `balance/` are the source of truth.
25. The intended level limit is equivalent to the enemy band's point value; the balance layer warns when an explicit level limit diverges from the calculated enemy value.
26. Session schema 7 persists survival `roundsElapsed` and alternating deployment state. Existing schema-6 saves load with missing counters defaulting to zero; in-progress deployment stays classic.

## No-legal-moves rule

At the start of a turn, if the active side has no legal move it automatically loses/passes that turn. If the other side also has no legal move, the encounter ends in **Tablas**. Reset must recreate the active level from its definition so deployment, facing, obstacles and future rules reset consistently.

## Development principles

### One rules engine

Rendering, player interaction and AI should call the same movement/rules layer. Apply combat actions through `src/core/TurnEngine.js`; search applies the same transition to a cloned state. Keep presentation and storage outside it. The engine also resolves victory, seeded arena closure, turn changes, skips and draws; presentation consumes the returned outcome.

### Data-driven levels and balance

Prefer content/configuration for level setup, assets, deployment zones, behavior hooks and difficulty. Keep balance numbers in the `balance/` CSV tables; do not scatter level-specific costs through rules/UI code.

### State is authoritative

Gameplay properties such as team, faction, facing, evolution, reserve participation, capture/destruction and lifecycle phase belong to game state. Rendering reflects that state rather than inventing its own interpretation.

### Campaign roster vs encounter lineup

`ProgressionStore.playerBand` is the carried campaign roster. Budgeted deployment selects a temporary encounter lineup from it. Reserve pieces remain campaign-owned but are not active encounter pieces and do not evolve from an encounter they skipped.

### Reset from level definition

Do not reconstruct today's tutorial manually in UI/controller code. Reset from the current level definition.

### Mechanics labs stay isolated

Test-only conveniences live in lab content/behavior hooks, not production branches tied to lab ids.

## Cross-device workflow

GitHub coordinates Windows/local and Android/cloud work.

At the start of local work:

```bash
git status
git switch main
git pull --ff-only origin main
```

Use focused commits on the authorized working branch (`main` by default). Reuse an existing explicitly requested PR for in-scope refinements; do not create a new branch or PR without the owner's explicit request. Push before changing environments, and never overwrite newer remote work merely because a local checkout is older.

## Session handoff protocol

At the start of a coding session:

1. read `PROJECT_CONTEXT.md`;
2. read `CURRENT_WORK.md`;
3. read `README.md`;
4. inspect the current GitHub/local branch and latest commits;
5. inspect the relevant implementation and contract docs.

At the end of a project change:

1. update code/assets;
2. run available validation;
3. update `CURRENT_WORK.md` for status/next steps;
4. update `PROJECT_CONTEXT.md` for durable decisions;
5. update the affected system contract(s);
6. commit and push;
7. inspect the exact pushed commit's Godot CI and Pages workflow through their terminal results; a queued or running workflow is not validation;
8. if either fails, inspect the failing job logs, fix the root cause or rerun a transient infrastructure failure, then repeat validation without weakening the gates;
9. verify public Pages build-info.json and the public asset verification step match the exact commit; for requested PRs verify their preview instead;
10. report completion only after both build and deployment are successful. If an external blocker or execution/session limit prevents completion, explicitly report the unresolved blocker and the last verified state; never call a pending deployment complete. The owner should not have to discover failed builds.

For hosted browser smoke, use the Ubuntu 24.04 runner's preinstalled runtime libraries and pinned Playwright Chromium without unrelated apt updates; retry transient npm/browser downloads and require a successful browser launch and full smoke test.

## Extensible production campaign

The practice encounter `tutorial-00` precedes Destruction and preserves the original starting roster. The original campaign contains `tutorial-01` (elimination/destruction), `tutorial-02` (escort-king), `tutorial-03` (capture-king) and `tutorial-04` (survive). New levels use the same CSV contract and are discovered by stable ID and `next_level_id`; the catalogue validates one connected linear chain and derives ordering/entry from links, not row order. No fixed count or production ID list. The runtime starts from the validated root, builds selected levels and resolves the successor of a saved encounter from the current catalogue. Keep CSV IDs stable to preserve progression and session compatibility. Independent synthetic QA fixtures remain separate. See [integration instructions](game/README.md#añadir-niveles-de-campaña-sin-modificar-código).

## Mission king rules

Every campaign escort mission (including `tutorial-02`) instantiates an extra `missionKing: true`, placed from `mission_king_x/y` in `balance/levels.csv`. It is player-controlled, predeployed, locked, free and never carried/evolved. Survival (`tutorial-04`) has no extra mission king and any active player unit can survive its configured rounds. Losing the ordinary king does not cause defeat. Notebook mission copy is derived from level victory rules and localized through `locales/texts.csv`.

## Arena encroachment
After completed combat action #10 (configurable per campaign level in `balance/levels.csv`) each subsequent action causes one new permanent wall, unless standard victory has already occurred. Candidate walls must preserve legal actions for both sides, geometric connectivity between teams and an escort route. If both sides can move and none is valid the player loses and the current level restarts. If either side already lacks legal actions, defer new warnings and let the normal skip/draw lifecycle run; resume warnings when both can move. Dynamic obstacles and RNG seed live in `GameState` and session saves; AI resolves seeded closure exactly at every searched ply within its time budget. See `docs/BALANCE.md`.

## Collapse warning and destruction

The arena warning begins at action `encroachment_start_action - 1`, and each subsequent completed action resolves the previous warning and selects another. Pieces or captured prisoners still on the warned tile are destroyed with no recruitment; victory is checked again after the closure. `pendingClosure` is persisted in session state and restored for deterministic continuation. Walls are smaller and visually animated; the warning is animated independently, and both respect reduced-motion preferences. Rules copy is maintained in `locales/texts.csv`.

## Asymmetric capture mission

In `capture-king`, player wins if enemy king is captured/destroyed; enemy wins only by eliminating all active player pieces. The player's king is ordinary material in this mission and its loss does not deactivate the remaining band. The AI protects its own king, and does not score a player-king assassination as terminal success.


## Temporary campaign playtest selector (PR #22 extension, 2026-11-11)

- The former mechanics labs are retired from the registry. The legacy notebook settings dropdown lists the real campaign catalogue in link order.
- `?level=tutorial-XX&lab=1` starts an isolated test run, using `balance/player-presets.csv` for the carried player band; normal campaign mode and `?level=tutorial-XX` still use real progression/session state.
- `player` faction and `special` piece placeholders resolve dynamically to the selected playable faction, while recruit factions remain as configured.
- The selected test roster remains in reserve for the standard budgeted three-wave deployment. Test results must not clear, overwrite or advance normal save/progression data.
- Escort goal markers are generated from the exact `targetRow` victory rule and skip blocked cells; they are non-interactive visual feedback, not new game rules.
- The previous mechanics-lab factories/behavior are no longer required for the application. Development `scenario-*` fixtures and engine-level mechanic tests remain independent.

## Survival rounds HUD and intentional disadvantage

Survival (`tutorial-04`) has an asymmetric 20-point player budget against 30 enemy. Survive eight completed enemy turns (including skips) with at least one active band unit. No extra protected king. `src/core/survival.js` drives a fixed localized countdown; saved `roundsElapsed` restores progress. Legacy saves are migrated by discarding the obsolete free king. Elimination of all enemies remains an early victory alternative.

## AI profile balance tables

Six CSV files live under `balance/`: piece costs, campaign levels, enemy formations, obstacles, tactical `ai-profiles.csv` and test-only `player-presets.csv`. The runtime reads AI profiles at startup and levels refer to them by `ai_profile`. The shared minimax uses the profile's evaluation weights and tactical threat/chase/king safety scores; survival assault also reads the profile's elimination, attacker preservation and destruction bonuses. Levels still configure search depth, randomness, delay and aggression independently. Maintain level CSV + profile CSV foreign-key validation and do not hardcode profiles into game logic.

## Stacked prisoner rescue (QA-007)

If multiple friendly prisoners share a vacated tile, release only the first in stable roster order; remaining prisoners stay frozen and can be rescued on subsequent exits. Applies to normal moves and shield displacement. One physically active unit per cell is invariant; do not destroy or relocate additional prisoners implicitly.


## 2026-12-11 — Toolkit y migración propuesta

Adoptar [Game Design Toolkit @ 53c38e8](https://github.com/diegosdlc/game-design-toolkit/tree/53c38e88dfa88249a5a028c9f482478010195c58) como estructura documental: design-docs/ (Pitch, GDD, Art Bible y TDD), guidelines/ y openspec/. Los documentos de docs/ siguen siendo contratos técnicos vigentes; los CSV actuales y el código/tests prevalecen sobre entradas históricas desfasadas. OpenSpec se adopta para cambios futuros; seguir directrices y actualizar artefactos antes de implementar. Los nuevos documentos de diseño son borradores y sus hipótesis no son decisiones aprobadas.

El navegador sigue siendo plataforma de distribución oficial. [Plan Godot](design-docs/GodotMigrationPlan.md) y [cambio OpenSpec](openspec/changes/godot-migration/proposal.md) proponen una migración paralela, sin sustituir el runtime de main hasta obtener evidencia de paridad y aprobación. Para la implementación de la migración usar rama independiente según ese plan; el flujo habitual no cambia para esta actualización documental.

Aclaración de baseline: balance/ contiene seis CSV (cinco de producción y un preset); los valores históricos de supervivencia en este documento no son normativos. levels.csv actualmente indica 24 puntos del jugador y 20 rondas; la desigualdad con el rival es intencional. Consultar CSV y tests antes de cambiar reglas.


## Godot migration branch — active engine version

For the owner-requested migration PR #35, work on migration/godot rather than main. Godot 4.8 stable is the target pinned in the project feature, CI installer and matching export templates; retain GDScript, GL Compatibility and single-thread Web. The 4.5.1 baseline is preserved at 448e1831da626d85058b5530d5004df79ec66806. Require differential rule/deployment tests and Web smoke before publishing any updated build. Legacy main remains the production reference until approved release. See design-docs/GodotMigrationPlan.md and game/README.md.


## Optional 3D presentation direction

Owner requested a 3D table/board and figures with the existing isometric-like fixed composition and a homemade (casero) feel. Omit notebook from first spike. Preserve Web Compatibility and browser target. Rendering must remain a view of authoritative state; both 2D and 3D labs share controller and core engine, no gameplay changes. Use provisional low-poly meshes, cheap lighting, no real-time shadows; measure on actual mobile browsers before committing to production 3D art. `game/scenes/table_lab.tscn` is the optional test scene, not a release replacement.

Web preview publication requires successful end-to-end browser CI. Layout-dependent diagnostic coordinates must be read after Control container layout has settled; browser smoke drives real mouse input and does not inject gameplay commands. Keep failed-run screenshots for diagnosis.


### Editable 3D art contract
Owner requested visual editing: authoritative static art in res://render/table_world.tscn and six reusable res://render/pieces/*.tscn; runtime instantiates those resources, never regenerates the table or figures. Board cell names/coordinates and piece root/marker contracts documented in game/README.md. Keep state, picking, animation, faction tint and transient effects code-driven. Owner selected 16:9 landscape and 9:16 portrait reference compositions with centered portrait content and extendable table background; implementation remains a separate responsive UI task. Do not change rules or balance.


## Physical notebook prototype
The owner approved an in-world 3D book, with Rules, Options and Mission bookmarks, multipage navigation and a camera close-up. Use the editable table_book.tscn under TableProps/Left; text is staged from locales/texts.csv, rendered to a SubViewport texture. Ray-to-page coordinates route mouse and touch without changing game state; leaving reading mode restores the previous camera. Keep the temporary playtest controls and do not claim full localization or AI settings until implemented.


## Physical deployment budget cards

Owner approved two landscape 3D cards, printed typography and clean paper borders, green player/red enemy with handwritten point tallies only. The three columns report exact per-wave quotas and costs from the deployment engine. Keep initial enemy points separate and support old saves without guessing historical waves. No player/AI labels, tape or torn paper. Cards stay on the table during combat with immutable deployment history. Message piles enter with a staggered physical landing and have no floating pending/read labels. Cards use 960×640 textures on 3×2 world-unit props; placement is editable in table_world.tscn.


## Captured pieces — 3D presentation
Captured units are represented by scaled copies of their original piece models around the perimeter of the capture square, not stacked colored discs. Preserve piece type, team/faction and evolution indicators. Keep the active piece in the center and all prisoner markers outside the active-piece picking registry. No gameplay-rule change.

## New campaign and Web diagnostics

The faction picker shares the campaign starting roster and the board piece renderer. Loading an existing save bypasses selection. Changes to interactive overlays must refresh read-only browser diagnostics after layout even when the board and camera stay still. Exercise these transitions through real canvas input before publishing.

Faction selection is part of the continuous 3D table. Keep the closed book, the bands and the board in the same world and use its camera for the entire route. TableProps/Far anchors the preview. The printed cards use localized text and the pieces share the gameplay renderer. Cancelling leaves the save intact.

## Continuous tabletop transitions

Keep physical props attached during camera travel. The closed cover and open notebook share the same three bookmarks. Reading leaves both message piles in place and suspends card picking. Only leaving the campaign withdraws the piles. Temporary faction props must clear the destination frame before cleanup. Check intermediate frames and object identity when testing transitions.

## Victory and survival

Campaign wins use one foreground print animation. Continue resolves the next encounter from the active catalogue and preserves the existing carry rules. The terminal win returns through the book to the saved main menu. The mechanical counter belongs to Board/SurvivalCounter and derives remaining rounds from the turn engine. Never decrement on individual player actions. Keep the counter on the table parallel to the player’s back rank, with visible depth and a clear gap from the projected board rim.

## Campaign phase transitions

Every campaign encounter opens with a deployment notice. The player confirms each of three waves with the coin before the AI deploys. After the last AI placement, slide unused reserves out of view, then bring in the survival counter if applicable. Announce play and give the player the first move automatically. Survival test links must retain the campaign AI across restarts and mission changes. Announcements wait for table animations and precede training cards. Restoring a saved phase skips its notice. Saves without `deployment.firstTeam` may already have the current enemy wave committed.

## Adaptive Godot audio
Music and SFX are independent presentation controllers attached to the tabletop; the physical speaker is the sole music control. The book contains localized audio credits, not music playback. Per-level OGG stems/fanfares, event-named SFX and source/license records follow [docs/AUDIO.md](docs/AUDIO.md). Keep audio out of simulation, AI and saves; preserve Web compatibility and safe missing-asset behavior.

## Alcance de campaña y banda (2026-12-26)

La campaña final tendrá de 5 a 20 niveles. El máximo de diez piezas se aplica a la banda completa que continúa, incluidos supervivientes, piezas sin desplegar y reclutas aceptados. Cuando falten plazas tras la victoria, el jugador decide si sustituye piezas por capturas. Esta decisión está pendiente de implementación. El modo infinito con escenarios procedurales se estudiará por separado. Véanse la [ruta de optimización](docs/OPTIMIZATION.md) y el [cambio OpenSpec](openspec/changes/optimize-turn-performance/proposal.md).
