# Turn Over — Godot 3D

Godot 4.8, Compatibility renderer, single-thread Web. The only interactive presentation is the 3D table; the current controller is a manual playtest, not the finished campaign UI.

From repository root, stage real data and audio, then import:

```sh
python3 scripts/stage-godot-content.py
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/smoke_test.gd
```

Open game/project.godot and run F5: the 3D table starts directly in the free scenario. Select real presets or continuous campaign in the same scene. On tablet, stage files before opening the editor (e.g. Termux Python).

Web export with matching 4.8 templates:

```sh
mkdir -p build/godot-web
godot --headless --path game --export-release Web "$PWD/build/godot-web/index.html"
python3 -m http.server 8000 --directory build/godot-web
```

CI publishes the validated Godot export at the Pages root from main and under /preview/pr-<number>/ for same-repository PRs. A successful browser smoke is required; no legacy HTML is published by the new workflow.

The root CSV and audio remain canonical. Never edit generated staged files. M0/M1 still need real browser/device tests, audio playback and reload validation, baseline measurements and approved budgets. See [migration plan](../design-docs/GodotMigrationPlan.md).


## M2 — Combat port and rules laboratory

Use the same 3D table. The temporary lab uses synthetic lineups, manual control of both sides, four objective choices, legal destinations, capture/destroy, frozen prisoners, evolved abilities, turn resolution and seeded arena closure. It is not the production campaign or AI. To compare the migrated engine with the original:

```sh
node --import ./scripts/node-file-fetch.mjs scripts/generate-godot-parity.mjs
godot --headless --path game --script res://tests/combat_parity.gd
```

The generator uses the unchanged JS core as the oracle. Full deployment, campaign level construction/CSV validation, legacy saves and UI/AI integration remain pending. The port is not certified until the differential and browser CI pass.


## M2 — Complete manual campaign lab

The rules lab now opens actual CSV encounters. Select **Niveles reales (presets)** for independent level tests with the original preset roster, **Campaña continua** for the carried starting band and progression from level 1, or **Escenario libre anterior** for the original synthetic combat board. Faction selection changes the special piece. The player opens each of three waves and confirms with the coin. The opponent closes the wave automatically or manually in the test lab. After the last enemy placement the player gets the first move. Both phase announcements dismiss automatically. Player waves may be empty except the final lineup must contain at least one regular piece. Use Retirar to refund uncommitted pieces. Enemy manual refund is a lab-only convenience. The next level is available after a player victory in continuous mode. Reset restarts the current encounter with its initial carried roster. No persistent campaign saves are written. The current lab is Spanish and does not replicate final art, tutorial UX, or legacy save/replay migration.

## Engine upgrade

