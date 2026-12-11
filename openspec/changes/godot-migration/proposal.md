## Why

Align Turn Over with Wyrmalist's Godot architecture while preserving the browser as an official target. Current JS implementation is a working baseline; replacement must demonstrate parity, not redesign the game.

## What Changes

- Propose Godot 4.5.1 + GDScript + Compatibility with single-thread Web export.
- Port engine, AI, content, presentation, persistence and QA incrementally in an independent branch.
- Maintain existing Pages release and legacy recovery until validated.
- Preserve CSV sources, level URLs, saves, replay tooling and four campaign objectives.

## Capabilities

### New Capabilities
- `godot-migration`: platform compatibility, cross-engine parity, migration and release gates.

### Modified Capabilities
- None formally registered yet; the existing JS behavior contracts in docs/ and tests/ are the baseline for this proposal. Adopt OpenSpec incrementally without discarding them.

## Impact

Future game/, CI and platform adapters; existing src/, tests/, assets/, balance/, locales/, Pages and saved data. No runtime changes in this documentation commit. [Plan](../../../design-docs/GodotMigrationPlan.md).
