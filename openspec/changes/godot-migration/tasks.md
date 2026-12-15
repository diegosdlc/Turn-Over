## 1. Baseline and viability
- [ ] 1.1 Record JS SHA/build, npm test, fixtures/replays, known QA issues and save schemas; capture screenshots and performance baseline.
- [x] 1.2 Pin Godot 4.8/templates and create separate implementation branch with game/project.godot.
- [ ] 1.3 Export web spike with input, CSV, audio and storage; publish preview under Pages subpath, test real devices, set performance budgets and record gate decision.

## 2. Engine and content
- [ ] 2.1 Port CSV readers, localization and validation; retain single canonical sources.
- [ ] 2.2 Port GameState, legal actions, shared TurnEngine, closure, objectives, evolution and campaign.
- [ ] 2.3 Port regression/invariant tests and compare canonical states and legal actions against JS fixtures.

## 3. AI
- [ ] 3.1 Port profiles, deployment and minimax with deterministic test budget.
- [ ] 3.2 Implement measurable cooperative search/cancellation/fallback; compare decisions, timing and frames.

## 4. UI and platform
- [ ] 4.1 Port board projection/input, pieces, notebook, menu, contextual controls and mission HUD.
- [ ] 4.2 Port visual feedback, audio, localization, reduced motion and current pause behavior; document existing pending work.
- [ ] 4.3 Preserve URLs and test mode; compare responsive layout and touch on real devices.

## 5. Data and QA
- [ ] 5.1 Implement validated idempotent legacy save migration, separate preview namespace, export/import and rollback data path.
- [ ] 5.2 Port replay/logging with version compatibility and canonical comparisons.
- [ ] 5.3 Add headless and browser CI, branch/PR preview builds, verify all migration requirements and relevant QA gates.

## 6. Release
- [ ] 6.1 Review results, documentation, relative links and unresolved risks; obtain owner approval before stable release.
- [ ] 6.2 Publish at current URL, smoke test and verify recoverable legacy build and data.
- [ ] 6.3 Archive OpenSpec change only after validation; remove legacy runtime only as separate approved task.


M0/M1: branch and pinned project/preset committed; see docs/GODOT_MIGRATION_BASELINE.md. Export, public preview, real devices and baseline evidence remain unverified until CI/results are reviewed; 1.1 and 1.3 remain open.


M2 first increment: combat core and campaign carryover implemented, differential fixtures generated from JS, manual lab available; full deployment and production content loading still pending. Do not mark 2.1–2.3 complete until the full parity gate passes.


M2 second increment adds actual CSV encounters, deployment, and continuous manual campaign lab. Keep M2 gate open until CI and manual testing confirm parity; AI profile evaluation is deferred to M3, as requested.


### Optional 3D presentation spike (owner requested)
- [x] Add separate editable scene and low-poly procedural presentation using existing manual lab controller.
- [x] Preserve 2D reference and Web Compatibility; no notebook or AI.
- [ ] Verify CI browser click/visual evidence and physical mobile performance; obtain owner visual approval before final art.


### Editable art follow-up
- [x] Author static tabletop, camera, environment, cells and reusable six piece scenes as editable .tscn resources; use them in the actual game.
- [x] Add static-scene identity and material independence checks to existing headless smoke.
- [ ] Verify new CI, editor camera preview and saved art edits; keep actual browser movement smoke and physical device checks.
- [ ] Implement owner-approved 16:9 / 9:16 reference compositions with centered portrait and extendable background.


### Godot-only development navigation (owner requested)
- [x] Make the 3D table the main scene; remove the two obsolete 2D scenes and return navigation.
- [x] Use successful Godot exports for Pages root and same-repository PR previews; keep JS only as parity reference.
- [x] Update headless and browser smoke contracts to require direct 3D startup.
- [ ] Verify CI, root Pages and PR preview, physical devices; final release gates remain open.

### Expanded tabletop and zoom
- [x] Enlarge physical table without scaling board/pieces; add editable prop markers.
- [x] Add bounded centered zoom, mouse wheel, touch-friendly controls, reset and overview.
- [x] Extend headless and browser tests for zoom and picking.
- [ ] Verify CI, desktop/tablet/mobile framing and real touch interaction.

### Strict build and deployment verification
- [x] Fail on Godot engine errors even with exit 0; regression test the detector and preserve logs.
- [x] Correct deployment UI formatting; assert rendered deployment state; reject browser console/network errors.
- [x] Require exact commit identity and asset hashes in Pages; verify public root and files after deployment.
- [ ] Verify first strict CI and Pages run, then physical-device checks.

### Table pan and pinch
- [x] Enlarge editable tabletop again, keeping logical grid and pieces unchanged.
- [x] Implement bounded mouse/touch pan, midpoint pinch zoom and gesture-safe picking.
- [x] Add headless checks and Chromium mouse/multitouch smoke.
- [ ] Verify CI, physical tablet/phone and browser framing.

### Contextual attack controls
- [x] Replace persistent attack controls with a target-anchored overlay and cancellation.
- [x] Route touch input to the overlay before table gestures; update projection on camera changes.
- [x] Add headless capture/destroy/cancel checks and browser mouse/touch confirmation.
- [ ] Verify CI, Pages and physical touch interaction.

### Split attack controls
- [x] Green capture on left, red destroy on right, no cancellation button; dismiss via board tap.
- [x] Limit touch hit areas to buttons and update headless/browser checks.
- [ ] Verify first CI and physical tablet interaction.

### Physical turn indicator
- [x] Add an editable 3D coin with dynamic encounter faction colors and distinct face marks, animated authoritative turn transitions, reset and end behavior.
- [x] Expose visual AI thinking start/stop hook; add headless checks for face, color, spin and cancellation.
- [ ] Connect the hook to the future AI lifecycle (including cancellation) and verify CI, browser preview and real-device appearance.

### Physical tabletop deployment
- [x] Show faction-colored reusable pieces and costs in stable reserve strips; mute ineligible units.
- [x] Replace roster dropdown with tabletop tap and drag, lift/travel/settle, and return to reserve; preserve authoritative budget and wave rules.
- [x] Add headless reserve selection, placement, withdrawal and touch-drag checks.
- [ ] Verify CI, browser preview and real phone/tablet framing and gestures.

### Coin-based wave confirmation
- [x] Replace the confirm-wave button with ray-picked tabletop coin input; preserve all deployment guards and final combat transition.
- [x] Highlight the brass rim when ready, keep faction colors unchanged, and prevent repeat confirmation during a flip.
- [x] Extend headless smoke coverage for premature tap, touch confirmation, consecutive waves and combat isolation.
- [ ] Verify CI, browser preview and real touch interaction.

### Campaign-only navigation
- [x] Remove mode selection; open the real campaign by default, retain mission and faction selection and inherited-band continuation.
- [x] Update headless and browser tests to validate campaign startup; preserve synthetic combat via explicit QA fixture.
- [ ] Verify CI, browser preview and real devices.

- [x] Remove redundant title, deployment hint, withdrawal button and numeric zoom indicator; retain physical gestures and compact status.

- [x] Remove all four camera/zoom buttons; retain wheel, pinch and pan, and exercise gesture-only camera controls in browser smoke tests.


### Physical notebook prototype
- [x] Add physical book, three bookmarks, multiple rules pages, camera focus/restore and ray-based touch/click.
- [x] Reuse canonical localized text and derive mission from encounter rules; functional notebook language and music controls.
- [ ] Verify CI, Pages, browser interaction and physical tablet/phone legibility. Full UI localization and AI settings remain pending.
