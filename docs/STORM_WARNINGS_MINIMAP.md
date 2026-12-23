# Storm warning and tactical minimap

The Godot client now renders a cyan torus boundary for the current safe zone and a compact Veyra minimap in the upper-right HUD.

## Minimap

- Uses the island's established 220 × 220 world coordinate range.
- Shows the 12 named landmarks, simplified road links and major water channels.
- Shows the local player's position and facing direction.
- Draws the current safe-zone circle from the authoritative online storm packet.
- Highlights the map border in red when the local player is outside the safe zone.

## Storm warnings

- A world-space torus marks the safe-zone boundary.
- The boundary scales to the server-provided radius online and the local simulation radius offline.
- The HUD displays a pulsing warning while the local player is outside the safe zone.
- The warning text states that Null Storm damage is active; the server remains the authority for actual damage.

## Limitations

- The minimap is a stylized top-down schematic, not a fully detailed terrain map.
- It currently shows fixed landmarks, roads and two simplified water-channel lines; no teammate/enemy radar, loot icons, ping markers or minimap zoom.
- The safe-zone center remains fixed at world origin.
- The visual warning can react to the local player's rendered position, but it does not apply damage.
- Android layout, touch usability and rendering performance still require device testing.
