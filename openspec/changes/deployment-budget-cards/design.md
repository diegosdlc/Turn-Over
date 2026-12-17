# Design

Two reusable scene instances on the right of the board (960×640 face, 3×2 units). Use localized printed text and colored borders, programmatic tally strokes in groups of five. Budget and quota derive from Deploy; confirmed waves stored separately from parity snapshots and persisted as an optional deployment field. Initial enemy points are separate. Older saves show unknown historical rounds as a dash. Cards are shown throughout alternating missions, including combat, and hidden in notebook/menu focus. Budget and quota derive from an initial-state projection, not surviving pieces; completed waves are frozen.

Budget focus reuses the camera tween and input lock with an aspect-aware overhead target. Pencil strokes have stable group positions based on quota, with a cancellable sequential endpoint tween and no replay on state replacement.
