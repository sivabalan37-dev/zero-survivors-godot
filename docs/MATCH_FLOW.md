# Phase 5 — Null Storm and match flow

## Implemented prototype
- Ten-minute local match clock.
- Six configurable storm phases with named announcements and shrinking displayed radius.
- Match state transition from ACTIVE to RESULTS at the end of the clock.
- Four simple roaming bot placeholders that select nearby destinations and pause between movements.

## Current limits
- The storm radius is visual only and is not a physical safe-zone check.
- No health, storm damage, elimination, scoring or winner calculation is connected.
- Bots do not fight, target, loot, form squads or use navigation meshes.
- The clock and bot movement are client-local prototypes. Online matches must use server-authoritative time, zone state, player state and bot simulation.
- Phase timings and radii are provisional tuning values and need playtesting.

## Validation
Run the steps in docs/TEST_PLAN.md using Godot 4.x and a real Android device before marking this phase tested.
