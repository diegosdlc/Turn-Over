# Turn Over — Current Work

Last updated: 2026-12-26

## Project naming

The official game name is **Turn Over**. Historical working names **Bandas del Tablero** and **Chess Project** are no longer product names. Existing browser-storage keys remain unchanged as legacy technical identifiers until an explicit migration is implemented.

## Godot main — current work

Owner requested the 3D view as the sole navigation. Main scene is `table_lab.tscn`; removed both 2D prototype scenes and their return navigation. Existing free scenario remains the default, with real presets and continuous manual campaign in the same view. Pages publishes tested Godot exports for main and same-repo PRs; JS remains the parity oracle. CI and physical device validation are pending; AI, final UI and save migration are not complete.

### Table and camera zoom

Expanded only the tabletop by 1.5× on X/Z (22.2 × 18.75 world units); board and piece geometry stay unchanged. Added editable `TableProps` markers outside the board and centered orthographic zoom (40–125%, wheel and touch-friendly buttons, Tablero 100%, Mesa 40%). Camera size adapts to viewport aspect before applying zoom. No prop art or pan yet. Headless/browser checks extended; verify CI and real touch devices.

### CI and Pages reliability

The zoom build (70b672d, run 49585519118) exported and was published, but Godot logged unsupported `%g` formatting errors during deployment while returning success. Fixed UI formats and added strict engine-log checks for import, headless tests and export, plus browser console/network error assertions and PR CI. Pages publishes only an exact verified SHA, with build identity and asset hashes, explicit failure for a failed current-main build, cache-aware entrypoint and post-deploy public identity/hash checks. Current pipeline validation pending; use root `build-info.json` and the Actions summary to identify the public build.

### Table expansion and navigation

Tabletop enlarged to 29.6 × 25 world units (2× original); 8×8 game grid and pieces unchanged. Orthographic pan on table plane, bounded to tabletop, with mouse or single-finger drag; pinch zoom anchored to midpoint, 30–125%, and Tablero/Mesa reset center as well as zoom. Taps resolve only on release without dragging; multi-touch cannot trigger a board action. Updated headless and browser gesture tests. Physical mobile verification pending.

### Contextual attacks

Legal enemy-target attacks show two separate floating buttons: green Capturar on the left and red Destruir on the right. No Cancelar button; tapping the table dismisses the choices without consuming a turn or losing the selected attacker. Buttons follow camera projection; only their actual hit areas intercept touch. Headless and browser tests updated; CI/device verification pending.

### Browser CI infrastructure and completion policy

Run 49593743714 (split attack buttons) passed strict Godot import, all headless checks and web export, then failed at Playwright dependency installation because Microsoft's unrelated Ubuntu apt repository returned HTTP 403. Removed the unnecessary apt update from Chromium setup on hosted Ubuntu 24.04; retry pinned npm/browser downloads and require an actual Chromium launch before running the existing browser smoke. No test gates removed. Owner requires end-to-end CI and verified Pages publication before declaring a change complete; recorded in PROJECT_CONTEXT.md. New run must be checked.

## Legacy main baseline (reference)

`main` is the source of truth. Current gameplay already includes the tabletop level UI, faction selection, deployment, tutorial obstacles, reusable mechanics labs, facing-aware pieces, campaign progression and the first complete set of piece evolutions.

## Level UI

- The level uses the tabletop composition with board, notebook and compact game controls.
- The notebook exposes **Banda**, **Misión**, **Reglas** and **Ajustes**, with multi-page sections.
- During deployment, **Banda** hosts the lineup/deployment panel while the other notebook sections remain available.
- Fine music volume lives in notebook settings; the compact mute control bridges to `AudioManager`.
- The pause dialog blocks board interaction, but engine-level AI timer/state pausing remains pending.
- The menu-to-level shared-notebook transition animation remains deferred until the level composition is stable.

## Pre-match deployment and point budget

The deployment system supports lineup selection by point budget.

