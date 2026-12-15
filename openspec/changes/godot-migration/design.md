## Context

Current JS game has shared authoritative rules and transition, deterministic node-budget AI/replays, CSV balance and localization, and browser persistence. Godot is proposed to align with Wyrmalist. See [TDD](../../../design-docs/TechnicalDesignDocument.md) and [migration plan](../../../design-docs/GodotMigrationPlan.md).

## Goals / Non-Goals

**Goals:** web distribution parity, common Godot stack, reversible staged deployment, maintainable CSV-driven engine and equivalent QA.
**Non-goals:** changing gameplay/balance, final art redesign, multiplayer, backend, native release deadlines.

## Decisions

1. Pin Godot 4.8 and matching templates, Compatibility renderer, Web threads disabled. Alternative: retain JS if web gate fails.
2. Keep pure logical GDScript independent of scenes and share it with AI; compare with JS fixtures before porting UI.
3. Prototype resumable search with frame budgets; use alternative only with measured performance and unchanged gameplay contract.
4. Keep CSV source singular, preserve IDs; stage/include data in exports and validate on real Pages.
5. Version saves and replay; migrate same-origin localStorage via web adapter without deleting legacy. Isolate previews, test rollback.
6. Keep stable deployment until all gates pass and owner authorizes publication.

## Risks / Trade-offs

WASM download and WebGL support, Safari and mobile storage, CPU contention, RNG/integer/hash differences, pixel/layout differences, legacy data continuity. Mitigate with early web spike, differential fixtures, device tests and recoverable release.

## Migration Plan

M0 baseline → M1 Web spike → M2 core → M3 AI → M4 UI → M5 persistence → M6 release candidate → M7 authorized publication. Detailed deliverables and gates in [plan](../../../design-docs/GodotMigrationPlan.md).

## Open Questions

Minimum browser versions and test devices; measured loading/memory limits; cooperative search implementation; final asset/import pipeline; rollback save interchange; native targets and distribution. Resolve relevant items before corresponding gate, not by guessing.


### Presentation experiment: 3D table

Owner approved an optional low-poly 3D spike for a homemade tabletop look, with orthographic isometric-like camera and no notebook initially. Keep 2D reference and shared authoritative state/controller. Web Compatibility, no threads or costly real-time shadows. Render logical cells, units, obstacles, prisoner tokens and warnings; project mouse/touch to logical cells. Acceptance: headless integration, actual browser click and screenshot, then physical mobile profiling and visual approval. No production art or game-rule changes.


### Editable scene architecture
Use an authored Node3D tabletop scene for static environment, camera and meshes and six PackedScene piece models. The runtime viewport adapter instantiates the same files edited by the artist; state drives pieces, positions, faction/team palette, markers, and highlights. Preserve fixed logical cell coordinates and paths. Keep dynamic obstacles/tokens and lab UI procedural for now. Owner-approved responsive target is fixed 16:9 and 9:16 reference compositions with uniform fit and extended table; portrait centered on vertical axis, not device-specific layouts. Responsive implementation remains separate.
