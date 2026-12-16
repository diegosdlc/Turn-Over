# Design

- Keep table_lab as entry scene. The start menu is a mode of TableBoard with a closed notebook, two labeled cylinder coins resting on the table beyond the near edge of the closed cover and three physical bookmarks. The full cover artwork remains unobstructed.
- Reuse notebook options, locale CSV, touch/mouse ray picking and the book camera animation. Basic rules and options are accessible from the closed cover and inside the open notebook. Mission is disabled until a campaign starts.
- On initial entry, settle the notebook from off-camera into its authored transform, then animate the two coins in from the opposite side with a short stagger. Fit the camera to the final composition, including the coins, for all aspect ratios. Disable interaction until the intro completes; returning from gameplay preserves the existing camera transition without replaying the deposit.
- Start or restore the authoritative campaign state, then interpolate the same orthographic camera to normal framing. Guard board input during menu and transition.
- Save level definition, combat snapshot, RNG seed, faction, inherited band and deployment commitments in a versioned local Variant file under user://. One slot; new game replaces it. QA encounters never write it. Pending UI selection is not restored.