- Levels opt in through a declarative `deployment` block. The tutorial uses `team: 'player'`, rows `[6, 7]` and a point limit resolved from balance data.
- The complete carried player roster starts off-board and in reserve for budgeted levels.
- Placing a piece selects it for the encounter and spends its base/evolved cost.
- Unselected pieces remain in campaign reserve, cost zero for the encounter and are inactive for movement, AI and victory detection.
- Placed pieces can be repositioned or **Retirar** to refund their cost.
- `GameState` validates affordability, board bounds, normal/evolution-expanded deployment rows, occupied cells and blocking `boardElements`.
- **Iniciar partida** appears when at least one participating piece is validly placed and the lineup is within budget. Spending the full budget is optional.
- Alternating deployment uses 3 rounds with a point cap of exactly one third of the level budget, without a piece-count quota or carry-over. The enemy uses an independent three-round point budget derived from its reserve formation.
- Session schema `7` persists alternating deployment rounds and commitments; schema-6 saves remain loadable.
- Reset returns the deployment roster to reserve and spent points to zero.
- `balance/` CSV files are the runtime source of truth for costs, level limits, rival formations and obstacle positions.
- Four campaign levels are linked in order: destruction (21), escort (24), capture of king (27) and survival (24 player vs 30 enemy points). The survival disadvantage is intentional.

See `docs/DEPLOYMENT.md`, `balance/` and the four files in `balance/`.

## Piece evolution and carried roster

- Peón+, Caballo+, Alfil+, Torre+ and the Rey+/Reina+ pair are implemented.
- A base pawn can evolve immediately on reaching the opposite edge.
- Between victorious encounters, only pieces that **participated and survived** evolve.
- Pieces left in deployment reserve carry forward unchanged; they do not gain a free evolution for an encounter they did not play.
- New recruits join without evolving and become eligible after participating in and surviving a later encounter.
- Rey and Reina require joint participation/survival for the between-level royal evolution.
- Evolved pieces use the higher deployment cost configured in `balance/`.
- `tutorial-01` unlocks `tutorial-02`, which uses the complete carried roster for the next deployment choice.

See `docs/EVOLUTION.md`.

## Piece facing

- Units have explicit `facing`: `north` or `south`.
- `team`, origin `faction` and `facing` remain independent.
- The tutorial starts player pieces facing north and enemy pieces facing south.
- `GameState.setFacing()` and `GameState.turnAround()` are authoritative orientation operations.
- All pieces select `north` (up on screen) or `south` (down on screen) from the projected vertical component of completed displacement, including logical east/west moves on the isometric board. Approximately lateral moves retain their facing. Pawns now turn when their actual direction changes, not simply because they reached an edge. Applied to player, AI, captures/destruction, shield-rejected moves and royal swaps. The persisted facing drives artwork; movement/AI rules are unchanged.
- `AssetRegistry.pieceAsset()` supports optional artwork by faction, piece type and facing, with CSS token fallback.

See `docs/FACTIONS_AND_BANDS.md`.

## Mechanics labs

- Registered labs automatically become addressable by level id and appear in **Ajustes → Laboratorios de mecánicas**.
- Lab-only conveniences use generic level behavior hooks rather than hard-coded lab ids in core systems.
- `facing-lab` validates orientation/art selection.
- `pawn-evolution-lab` validates pawn evolution and evolved-pawn movement/capture cases.
- `deployment-budget-lab` exposes base and evolved versions of all six piece types simultaneously with a 50-point budget, using the production deployment/affordability rules. It is available directly through `?level=deployment-budget-lab` and from the lab list in settings.

See `docs/MECHANICS_LABS.md`.

## Tutorial obstacles

- The tutorial declares three blocking `boardElements`.
- Blocking squares cannot be occupied or captured onto; sliding movement stops at them and knights may jump over them without landing on them.
- Human and AI use the same legal-action generator.
- Frozen-piece pass-through remains separate from solid board obstacles.

See `assets/board-elements/README.md`.

## Session and turn lifecycle

A session snapshot is saved during deployment, after play starts and after each completed move. Schema `7` stores the selected faction, serialized units (including facing, evolution and reserve participation), active turn, finished state, team evolution uses, lifecycle phase and completed survival rounds (`roundsElapsed`). Schema-6 snapshots still load (missing round counters default to zero), and in-progress legacy deployment continues in classic mode. Completed encounters clear the in-progress session; campaign progression remains separate in `ProgressionStore`.

