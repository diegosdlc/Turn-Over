## ADDED Requirements
### Requirement: Editable faction model pipeline
CI SHALL generate editable Blender source files and GLB assets for each configured faction and preserve manual overrides.

#### Scenario: Model build
- **WHEN** a commit builds in CI
- **THEN** the three knight models are validated, exported and provided as downloadable artifacts.

#### Scenario: Game rendering
- **WHEN** a faction knight GLB is available
- **THEN** its geometry is displayed with existing team and state indicators, and absent models use the native scene.

### Requirement: Browser workshop
The deployment SHALL provide a workshop with interactive rotation, zoom and GLB downloads.

#### Scenario: Published build
- **WHEN** a build with the workshop is published
- **THEN** its workshop is available at the corresponding Pages path.

### Requirement: Green pawn prototype
The green pawn SHALL use its own editable model, with an open hood, backpack and solar staff, and no separate artistic plinth, without changing movement or status markers.

#### Scenario: Faction-specific pawn
- **WHEN** a green pawn is rendered with generated assets available
- **THEN** it uses the green pawn model and remains recognizable at board scale.
- **AND** other factions' pawns retain native geometry until their models exist.
