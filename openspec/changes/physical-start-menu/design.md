# Design

- Keep table_lab as entry scene. The start menu is a mode of TableBoard with a closed notebook, two labeled cylinder coins and three physical bookmarks.
- Reuse notebook options, locale CSV, touch/mouse ray picking and the book camera animation. Rules and mission are disabled even when the book is open.
- Start or restore the authoritative campaign state, then interpolate the same orthographic camera to normal framing. Guard board input during menu and transition.
- Save level definition, combat snapshot, RNG seed, faction, inherited band and deployment commitments in a versioned local Variant file under user://. One slot; new game replaces it. QA encounters never write it. Pending UI selection is not restored.
