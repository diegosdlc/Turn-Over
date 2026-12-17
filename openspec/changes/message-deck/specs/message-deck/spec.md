# Message deck

## ADDED Requirements

### Requirement: Physical localized message decks
The game SHALL expose two physical stacks of distinct message cards beside the notebook during campaign encounters. Each card SHALL fly to the foreground with localized text on its mesh, without a modal or page controls.

#### Scenario: Draw and discard
- **WHEN** the player taps the unread pile and finishes a card
- **THEN** the same physical model SHALL animate into the read pile
- **AND** the next unread message is a different physical card.

#### Scenario: Review
- **WHEN** the player taps the read pile
- **THEN** its top card SHALL be available to inspect and return to the read pile without changing the unread count.

#### Scenario: Manipulate
- **WHEN** the player drags a foreground card with mouse or touch
- **THEN** its 3D orientation changes and both faces can be inspected.

#### Scenario: Legible localized text
- **WHEN** a localized message is rendered
- **THEN** text SHALL wrap and fit inside its inset frame
- **AND** body content that cannot fit at the minimum font size SHALL be split into additional physical cards without truncation.

#### Scenario: Encounter isolation
- **WHEN** the player opens, rotates or closes a card
- **THEN** neither board input nor automatic enemy actions can change encounter state until the card lands.

### Requirement: Concise authored messages
Each built-in tutorial or mission message SHALL use dedicated localized card copy, at most 140 characters per body, fitting one physical card at the default font size in both languages. Detailed rules SHALL remain in the notebook. Automatic splitting is only a defensive fallback for unexpected oversized content.

### Requirement: Navigate physical cards
- **WHEN** a player taps an available printed previous or next arrow
- **THEN** the current physical card SHALL travel to the read stack and the adjacent physical card in original message order SHALL travel to the foreground without unlocking encounter input.
- **AND** arrows SHALL be disabled at the respective boundaries, without wrapping.
- **AND** both arrows SHALL be visibly drawn as contrasting vector artwork within the card frame, independently of font glyph availability.
- **WHEN** the player taps outside the foreground card
- **THEN** the reader SHALL dismiss and the current card SHALL return to the read pile. There SHALL be no printed dismiss button.

### Requirement: Physical deck arrival
On entering or resetting an encounter the message deck SHALL arrive through a staggered physical animation. Cards SHALL be pickable only after settling. Neither pile SHALL display a floating unread/read label or count.
