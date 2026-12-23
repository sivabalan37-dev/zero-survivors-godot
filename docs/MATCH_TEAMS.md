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
- Match server allocation, map loading, spawn assignment, gameplay replication or reconnect handling.

This phase only stores matchmaking group and team metadata. A ticket with status `matched` does not mean a playable game has begun.
