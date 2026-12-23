# Airdrop Supply System

The MatchInstance Durable Object creates three supply drops from its server-owned match clock:

| Match time | Reward | Landing point (X, Z) |
|---|---|---|
| 02:00 | Nova Repeater | Prevalidated island loot-grid point A |
| 05:00 | Pulse Carbine | Prevalidated island loot-grid point B |
| 07:30 | 2 Barrier Pods | Prevalidated island loot-grid point C |

The server selects deterministic points from the island's collision-validated loot grid. The times in the table are flyover start times. For each event, a transport aircraft crosses the island over the landing point at 32 world units altitude. It releases the supply after 6 seconds; the parachute then descends for 12 seconds. The crate is not added to the claimable loot table until the server clock reaches the landing time, so clients cannot collect it while it is still descending.

The MatchInstance Durable Object calculates the aircraft position, release phase, parachute position and landing position from its server-owned match clock. The state is included in the welcome packet for late joiners and in periodic server state updates. Clients interpolate between snapshots and render the original low-poly aircraft, parachute canopy, suspension lines and crate. Active landing points also appear on the minimap. The landed supply crate then uses the existing proximity-checked, atomic loot claim and inventory capacity protections.

This is a deterministic flyover prototype: the route is a straight pass over each assigned landing point, not a randomized aircraft navigation system. There are no aircraft audio effects, smoke trail, dynamic flight avoidance, or Android runtime/performance validation yet. Live behavior requires deploying the updated MatchInstance Durable Object and testing with multiple connected clients.
