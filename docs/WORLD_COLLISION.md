# Veyra Island collision model — Phase 16

## What is blocked

The backend shares one X/Z collision model in `backend/worker/src/world_collision.js`. It mirrors the solid blockout shapes created by `scripts/veyra_island.gd`:

- The 7×7 building footprints generated at each named location (with the same per-location building counts).
- Zero Tower and Lighthouse base structures.
- The Airstrip hangar (the thin runway slab is not treated as a wall).
- Dam Gate wall.
- The four quarry/fort rock blocks at each of those locations.
- Ninety deterministic tree-trunk positions, each with a 0.4-unit trunk radius.
- Three finite water-channel strips. The rest of each channel is blocked, except inside the three bridge footprints.

The server treats a player as a circle with a 0.55-unit horizontal collision radius. It resolves X then Z in small increments, allowing the player to slide along the side of an obstacle instead of getting stuck on a diagonal collision. World-edge movement clamps the player center inside ±105.45 units.

Spawn candidate generation and MatchInstance spawn authorization use the same collision model. A team spawn center is accepted only when all four member offsets are clear.

## Phase 17 — trees, water and bridges

The Godot greybox and backend use the same fixed list of 90 tree trunk coordinates. Godot creates a static cylinder collider for each trunk; the canopy stays visual-only. The backend models each trunk as a circular X/Z obstacle using the same 0.4-unit trunk radius plus the player's collision radius.

The three water channels are blocked movement zones. The only allowed river crossings are the bridge decks, represented by oriented rectangles. Bridge centers and directions are aligned to the channel geometry:

| Crossing | Deck center (X, Z) | Deck size (width × length) |
|---|---:|---:|
| North River | (-23, -12) | 10 × 18 |
| East Channel | (90, -10) | 10 × 16 |
| South Inlet | (6, -91) | 10 × 18 |

Godot creates invisible static water-barrier segments with a 10-unit opening at each bridge. The visible bridge deck and its static collision body occupy the opening. The backend allows positions inside the matching deck footprint and blocks the remaining channel area.

## Current limits

This is a prototype 2D X/Z movement model, not a copy of Godot's full 3D physics engine. Player Y is preserved; jumping, slopes, elevation changes, vertical collision and step-up are not implemented. Tree trunks collide, but canopies, road markings and low harbor platforms remain visual-only. Water blockers are static barriers; swimming, water depth and boats are not implemented.

The map currently has no enterable building interiors or movable doors. When those are added, both the Godot collision scene and this server collision map must be updated together. Any future change to POI positions, building dimensions or landmark shapes must update this file's source model and its tests.

## Validation status

Automated tests cover building/rock footprints, tree trunks, blocked water channels, all three bridge openings, blocked spawn rejection, spawn clearance, wall sliding and island-edge clamping. The GitHub backend checks validate JavaScript syntax and behavior. They do not prove collision parity in Godot, because the project has not yet passed an editor import/runtime test or Android device test.


## Decorative terrain detail

The Godot island adds 420 deterministic low-poly grass instances through one MultiMesh draw call. Placement avoids landmark radii, tree trunks and road corridors. Grass has no collider and does not alter the shared server collision model, spawn safety or gameplay movement. This keeps visual ground detail inexpensive and collision parity unchanged.
