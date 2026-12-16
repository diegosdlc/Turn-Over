# Design

A saved Node3D prop at TableProps/Left owns two 1280×840 SubViewport spreads, with a planar UV hit test shared by mouse and touch. The board owns camera transitions and suppresses game clicks while reading. Texts come from the canonical staged locale CSV; objectives come from current state. Options affect only implemented functions. Book state is presentation-only; no save/schema changes.

For a page turn, the live spread remains in one viewport while the next/previous spread is rendered in the spare viewport. Two stationary crop meshes reveal the incoming page underneath, and the leaf has separate correctly oriented front and back textures. The old spread remains visible until the incoming render is ready; the active page and single full-spread mesh are committed when the leaf lands. Input is locked while the paper moves. This avoids GPU texture readback and remains compatible with Web export.

Future illustrated layouts may be authored against a PDF reference. Keep illustrations/backgrounds as separate raster assets, text as editable localized blocks referenced by the existing `key,description,es,en,context` CSV, and layout/placement separate from translation. The rendering viewport and both leaf faces reuse the same spread composition; the PDF itself is not a baked text texture.
