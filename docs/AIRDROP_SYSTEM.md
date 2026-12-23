# Airdrop Supply System

The MatchInstance Durable Object creates three supply drops from its server-owned match clock:

| Match time | Reward | Landing point (X, Z) |
|---|---|---|
| 02:00 | Nova Repeater | (-96, 96) |
| 05:00 | Pulse Carbine | (96, -96) |
| 07:30 | 2 Barrier Pods | (-96, -96) |

The server checks each landing point against the shared world collision model before creating the drop. Each airdrop is stored as a special server-owned loot record, appears in the same authoritative loot snapshot as ordinary drops, and can only be claimed through the existing proximity-checked, atomic loot-claim transaction. Clients cannot choose its location, item, amount, or spawn time.

The Godot client displays a larger orange supply crate, a vertical landing beacon, a minimap marker, and an alert when a new drop appears. The claim uses the existing inventory capacity and duplicate-claim protections.

This is a timed spawn/landed-crate prototype, not a simulated aircraft or parachute descent. There is no aircraft path, randomized route, smoke trail, contested drop balancing, or Android performance/audio validation yet. Live behavior requires deploying the updated MatchInstance Durable Object and testing with multiple connected clients.
