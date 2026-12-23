# Veyra Island — Phase 3 greybox

The first island blockout is a 220 × 220 Godot-world-unit play space, representing the planned 1.2 × 1.2 km island at a simplified greybox scale. It is not final terrain or production art.

## Twelve named locations

| Location | Greybox role |
|---|---|
| Zero Tower | Central broadcast landmark and vertical silhouette |
| Research Lab | Compact research compound |
| Rustyard | Industrial yard with clustered structures |
| Clifftop Fort | Rocky fort landmark |
| Harbor 7 | Coastal dock layout |
| Greenfall Village | Small residential cluster |
| Market Square | Dense small-building cluster |
| Airstrip | Runway and hangar blockout |
| Dam Gate | Long dam-wall landmark |
| Old Quarry | Rock formations and quarry cover |
| Monsoon Marsh | Marsh-side settlement |
| Lighthouse Point | Coastal navigation landmark |

## Traversal and landmarks
- Connected greybox roads between major locations.
- Three water channels with three aligned bridge crossings; water blocks movement outside the bridge decks.
- Ninety deterministic low-poly trees with trunk collision bodies; canopies are visual-only.
- Five visual Reboot Beacon placeholders between named places.
- Building blockouts use static collision bodies.

## Current limitations
- Flat blockout, not sculpted 3D terrain.
- River strips are blocking movement zones with static collision barriers; the bridge decks are the only planned walkable crossings. Swimming, water-depth physics and boats are not implemented.
- Tree trunks collide; canopies do not.
- Building shells are collision-blocked; enterable interiors and doors are future work.
- Reboot Beacons are visual placeholders only; no interaction or revive logic exists.
- No Godot runtime or Android profiling has been completed yet.
