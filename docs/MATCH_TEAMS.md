# Match team layout

## Team sizes

Matchmaking currently assembles groups of 50 individual player tickets. Once a group is assembled, the Matchmaker assigns each player exactly once, in queue order.

| Mode | Team capacity | Layout for 50 players |
|---|---:|---|
| Solo | 1 | 50 teams of 1 |
| Duo | 2 | 25 teams of 2 |
| Squad | 4 | 12 teams of 4 and 1 team of 2 |

The final Squad team is marked `isPartial: true` on the match record and `teamIsPartial: true` on both affected player tickets. This is deliberately visible; the system does not pretend that bots exist or that the team is full.

## Stored match data

Each match record includes:

- `teamCount` and `teamCapacity`
- An ordered `teams` array with `teamId`, one-based `teamIndex`, `teamSize`, `teamCapacity`, `isPartial` and `playerIds`

Each matched ticket includes:

- `teamId`, `teamIndex` and one-based `teamPosition`
- `teamSize`, `teamCapacity` and `teamIsPartial`

The match ID and team index make the team ID stable for that match. Membership is ordered by queue timestamp, then waiting-key order to break timestamp ties.

## Not implemented yet

- Party invites, pre-made Duo/Squad parties or party leader handling.
- A final competitive policy for the two-player partial Squad. A future release may instead wait for a multiple of four, or use real server-controlled bots once bot simulation exists.
- A provisioned match runtime, map loading, gameplay replication or reconnect handling.

This phase only stores matchmaking group and team metadata. A ticket with status `matched` does not mean a playable game has begun.


## Match instance and spawn handoff (Phase 14)

A match record now includes a logical instance reservation with an instance ID, region, `veyra_island` map ID/version, spawn-plan version and `runtimeStatus: "not_provisioned"`.

The Matchmaker generates candidate positions on a 12-unit grid within the 220×220 greybox, excluding landmark areas and the three water-channel lines. Candidates are deterministically shuffled from the instance ID. Each team gets one spawn zone; each team member receives a nearby distinct transform. The ticket includes the full player-specific handoff, and the matchmaking overlay shows the assigned team and X/Z spawn coordinates.

These are provisional greybox coordinates, not collision-tested production spawn points. Random tree placement and future map changes can invalidate them. Godot import/runtime and Android validation are still required. A logical reservation does not allocate compute or start a playable server.