The no-legal-moves lifecycle is implemented: a side with no legal move loses its turn; if neither side can move, the encounter ends with **Tablas** and offers **Reiniciar encuentro**.

## Factions and starting bands

Playable factions are **Verde** (alfil), **Roja** (torre) and **Amarilla** (caballo). A new starting band contains rey, reina, peón and the selected faction's special piece. Campaign opponents are **Roja → Amarilla → Roja → Amarilla**, from `tutorial-01` through `tutorial-04`.

The green faction pawn uses turquoise glass WebP sprites: north shows its back at a three-quarter angle, south shows its front. The asset is selected from the piece's origin faction and its explicit facing, independently of controlling team. Other pieces retain the CSS chess-token fallback.

## Quality roadmap / next focus (2026-11-30)

The technical audit and automated testing backlog are tracked in [docs/QA_ROADMAP.md](docs/QA_ROADMAP.md). **QA-001** (worker final-result handler): CI and deployment passed; browser verification remains in QA-008. **QA-002** (AI action validation and bounded recovery): fix and regression suite passed CI; browser verification remains in QA-008. **QA-003**: shared combat transition and parity tests passed CI; browser verification remains in QA-008. **QA-004**: shared turn lifecycle and exact seeded closure at every search ply passed CI; browser verification remains in QA-008. Profile search cost in QA-016. **QA-005**: seeded decisions and deterministic node budget passed CI; browser verification remains in QA-008. See [docs/DETERMINISM.md](docs/DETERMINISM.md). **QA-006**: versioned command replay and CLI passed CI; browser export verification remains in QA-008. See [docs/REPLAY.md](docs/REPLAY.md). **QA-007**: seeded generative invariants and shrinking passed CI; first generated failure (stacked prisoners) fixed and preserved as regression. See [docs/INVARIANTS.md](docs/INVARIANTS.md). QA-008 next. Address each task individually, adding regression evidence and updating its status.

## Remaining work / next focus

- implement engine-level pause semantics for AI timers/state;
- replace placeholder notebook content with final level-specific content;
- implement the menu-to-level notebook transition animation;
- replace placeholder obstacle/facing/evolution artwork with final production assets;
- iterate the four balance CSV tables as gameplay tests establish suitable costs, budgets and level layouts.

## Local development

Open the project through an HTTP static server rather than `file:///`.

Before implementation on Windows:

```bash
git status
git switch main
git pull --ff-only origin main
```

Then read `PROJECT_CONTEXT.md`, this file, `README.md`, the relevant contract in `docs/`, and the relevant source files. Commit and push durable changes before changing device/environment.

## Current campaign balancing

The production campaign has four CSV-driven encounters: `tutorial-01` destruction, `tutorial-02` escort, `tutorial-03` capture and `tutorial-04` survival. All use three-wave alternating deployment. The rival king begins at the configured square; further enemy units prefer their configured positions when each deployment wave is placed. Debug scenarios and labs remain separately available. Automated CSV validation covers budgets, victory conditions, enemy lineups, obstacles and invalid CSV inputs.

## PR #20 extension — special king and mission page

Escort adds an independently identified player-controlled mission king, fixed at deployment start, marked on board and in notebooks, cost-free and excluded from carried rosters and deployment quotas. Its loss ends the escort mission. Survival has no special king: any active unit may survive the timer. Level-specific mission descriptions now appear in the mission notebook, with ES/EN localization.

## Deployment integration verification (PR #20)

Reviewed GitHub Actions Pages deployment for PR #20: the latest Pages run reported success and included `preview/pr-20`; earlier failed statuses were unit tests, not Pages deployment. Added static asset and syntax checks so missing module imports or invalid JavaScript in browser-only entrypoints fail CI. Ensured the mission king is visibly marked in the in-game band notebook and updated stylesheet query versions to invalidate old browser caches.

## Progressive arena closure
Four campaign levels close one extra tile per completed combat action from action 10, using the `encroachment_start_action` balance CSV column. The scheduler excludes occupied cells and preserves moves for both teams, shared geometry and the escort goal path. No candidate results in player defeat and automatic level reset only when both sides have legal moves. Existing immobility defers warnings and lets the normal skip/draw rule run. Blocked cells, action count and RNG seed persist with the session. AI search includes a one-ply closure projection and space heuristic. Scenarios and labs keep this off unless explicitly configured. `tests/encroachment.test.js` covers corridor, prisoners, counts, persistence and AI simulation.

