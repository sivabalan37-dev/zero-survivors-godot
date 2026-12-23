# Veyra Island collision model — Phase 16

## What is blocked

The backend shares one X/Z collision model in `backend/worker/src/world_collision.js`. It mirrors the solid blockout shapes created by `scripts/veyra_island.gd`:

- The 7×7 building footprints generated at each named location (with the same per-location building counts).
- Zero Tower and Lighthouse base structures.
- The Airstrip hangar (the thin runway slab is not treated as a wall).
- Dam Gate wall.
- The four quarry/fort rock blocks at each of those locations. These now have matching Godot `StaticBody3D` / `CollisionShape3D` nodes.

The server treats a player as a circle with a 0.55-unit horizontal collision radius. It resolves X then Z in small increments, allowing the player to slide along the side of an obstacle instead of getting stuck on a diagonal collision. World-edge movement clamps the player center inside ±105.45 units.

Spawn candidate generation and MatchInstance spawn authorization use the same collision model. A team spawn center is accepted only when all four member offsets are clear.

## Current limits

This is a prototype 2D footprint model, not a copy of Godot's full 3D physics engine. Player Y is preserved; jumping, slopes, elevation changes, vertical collision and step-up are not implemented. The decorative tree meshes, visual river strips, road markings, low harbor platforms and bridge deck are not represented as movement blockers. The trees and water are still non-colliding in the current Godot scene.

The map currently has no enterable building interiors or movable doors. When those are added, both the Godot collision scene and this server collision map must be updated together. Any future change to POI positions, building dimensions or landmark shapes must update this file's source model and its tests.

## Validation status

Automated tests cover known building/rock footprints, blocked spawn rejection, spawn clearance, wall sliding and island-edge clamping. The GitHub backend checks validate JavaScript syntax and behavior. They do not prove collision parity in Godot, because the project has not yet passed an editor import/runtime test or Android device test.
