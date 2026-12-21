## ADDED Requirements

### Requirement: Destructible terrain
The engine SHALL expose a destroy-only action for reachable destructible terrain and SHALL remove the obstacle and move the attacker after confirmation.

#### Scenario: Sliding piece encounters rubble
- WHEN a legal trajectory encounters destructible blocking terrain
- THEN the terrain is a destroy destination and cells beyond it are unavailable until destruction.

#### Scenario: Permanent terrain
- WHEN terrain is permanent or created by encroachment
- THEN the terrain remains impassable and no destroy action is offered.

### Requirement: Autonomous neutral pieces
The engine SHALL move active neutrals deterministically after an enemy turn according to an authored reach or flee objective, independently of faction actions.

#### Scenario: Neutral movement is blocked
- WHEN all candidate destinations are occupied or blocked
- THEN the neutral stays in place and never creates capture or destruction actions.

#### Scenario: Neutral mission
- WHEN the designated neutral is captured, destroyed, reaches its destination, or completes its configured protection duration
- THEN the corresponding protection or capture mission resolves according to its objective.