## Preview: warning and tile collapse

A pending closure is previewed one combat action in advance. The warning and smaller wall have CSS entry animations; the current warning is stored in `pendingClosure` and restored on reload. If an active piece or frozen prisoner moves onto the warned tile before the wall arrives, it is destroyed when the tile collapses and terminal objectives are evaluated again. The rules notebook and balance guide describe the hazard in Spanish and English.

## Capture-king objective correction

Capture is deliberately asymmetric: only the defender's (enemy) king is a terminal target. The defending AI must eliminate the full player band to win. Removing the player's king does not disable remaining pieces or end the battle. Mission text is updated in Spanish/English and the AI objective evaluation now rewards defending its own king, without granting a royal-target bonus for killing the player's king.

## Piece action animations (PR preview, 2026-11-11)

The board presentation now plays visual-only CSS feedback without changing combat rules or serialized state:

- A placed piece fades into view with a short glow/starburst; AI deployment waves receive the same cue.
- A selected piece raises and gently floats until it is deselected or moved.
- A completed movement floats across the projected board coordinates to its target, for both player and AI (including capture, destroy and deployment reposition).
- Captured prisoners remain visibly bound with a chain graphic, and a short chain burst announces capture.
- A crossed-swords burst announces destruction.
- All effects are ignored when the user prefers reduced motion. They are not persisted or replayed when loading saved sessions. The AI waits for movement visuals before taking its next action.

Animation geometry and timing live under `src/render/animationGeometry.js`, presentation under `src/render/BoardRenderer.js` and `src/styles.css`, and triggers under `src/main.js`. Run `npm test` and verify visually on mobile and desktop, including resumed battles and alternating enemy deployment.


## 2026-11-11 — Campaign playtest picker (PR #22)

The old mechanics-lab menu has been repurposed as **Pruebas de campaña**: the four production level IDs now appear in the same settings dropdown. Selecting a level opens `?level=<id>&lab=1` with the current player faction, using a separate editable roster in `balance/player-presets.csv`. Normal `?level=<id>` behavior remains unchanged. Test-mode victory, restart and next-level navigation are isolated from normal session saves, campaign unlocks and carried-band progression; the three-wave deployment and budget apply as in production.

Escorts mark all non-blocking cells in the victory target row, with a visual goal flag. The marker updates with arena closure and respects reduced-motion settings.

The former facing, pawn, budget and victory labs have been unregistered/retired. References above describe the previous baseline; consult `docs/MECHANICS_LABS.md` for the current temporary workflow. Verify through unit tests and visual browser checks for the destination markers, faction-specific CSV presets and preserved normal saves.

## Survival objective and visible HUD (2026-11-11)

The fourth campaign level has an intentionally smaller player deployment budget (24 points against 30 enemy). It no longer adds the free protected king; any active player unit surviving eight completed enemy turns (or enemy skips) earns victory. Losing the regular king does not end the encounter. A fixed localized countdown is displayed during combat and restored from saved sessions. Old survival saves drop the obsolete mission king automatically. See `docs/BALANCE.md`.

## AI profiles from CSV (2026-11-11)

The five runtime tactical profiles `balanced`, `defensive`, `interceptor`, `hunter`, `aggressive` live in `balance/ai-profiles.csv`. Each campaign level selects its behavior via `balance/levels.csv` column `ai_profile`. The level still overrides search depth, randomness, delay and (for survival) aggression. Profile fields weight material, mobility, objectives, chase pressure, capture threats, king safety, survival eliminations and willingness to sacrifice. The shared minimax, legal moves and terminal goals remain unchanged. CSV parser validates references, duplicates and numeric ranges.


## 2026-12-11 — Alineación documental y plan Godot

