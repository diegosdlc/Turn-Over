## ADDED Requirements

### Requirement: Destructible terrain
The engine SHALL expose a destroy-only action for reachable destructible terrain and SHALL remove the obstacle and move the attacker after confirmation.

#### Scenario: Sliding piece encounters rubble
- WHEN a legal trajectory encounters destructible blocking terrain
- THEN the terrain is a destroy destination and cells beyond it are unavailable until destruction.

#### Scenario: Permanent terrain
- WHEN terrain is permanent or created by encroachment
- THEN no destroy action is offered.

### Requirement: Neutral kings
The engine SHALL move active neutral kings deterministically by at most one adjacent step after an enemy turn, without attacking.

#### Scenario: Escort
- WHEN the designated king reaches its configured cell
- THEN the player wins; capture or destruction of that king is defeat.

### Requirement: Neutral flags and delivery
The engine SHALL support multiple stationary flags and configurable delivery cells per side.

#### Scenario: Capture and transport
- WHEN a faction captures a free flag
- THEN it moves onto its carrier and follows the carrier without awarding a point.

#### Scenario: Carrier falls
- WHEN a flag carrier is captured or destroyed
- THEN all of its carried flags transfer to the attacker.

#### Scenario: Delivery
- WHEN a carrier enters its own delivery zone
- THEN all carried flags are deposited, fixed in place, awarded to that side and cannot be recaptured.

#### Scenario: Score
- WHEN all flags are delivered or play can no longer continue
- THEN the side with the most delivered flags wins, or the game draws if equal.
