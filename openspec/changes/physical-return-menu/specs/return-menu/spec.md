# Return menu

## ADDED Requirements

### Requirement: Physical return coin
The gameplay notebook SHALL display a localized physical return coin on the table beside the notebook, at a fixed world position regardless of whether the notebook is open or closed. The start menu SHALL NOT display the return coin.

### Requirement: Save and return
Activating the coin SHALL persist the campaign and smoothly transition the same camera to the closed-cover start menu. If saving fails, the current game SHALL remain active. Gameplay input SHALL be blocked during the transition. Loading SHALL restore the saved encounter and deployment or combat state without starting a new campaign.

### Requirement: Volumetric notebook view
The start and reading views SHALL use an inclined perspective camera and physical bookmark meshes. The gameplay camera SHALL recover its previous orthographic framing on closing the notebook. Page and coin input SHALL use world-space ray picking.
