# Return menu

## ADDED Requirements

### Requirement: Physical return coin
The gameplay notebook SHALL display a localized physical return coin on the table beside the notebook, at a fixed world position regardless of whether the notebook is open or closed. The start menu SHALL NOT display the return coin. The coin SHALL be visually disabled and SHALL NOT trigger a return unless the book is open in its settled reading view. Taps on a disabled coin SHALL NOT activate gameplay. On entering the campaign, the coin SHALL animate into its authored position only after the start coins leave; on return it SHALL animate out before the start coins re-enter.

### Requirement: Save and return
Activating the coin SHALL persist the campaign and smoothly transition the same camera to the closed-cover start menu. If saving fails, the current game SHALL remain active. Gameplay input SHALL be blocked during the transition. Loading SHALL restore the saved encounter and deployment or combat state without starting a new campaign.

### Requirement: Volumetric notebook view
The start and reading views SHALL share a gently inclined perspective camera that reveals the coin rims while preserving readable pages and full framing across supported aspect ratios, and use physical bookmark meshes. The gameplay camera SHALL recover its previous orthographic framing on closing the notebook. Page and coin input SHALL use world-space ray picking.