Godot 4.8 stable is pinned for the editor and export templates. Existing checkouts can pull main, stage canonical data again and open game/project.godot with 4.8. Use matching 4.8 export templates; do not reuse 4.5.1 templates. Generated game/.godot is disposable. Previous validated 4.5.1 baseline: 448e1831da626d85058b5530d5004df79ec66806 (CI 49317558217). Compatibility renderer and single-thread Web export unchanged. See [official upgrade guides](https://docs.godotengine.org/en/stable/tutorials/migrating/index.html). Device validation remains required.

## 3D presentation

Run the project (F5) or open `game/scenes/table_lab.tscn` and press F6. It starts with the existing synthetic combat encounter so movement can be tested immediately; switch to real levels or continuous campaign for deployment. The same rules lab controller and authoritative rules are used. Camera is orthographic with a fixed isometric-like angle; wooden table, layered card board and all six pieces are real low-poly meshes. Legal tiles, selected units, warning cells, walls and frozen tokens are visual state. Pieces tween between cells and mouse/touch picks resolve to logical coordinates. No notebook, production art, AI, dynamic shadows or new assets. The old 2D scenes are removed; the JS source remains an offline parity reference. WebGL Compatibility remains mandatory; real device performance and visual signoff pending.

3D browser smoke verifies direct startup and real canvas interaction after layout settles. If the test fails, inspect the browser-evidence screenshots and click diagnostics. The publisher keeps the previous successful build until all checks pass.


## Edit the 3D art in Godot

Open `res://render/table_world.tscn` in the **3D** editor (not the procedural UI wrapper table_lab.tscn). The saved nodes are the same scene the game instantiates. Select the Camera3D and use Preview to inspect the orthographic composition. Edit Table, Board, lighting, environment and materials directly. Six reusable piece models live in `res://render/pieces/`; open their .tscn files to edit geometry and materials. The runtime populates Pieces, Obstacles and Tokens from the game state; these containers are empty in the editor. Play table_lab.tscn (F6) to see a full match. Changes saved in the art scenes persist and are used by the game.

Art contract: keep the root and Camera3D, Pieces, Obstacles, Tokens and Board/Cells/Cell_00…Cell_63 node paths. The 8×8 centers are x,z = -3.5…3.5, surface y=0.18; do not move individual cells or the board origin without updating picking/grid geometry. Tile material_override must remain StandardMaterial3D; highlights duplicate materials and restore authored albedo colors. Piece roots stay at local origin, face north (-Z), and retain EvolutionRing and MissionRing children. Mesh metadata tint_role (body/pale/dark/rim) opts into faction/team tinting at runtime; remove metadata for custom fixed colors. Camera size is authored and enlarged when necessary by the fit logic; zoom applies after that fit. The tabletop measures 22.2 × 18.75 world units after the Table node X/Z scale (1.5); the board remains unchanged. Place future notebook, dice and other props under the separate `TableProps` node, using its four editable markers as starting positions on the surface (y = -0.275). Controls: mouse wheel or +/− buttons, Tablero resets to 100%, Mesa opens a 40% overview. The 40–125% centered zoom survives viewport resizing; no camera pan or pinch gesture yet. UI wrapper, dynamic obstacle/token visuals and final responsive compositions are still code-driven; no gameplay changes.

## CI and verified Pages publication

`bash scripts/godot-strict.sh <label> godot ...` fails on nonzero exits or engine errors in logs, including runtime/parse errors with exit 0. Logs and screenshots are uploaded as evidence. Browser smoke also rejects console errors and failed resources. CI exports a SHA/run/attempt manifest and SHA-256 asset checksums only after tests pass. Pages requires the exact main/PR head SHA; missing PR builds show a pending page, a failed current main build preserves the previous site and reports failure. Public `/build-info.json` records the deployed commit and run; the Pages job verifies that manifest, root entry and public HTML/JS/WASM/PCK hashes. Open the root URL rather than refreshing an old version-specific path.

## Table navigation

The editable Table node now scales X/Z by 2, making a 29.6 × 25 surface; markers under TableProps are spaced farther apart. The logical board stays 8×8 at its original scale. Drag with one finger or mouse to pan; tap/click without dragging selects. Pinch around the gesture midpoint or use the wheel/buttons to zoom (30–125%). Tablero and Mesa restore the center and normal/overview zoom. Pan is constrained to the tabletop. Existing earlier dimensions/zoom ranges are superseded. Desktop Chromium synthetic multi-touch and headless checks are part of CI; physical-device verification remains required.

## Contextual attack menu

Selecting a legal enemy-occupied destination shows independent floating buttons: green Capturar on the left and red Destruir on the right. No Cancelar button; tap the table to dismiss the choices without spending a turn or changing the selected attacker. The buttons follow pan/zoom and do not change board layout; at an edge they shift to remain reachable. Ordinary moves and deployment do not show them. Both choices use authoritative combat rules, including shields. Only the two actual button rectangles intercept touch.

Hosted Ubuntu 24.04 already supplies the browser runtime libraries. CI installs pinned Chromium without `--with-deps` to avoid unrelated apt repositories, retries transient downloads, and checks Chromium launches before the full browser smoke. Completion requires successful CI and verified public deployment of the exact commit, not just a push.


## Physical notebook
The editable model is res://render/table_book.tscn, attached at TableProps/Left. Click the closed book on the table or use **Libro** beside the faction selector. The camera approaches the book and routes wheel/pinch/drag gestures to independent reading-only zoom and pan. Zoom runs from 100% (full spread) to 400% around the cursor or pinch midpoint. Drag the magnified spread to read either page; rolling/pinching back to 100% recenters it. Magnification persists across page turns and resizing, and resets on closing; the original board pan/zoom and menu pitch are unchanged. Tap bookmarks to select a section, the left/right paper to turn pages, or the surrounding table to close. Options use plain interactive setting text, not buttons. Six rule spreads, mission text from the current victory rules and book language, difficulty and credits. The camera restores the previous pan and zoom. This first iteration uses a rigid hinged paper leaf, not a curled mesh. The language setting affects the notebook only; AI difficulty is pending. No new gameplay rules or dependencies.


## Rival automático (Godot)
La campaña normal usa el rival enemigo automáticamente, incluidas las oleadas de despliegue. Los tests manuales usan `manual_opponent` o `?qa=synthetic`; `?qa=ai` habilita el rival real en el mismo escenario de prueba, sin escribir autosaves. No hay dos motores de combate. Los CSV raíz `balance/levels.csv` y `balance/ai-profiles.csv` son canónicos y se validan al cargar.
- Normal conserva los valores de la misión. Fácil reduce profundidad en 2 (mínimo 1) y suma 0,12 a la aleatoriedad; difícil aumenta profundidad en 2 (máximo 20) y reduce a la mitad la aleatoriedad. No se modifican perfiles tácticos ni agresividad. El ajuste del cuaderno se guarda en la definición de nivel del autosave; partidas antiguas adquieren los valores canónicos.
- Minimax alfa-beta con profundización iterativa, puntuación por objetivo, límite temporal de 4 s y cesión por intervalos de 4 ms al render. El retardo CSV es un mínimo de tiempo de respuesta. Las búsquedas obsoletas se cancelan; no se guarda una búsqueda en curso.
- En despliegue se prefiere la formación CSV, con alternativa legal cuando una celda está ocupada. Se respeta el presupuesto por oleada.
- La selección por límite de nodos es reproducible para tests; la profundidad efectiva en producción depende del dispositivo. No se certifica equivalencia exacta de jugadas respecto de JavaScript sin fixtures diferenciales y pruebas de rendimiento.

## Añadir niveles de campaña (sin modificar código)

La campaña se descubre desde los CSV raíz. Para añadir una misión:

1. Añadir a `balance/levels.csv` una fila `kind=campaign` con ID único y los parámetros del objetivo, presupuesto y perfil IA. Dejar `next_level_id` vacío si es el nuevo final.
2. Enlazar la misión anterior a ese ID en `next_level_id`. La raíz y el orden se deducen de la cadena; no importa el orden de las filas.
3. Añadir las piezas rivales en `balance/enemy-formations.csv`, los obstáculos (si los hay) en `balance/obstacles.csv` y una reserva de prueba válida en `balance/player-presets.csv`, siempre usando el mismo ID.
4. Opcionalmente añadir traducción del nombre y `deck.welcome.<id con guiones bajos>` en `locales/texts.csv`. Sin bienvenida propia se muestra el objetivo genérico.
5. Regenerar contenido con `python3 scripts/stage-godot-content.py` y ejecutar las comprobaciones. CI valida también un nivel adicional y la continuidad desde una partida antigua.

No editar `game/staged/`. No renombrar IDs que puedan existir en guardados. El gestor admite una cadena lineal conexa de longitud variable, no ramas narrativas todavía. Al cargar una partida, el enlace al próximo encuentro se toma del catálogo actual sin alterar el estado de combate guardado. El editor visual y sus borradores aislados serán un cambio posterior.

## Physical speaker

The editable speaker scene is `res://render/table_speaker.tscn` at `TableProps/Left/Speaker`, above the notebook. Tap its cone to mute/resume music; the −/+ keys adjust the volume in five steps, with zero muting. Raising the volume from zero resumes playback, and the five lamps and mute symbol reflect MusicManager's audio state. The original book/menu pitch is restored to −65°; the gameplay camera remains unchanged. The shared adaptive theme is Ritmo da Vitória. The speaker is a fixed table prop, accessible wherever it is in view, with world-space ray picking shared by mouse and touch. The speaker uses MusicManager directly; the initial music setting remains off and audio settings are session-local.

### Tabletop continuity

The book owns three persistent labeled bookmarks. Their hit areas use the same coordinates on the cover and on open pages. During reading, the pending and read piles remain on the table with picking disabled. Returning to the main menu withdraws the piles before clearing their contents. The board owns the far planks and the camera. Temporary band models slide outside the destination view before removal.

## Adaptive audio
See [Audio contract](../docs/AUDIO.md) for per-level OGG stems, musical triggers, SFX event filenames and credits. The speaker controls MusicManager directly, and the book includes credits under Settings.