Se incorporan los cuatro documentos del toolkit en design-docs/, sus directrices y el cambio OpenSpec godot-migration. El port aún no se inicia. Siguiente paso de la migración: M0 (baseline, fixtures, navegador y rendimiento), seguido de M1 (spike Web monohilo). El backlog [QA](docs/QA_ROADMAP.md) permanece vigente, incluido QA-008. Main conserva JavaScript, assets, pruebas, balance y despliegue actuales. Los apartados históricos que describen 8 rondas de supervivencia y cuatro CSV no representan la configuración vigente; consultar balance/levels.csv (20 rondas) y las seis tablas. No se han ejecutado tests del motor en esta actualización documental.


## 2026-12-14 — Godot migration initiated

Branch migration/godot created from c1b7ff4. Initial Godot 4.5.1 project, single-thread Web preset, canonical CSV/music staging, technical grid/input/audio/storage probe and CI artifact workflow added. See [M0 evidence](docs/GODOT_MIGRATION_BASELINE.md) and [local workflow](game/README.md). M0/M1 remain open; public Pages preview, actual device tests, measurements, replay/save fixtures and approval pending. No legacy runtime, balance or stable deploy workflow changed.


### Preview follow-up
The initial CI run 49310793054 passed legacy tests and the Godot headless smoke test. Web export failed with a blank configuration error; enable ETC2/ASTC import (required by the mobile texture export option, as in Wyrmalist) and rerun. Browser verification remains pending until CI succeeds. The Pages publisher must use the compiled artifact, never the source archive, for the migration PR.


### Preview CI: runner compatibility
Run 49312100516 confirmed the ETC2/ASTC fix: headless tests, single-thread Web export and artifact upload all passed. Chromium dependency installation failed because ubuntu-latest resolved to Ubuntu 26.04, unsupported by Playwright 1.56.1. Pin the Godot Web job to ubuntu-24.04; keep the browser smoke test and successful-CI deployment gate. Production runtime unchanged. New CI and public preview verification pending.


## M2 — Combat rules first increment

M1 CI 49313279375 passed (legacy, Godot headless, export and Chromium); public prototype confirmed by owner. Full M0/M1 device and performance evidence remains open. Owner requested starting the rules port. Added pure combat state, legal action ordering, capture/destroy and single prisoner rescue, promotion/facing, rook shield, royal swap, four victory rules, skip/draw, seeded warning/closure and campaign carryover. Added JS-generated differential fixtures and a manually controlled synthetic rules lab in the preview. No AI or production deployment/level builder yet; development hooks, full CSV validation, save/replay migration and device tests remain pending. CI not yet verified for this increment. No changes to the legacy JS engine or stable release.

Parity CI 49314884031: legacy tests passed; the JS fixture generator needed the existing Node file-fetch adapter for balance CSV imports. Added the same --import used in npm test. Re-run pending.


## M2 — Production campaign and manual deployment

Added native campaign CSV loading and gameplay validation, faction-specific initial/preset/carry rosters, actual formations/obstacles/objectives, manual enemy/player waves, cost quotas, locks, refunds, expanded knight deployment, and next-level carryover. Retained the original synthetic lab as a separate option. AI intentionally excluded; enemy wave partition is deterministic and manual placement required. Legacy saves/replay migration, full i18n/tutorial presentation and final UI remain later phases. Differential deployment tests and browser build pending CI. No change to stable game.


## 2026-12-15 — Godot 4.8 stable upgrade

Owner requested compatibility check and upgrade. Godot 4.8 stable (released 2026-12-10) replaces 4.5.1 on migration/godot; pin editor, templates, project feature and active design/OpenSpec contracts together. Preserve Compatibility, single-thread Web, gameplay and original CSVs. Previous validated 4.5.1 baseline: 448e1831da626d85058b5530d5004df79ec66806, CI 49317558217 (success). New version must pass existing headless combat/deployment differential tests, lab initialization, Web export and Chromium smoke before preview publication. Real device and editor-on-Windows validation remain open. No changes to main, Wyrmalist or the JS engine.


## 2026-12-15 — Optional 3D table spike

Godot 4.8 upgrade CI 49520797815 passed. Owner requested a real 3D board and table at the previous isometric-like angle, homemade feel, no notebook for now. Added optional table_lab.tscn sharing rules_lab.gd and a presentation-only table_board.gd (low-poly primitive figures, wooden planks, layered card board, orthographic camera, ray-to-cell picking, short movement tween). Default to existing synthetic scenario for rapid combat, retain real CSV modes and the 2D reference lab. No gameplay/AI or production art changes. Browser smoke now exercises actual canvas clicks and records 3D screenshot; device performance and final look remain open. Preview gated by CI.


