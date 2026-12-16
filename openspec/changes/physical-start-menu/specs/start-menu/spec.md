# Physical start menu

## ADDED Requirements

### Requirement: Physical notebook entry
The game SHALL open on the closed notebook cover with physical new-game and load-game coins. The load coin SHALL be disabled without a supported local save. The coins SHALL rest on the table below the closed cover without overlapping the notebook. Basic rules and options SHALL be interactive on the cover and inside the open notebook; mission SHALL remain visibly disabled until a campaign starts. Tapping the closed cover SHALL open the basic rules on their first page.

### Requirement: Initial physical deposit
On initial entry the notebook SHALL enter from outside the camera and settle on the table before the two coins enter from outside the camera and settle in their final positions. Menu and gameplay input SHALL be blocked until the sequence finishes. The framing SHALL include the final composition in landscape and portrait. Returning to the menu from gameplay SHALL retain the existing continuous camera transition without replaying the initial book deposit; the start coins SHALL enter again after the camera settles.

### Requirement: Continuous transition
Selecting a valid coin SHALL initialize or restore the campaign and animate both start coins out of view, then the return coin into its authored table anchor, before smoothly interpolating the same 3D camera to gameplay. Board gestures SHALL NOT cause game actions during the start menu or transition. Normal notebook sections SHALL be restored in play.

### Requirement: Local campaign persistence
The game SHALL maintain one versioned autosave including combat, deployment, faction and campaign progression. A new game replaces the save. QA fixtures SHALL NOT write it. Browser export compatibility SHALL be preserved.

### Requirement: Localized menu
Menu labels SHALL use the localization CSV and update on language changes.
