# Godot migration spike (M1)

Godot 4.5.1 stable, Compatibility renderer, single-thread Web. This is a technical probe, not yet Turn Over's playable rules engine.

From repository root, stage real data and audio, then import:

```sh
python3 scripts/stage-godot-content.py
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/smoke_test.gd
```

Open game/project.godot in the editor and run the main scene. The spike reads the four real campaign levels, shows a selectable 8x8 grid, stores selection in an isolated test-only user:// file, and plays existing music on button press. It does not read or overwrite legacy saves. On tablet, stage files before opening the editor (e.g. Termux Python). The current music is reused only for this probe; rights audit remains pending.

Web export with matching 4.5.1 templates:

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
