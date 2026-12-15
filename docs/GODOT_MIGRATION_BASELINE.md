# M0 — Baseline and evidence

- Branch: migration/godot; source main commit [c1b7ff4](https://github.com/diegosdlc/Turn-Over/tree/c1b7ff47d2e90539740ce4285b2f995d29bf265a).
- Prior JS rules baseline f35cf97; documentation-only change c1b7ff4. GitHub [unit test run](https://github.com/diegosdlc/Turn-Over/actions/runs/48819978374) and [Pages run](https://github.com/diegosdlc/Turn-Over/actions/runs/48819978381) completed successfully.
- Inventory at source: 38 JS test files, 44 runtime asset files, six balance CSVs and locales/texts.csv, one MP3. Root contracts remain unmodified. See README, PROJECT_CONTEXT, docs/QA_ROADMAP, docs/REPLAY and docs/DETERMINISM.
- Session schema 7 and backward compatibility with 6, legacy storage keys; URLs level, lab, faction, tutorial. No legacy save data used by spike.
- QA-008 browser and QA-009+ remain pending. Existing JS CI success is not a full browser or performance baseline.

## Pending evidence
- Capture real JS browser screenshots and timings by reference device; record cold/warm size/load, frame latency, AI timings and node/depth/fallback.
- Freeze complete replay fixtures and synthetic/anon save samples schema 6/7; exercise QA-008 paths or equivalent.
- Verify export and real devices, touch, audio after gesture, reload persistence, layout; choose minimum versions and numerical budgets.
- Publish Godot preview under Pages only after trusted deployment integration; do not modify stable main without approval.

M1 initial technical probe and CI added on migration branch. M0 and M1 gates are open; do not begin full core port until their evidence is reviewed.


## Web export evidence
[Run 49312100516](https://github.com/diegosdlc/Turn-Over/actions/runs/49312100516) passed legacy tests, Godot headless test and Web export; artifact upload succeeded. Browser test was not executed: Playwright dependency installation on Ubuntu 26.04 failed. The Web job is pinned to Ubuntu 24.04 for the next run. Do not mark the M1 browser gate complete until it passes.
