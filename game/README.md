# Godot migration spike (M1)

Godot 4.8 stable, Compatibility renderer, single-thread Web. This is a technical probe, not yet Turn Over's playable rules engine.

From repository root, stage real data and audio, then import:

```sh
python3 scripts/stage-godot-content.py
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/smoke_test.gd
```

Open game/project.godot in the editor and run the main scene. The spike reads the four real campaign levels, shows a selectable 8x8 grid, stores selection in an isolated test-only user:// file, and plays existing music on button press. It does not read or overwrite legacy saves. On tablet, stage files before opening the editor (e.g. Termux Python). The current music is reused only for this probe; rights audit remains pending.

Web export with matching 4.8 templates:

```sh
mkdir -p build/godot-web
godot --headless --path game --export-release Web "$PWD/build/godot-web/index.html"
python3 -m http.server 8000 --directory build/godot-web
```

CI creates an artifact named turn-over-godot-web and tests a local nested URL in Chromium. The migration PR uses the trusted Pages publisher on main to serve the compiled artifact under its PR preview path. Until CI succeeds, the preview shows a build-pending page. The root stable release remains the legacy JS game.

The root CSV and audio remain canonical. Never edit generated staged files. M0/M1 still need real browser/device tests, audio playback and reload validation, baseline measurements and approved budgets. See [migration plan](../design-docs/GodotMigrationPlan.md).


## M2 — Combat port and rules laboratory

Open the spike and select **Probar motor de reglas**. The temporary lab uses synthetic lineups, manual control of both sides, four objective choices, legal destinations, capture/destroy, frozen prisoners, evolved abilities, turn resolution and seeded arena closure. It is not the production campaign or AI. To compare the migrated engine with the original:

```sh
node --import ./scripts/node-file-fetch.mjs scripts/generate-godot-parity.mjs
godot --headless --path game --script res://tests/combat_parity.gd
```

The generator uses the unchanged JS core as the oracle. Full deployment, campaign level construction/CSV validation, legacy saves and UI/AI integration remain pending. The port is not certified until the differential and browser CI pass.


## M2 — Complete manual campaign lab

The rules lab now opens actual CSV encounters. Select **Niveles reales (presets)** for independent level tests with the original preset roster, **Campaña continua** for the carried starting band and progression from level 1, or **Escenario libre anterior** for the original synthetic combat board. Faction selection changes the special piece. Place both sides manually, enemy first, three waves; the enemy roster partition is deterministic (not AI) and the UI requires its scheduled pieces to be placed before confirmation. Player waves may be empty except the final lineup must contain at least one regular piece. Use Retirar to refund uncommitted pieces. Enemy manual refund is a lab-only convenience. The next level is available after a player victory in continuous mode. Reset restarts the current encounter with its initial carried roster. No persistent campaign saves are written. The current lab is Spanish and does not replicate final art, tutorial UX, or legacy save/replay migration.

## Engine upgrade

Godot 4.8 stable is pinned for the editor and export templates. Existing checkouts can pull the migration branch, stage canonical data again and open game/project.godot with 4.8. Use matching 4.8 export templates; do not reuse 4.5.1 templates. Generated game/.godot is disposable. Previous validated 4.5.1 baseline: 448e1831da626d85058b5530d5004df79ec66806 (CI 49317558217). Compatibility renderer and single-thread Web export unchanged. See [official upgrade guides](https://docs.godotengine.org/en/stable/tutorials/migrating/index.html). Device validation remains required.

## 3D presentation spike (optional)

Select **Probar mesa 3D** from the main probe, or open `game/scenes/table_lab.tscn` and press F6. It starts with the existing synthetic combat encounter so movement can be tested immediately; switch to real levels or continuous campaign for deployment. The same rules lab controller and authoritative rules are used. Camera is orthographic with a fixed isometric-like angle; wooden table, layered card board and all six pieces are real low-poly meshes. Legal tiles, selected units, warning cells, walls and frozen tokens are visual state. Pieces tween between cells and mouse/touch picks resolve to logical coordinates. No notebook, production art, AI, dynamic shadows or new assets. Keep the 2D lab as a reference. WebGL Compatibility remains mandatory; real device performance and visual signoff pending.

3D browser smoke uses the real menu button and canvas interaction after layout settles. If the test fails, inspect the browser-evidence screenshots and click diagnostics. The publisher keeps the previous successful build until all checks pass.


## Edit the 3D art in Godot

Open `res://render/table_world.tscn` in the **3D** editor (not the procedural UI wrapper table_lab.tscn). The saved nodes are the same scene the game instantiates. Select the Camera3D and use Preview to inspect the orthographic composition. Edit Table, Board, lighting, environment and materials directly. Six reusable piece models live in `res://render/pieces/`; open their .tscn files to edit geometry and materials. The runtime populates Pieces, Obstacles and Tokens from the game state; these containers are empty in the editor. Play table_lab.tscn (F6) to see a full match. Changes saved in the art scenes persist and are used by the game.

Art contract: keep the root and Camera3D, Pieces, Obstacles, Tokens and Board/Cells/Cell_00…Cell_63 node paths. The 8×8 centers are x,z = -3.5…3.5, surface y=0.18; do not move individual cells or the board origin without updating picking/grid geometry. Tile material_override must remain StandardMaterial3D; highlights duplicate materials and restore authored albedo colors. Piece roots stay at local origin, face north (-Z), and retain EvolutionRing and MissionRing children. Mesh metadata tint_role (body/pale/dark/rim) opts into faction/team tinting at runtime; remove metadata for custom fixed colors. Camera size is authored and enlarged when necessary by the existing fit logic. UI wrapper, dynamic obstacle/token visuals and final responsive compositions are still code-driven; no gameplay changes.
