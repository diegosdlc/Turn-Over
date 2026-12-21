## ADDED Requirements
### Requirement: Audio presentation
The audio subsystem SHALL consume live encounter state only, without modifying rules, persistence or AI search.
#### Scenario: Encounter progression
- WHEN a level begins, its configured theme is selected
- AND the first trap warning raises tension
- AND victory, defeat or draw plays the applicable cue once
- AND a new encounter resets tension and result state.
### Requirement: Physical audio control
The speaker SHALL own the music interaction independently of the notebook; the notebook SHALL expose localized credits.
### Requirement: Optional content
Unprovided audio assets SHALL not prevent gameplay or throw load errors. Sound effects SHALL support variants and documented provenance.