### 3D preview CI follow-up
Run 49541226120 passed all headless tests and Web export but timed out entering the 3D scene in Chromium. Downloaded evidence (artifact 16879928172): before and after frames show the unchanged menu, not a 3D rendering error. Likely premature Control layout coordinates or compressed synthetic mouse input. Publish diagnostics only after two process frames and nonzero layout; refresh on button rect changes, use held mouse press, log actual canvas coordinates and browser errors. Keep the end-to-end menu/selection/movement test and successful-CI Pages gate intact. No gameplay changes; revalidation pending.


## Editable 3D world and models
CI 49552528898 passed actual Chromium 3D selection and movement; owner confirmed versioned Pages preview. Replaced procedural static art with a saved Node3D world and six reusable piece scenes using equivalent provisional geometry. Preserve authored base tile materials and camera size while adapting runtime highlights/fit. Dynamic obstacles and tokens remain procedural. Added scene identity/material isolation checks to the existing smoke test; new CI and local editor visual check pending. No changes to rules, stable release, or final layout.


## Libro físico 3D — prototipo
Libro en TableProps/Left, apertura y cámara de lectura, seis páginas de reglas, misión derivada del estado, opciones de idioma del libro y música, giro de hoja y retorno a la cámara previa. Textos canónicos en locales/texts.csv. El botón Libro permite encontrarlo fuera del encuadre. No se altera el motor ni el flujo de campaña; dificultad y localización completa de la interfaz pendientes. CI, Pages y prueba física pendientes.


### Card navigation artwork

The owner reported invisible printed arrow controls after PR #43. Replace font-dependent arrow glyphs with opaque colored button backgrounds and vector Polygon2D icons, preserving ray picking, physical exchange, and outside dismissal. Added headless geometry/style assertions; current commit browser/device visual confirmation and deployment remain pending.


### Deployment budget cards

Added two physical landscape budget cards on the right of the board. Live points are drawn as pencil tallies; confirmed wave spending is saved separately without changing rules or snapshot parity. New Godot/browser CI and physical device visual verification pending.

### Budget card focus and pencil animation

Previous budget-card correction 3c6a6dab passed Godot CI and Pages. Added card ray picking, animated overhead camera focus and restoration, and sequential pencil drawing. Updated integration checks; new CI and Pages pending.

### Physical deck arrival and retained deployment ledgers

Removed floating pending/read labels and added staggered deck entrance. Both budget cards remain during combat with immutable starting budgets and final per-wave marks; added integration assertions. CI and Pages pending for this change.

### Captured piece miniatures

Replace colored capture discs with miniatures of the actual authored pieces, preserving faction, team and evolution appearance. Place up to four at corners; larger groups form a scaled perimeter line on the same square. Non-interactive and removed on rescue/destruction/reset. Added capture and multi-prisoner checks; CI and visual validation pending.

### Extensible campaign catalogue

Owner requested new campaign encounters without engine changes. Removed exactly-four validation and fixed production IDs; CSV links now determine root, order and terminal. Validate a connected, cycle-free chain; new missions reuse combat, AI, deployment and briefing fallback. Existing completed saves resolve a newly added successor and carry their band forward. The original four levels are unchanged. Godot headless, JS regression and temporary fifth-level integration passed locally. Browser Pages CI and device confirmation remain pending. The visual level editor and narrative branches are separate future changes. See OpenSpec `extensible-campaign` and game/README.md.

## Manual ilustrado del libro 3D (2026-12-19)

La apertura de Reglas deja la izquierda en blanco y muestra la portada y el índice a la derecha. Tras el primer giro se ven Misiones y Fase de Despliegue. El índice reproduce el documento como texto. La navegación sigue usando las hojas y los marcapáginas. Se mantienen los apartados de consulta anteriores. Ver `docs/LOCALIZATION.md` para editar la traducción sin modificar las imágenes.

### Faction picker and Web smoke test

