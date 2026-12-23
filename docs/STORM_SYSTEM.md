# Server-authoritative Null Storm

The online match instance owns the 10-minute clock and six-phase Null Storm. The first accepted player connection starts the clock. Durable Object alarms advance the schedule independently of client frame rate or client messages.

## Schedule

| Phase | Time window | Safe radius |
|---|---:|---:|
| SIGNAL | 00:00–01:40 | 95 |
| CLOSING | 01:40–03:20 | 82 |
| PRESSURE | 03:20–05:00 | 68 |
| SURGE | 05:00–06:40 | 52 |
| COLLAPSE | 06:40–08:20 | 35 |
| FINAL ZONE | 08:20–10:00 | 18 |

The safe-zone center moves smoothly on the X/Z plane during each phase. Each phase has a server-defined start and end center; the Durable Object derives the current center from server match time, so clients cannot steer or freeze it. The six phase endpoints are (4, -3), (-5, 5), (8, 7), (5, -8), (-4, -4), and (0, 0). All centers remain within the 220 × 220 greybox map. Players outside the current moving radius receive 5 server-applied damage every five seconds. Damage uses the existing shield, armor, HP, elimination, loot-cache and match-result pipeline. Storm damage never awards a gameplay kill.

## Authority and replication

- The start time, phase, center, radius, tick cadence and damage amount are server-owned.
- A Durable Object alarm runs every five seconds and broadcasts storm_state.
- The welcome packet includes the current storm state for late joiners/reconnects.
- Godot displays the server's phase, radius, remaining time and moving center. The minimap ring follows the server center, and a generated two-tone warning beep plays when the local player enters the storm (rate-limited). Its local training-only timer remains separate.
- Client messages cannot set phase, position, damage, or clock values.
- At 10 minutes, the server finalizes the match even if multiple teams remain. Remaining teams are ordered by active status, then highest surviving team HP, then team kills; this is a prototype overtime tiebreak, not a ranked scoring system.

## Current limitations

- The safe zone is a fixed center circle, not yet a moving/randomized circle.
- Storm damage is tick-based every five seconds, not a continuous damage simulation.
- No warning ring animation, minimap overlay, storm audio, or dedicated storm-entry/exit UI yet.
- The 10-minute timeout tiebreak uses surviving team HP and kills only.
- Durable Object alarm behavior and multiplayer synchronization still require deployment and live-client validation.
- This is source plus CI coverage, not proof of a deployed live 50-player service.
