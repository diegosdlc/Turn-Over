# Captured piece miniatures

## ADDED Requirements

### Requirement: Physical prisoner representation
For each captured, non-destroyed unit, the game SHALL show a miniature of its actual piece type, faction and evolution state inside its capture square.

#### Scenario: Multiple prisoners
- **WHEN** more than one captured unit occupies a square
- **THEN** each SHALL have its own miniature placed along the perimeter without stacking or obscuring the center.

#### Scenario: Rescue or destruction
- **WHEN** a prisoner is rescued or destroyed
- **THEN** its miniature SHALL disappear and a rescued piece SHALL return to normal active representation when appropriate.
- **AND** miniature rendering SHALL NOT modify game rules or active piece picking.
