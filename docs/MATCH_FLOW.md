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

## Server-authoritative results phase
- The MatchInstance stores per-player kill and damage-dealt statistics. Combat damage increments the attacking player's damage statistic; a confirmed elimination increments one kill. Client packets cannot set these values.
- After an elimination, the server groups the roster by authoritative team ID. The match completes only when at most one team still has a non-eliminated player and at least two players joined the instance. Disconnected, non-eliminated players remain in the active roster so a temporary disconnect does not award a premature victory.
- Team placement is ordered by survival: the remaining team is first; eliminated teams are ordered by the latest elimination time of their members. Members of a team share its placement.
- The server stores the final result in instance metadata and broadcasts one `match_results` event. Repeated finalization returns the stored result rather than creating a second result.
- Godot displays the winner announcement and a scrollable placement table with kills, damage dealt and survival time. The local player's row is marked.
- This phase does not yet provide a server-owned 10-minute match clock, storm damage loop, reconnect grace timeout, team tie-break scoring, ranked points, persistence outside the Durable Object or tournament history. Match completion currently depends on trusted server-side elimination events.
- Validate with at least two connected clients, a Duo/Squad team, reconnects, and Android touch UI before production use.