New campaigns preview the three starting bands with the board renderer and confirm the selection with a stamp. The Web test opens the picker, returns without creating a save, then reopens it and selects Kundora through the canvas. The picker reports its state after layout even when the camera stays still. Check the faction picker screenshot in the Godot browser evidence artifact for visual regressions.

### Physical faction selection

The start camera travels from the closed book to a temporary arrangement under TableProps/Far. The player taps a group or its card, then uses a coin to confirm or return. The selection seal precedes a direct camera move to deployment. Load bypasses this route. Browser evidence includes the overview and focused card. The existing Blender models are unchanged.

### Continuity between the bands, the board and the book

Band withdrawal uses the destination camera framing. The far planks remain part of the table. The campaign deck keeps its pending and read stacks through book zoom, page changes and closing. The piles slide away with the return coin when leaving the campaign. One set of localized bookmarks stays on the book. Headless checks cover the last visible band frame, deck placement and bookmark identity. The browser test captures the open campaign book.

## Victory and survival feedback

Replaced the inline progression button with an animated victory print. The survival counter rolls at the end of full rounds, including enemy passes, and restores from combat state. The browser fixture at ?qa=survival isolates its save in user://turn-over-survival-qa.save. The AI replies to the player’s move in the last round. Browser evidence includes the counter and completed campaign. Native tests also exercise Continue and a newly added successor on an old save.

## Entrenamiento previo a Destrucción (2026-12-20)

La campaña comienza en `tutorial-00`. El rival usa la facción elegida, con un rey y tres peones. Las cartas se abren al entrar, al colocar la primera pieza, al iniciar el combate, al elegir el primer blanco y al aparecer la primera casilla naranja. El primer cierre se produce tras la tercera acción. Las dos últimas cartas siguen el orden real de juego. Las leídas se conservan en el mazo y en el guardado.

Se puede atravesar una casilla que solo contiene un prisionero rival, pero no terminar en ella. Las reglas de combate siguen intactas. Al ganar, Destrucción recibe la banda inicial sin bajas, incorporaciones ni promociones. Los guardados previos mantienen su misión. El tono claro del jugador también se aplica fuera del entrenamiento cuando coinciden las facciones.

## Orden de despliegue y avisos (2026-12-20)

En toda la campaña, «Fase de despliegue» precede a la primera colocación. El jugador abre cada ronda y la confirma con la moneda. La IA la cierra. Tras la tercera, «Inicio de la fase de juego» da paso al primer movimiento del jugador. Los avisos desaparecen solos y preceden a las cartas de entrenamiento. Al cargar se respetan los gastos y posiciones anteriores.

## Contador de supervivencia (2026-12-21)

El contador descansa sobre la mesa, centrado y paralelo a la fila de despliegue del jugador. La caja se inclina sobre su base para mostrar las ruedas y el lateral. La prueba de campaña proyecta la geometría con la cámara del tablero y comprueba que quede fuera del marco.

## Despliegue automático y salida de reservas (2026-12-21)

La prueba `?qa=survival-deployment` abre Supervivencia desde la primera oleada. La prueba `?qa=survival` comienza en la última ronda. Ambas usan la IA de campaña, incluso al reiniciar o cambiar de misión, y un guardado separado. Las reservas se deslizan fuera de cámara antes del aviso de combate en todos los niveles. En Supervivencia, el contador entra después de las reservas con un tamaño un 28 % menor.

## Adaptive audio (2026-12-21)
The physical speaker now controls MusicManager independently of the book. Optional level intros, base loops, trap layers, bridges and one-shot result cues are loaded by level ID; missing music uses the existing provisional MP3. SFXManager has live presentation hooks, optional numbered variants and a player pool. Settings credits replace the book's music page. Ritmo da Vitória is the shared adaptive score for menu and campaign. Browser listening tests and SFX selection remain pending. See docs/AUDIO.md.

## Plan de rendimiento y banda (2026-12-26)

Se documentaron las [mediciones de cierres y la ruta de optimización](docs/OPTIMIZATION.md). La prueba local de máscaras de bits no está integrada. El siguiente paso es versionar las posiciones de referencia y comparar la búsqueda antes y después del aviso de trampa. Quedan pendientes la gestión de sustituciones y la validación en navegador y tablet. [Tareas de OpenSpec](openspec/changes/optimize-turn-performance/tasks.md).
