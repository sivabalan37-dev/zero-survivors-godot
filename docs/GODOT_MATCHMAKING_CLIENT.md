# Godot matchmaking client integration

The `scripts/backend_client.gd` API client exposes the Phase 8 matchmaking endpoints for the signed-in Firebase player. The Godot HUD now opens `scripts/matchmaking_panel.gd`, which shares that same client with the account panel.

## Methods

- `join_matchmaking(mode, region = "asia")` — POSTs to `/v1/matchmaking/queue`.
- `get_matchmaking_status(mode, region = "asia")` — GETs `/v1/matchmaking/status`.
- `leave_matchmaking(mode, region = "asia")` — POSTs to `/v1/matchmaking/leave`.
- `request_match_connection(match_id, mode, region)` — POSTs to `/v1/matches/{matchId}/connect`, validates the authenticated ticket and receives a short-lived one-time WSS grant.
- `send_movement_input(move, yaw)` — sends bounded horizontal input while connected; it never sends player coordinates.

Supported modes are `solo`, `duo`, and `squad`. Supported logical regions are `asia`, `europe`, and `north-america`.

All methods require a non-expired game session created by `create_session(firebase_id_token)`. The client derives no player ID; the server obtains it from the signed session. A successful response emits `matchmaking_ticket_updated(ticket)`. Errors emit `request_failed("matchmaking", message)`.

## Integration pattern

The main scene creates one shared backend client and passes it to both the account panel and matchmaking overlay. Tap MATCH, choose a mode and region, then tap FIND MATCH after signing in. The overlay polls every five seconds while queued and offers CANCEL and REFRESH STATUS controls.

## Match connection and movement

The client opens the WSS URL returned by the authenticated connect endpoint using a single-use grant. It polls `WebSocketPeer`, emits the welcome packet and match-state snapshots, and can send a sequence-numbered horizontal movement vector. On the server, the MatchInstance Durable Object advances the previous input when each new input arrives, using server-measured elapsed time capped at 100 ms. It ignores input older than 250 ms, clamps movement to the island bounds, ignores client coordinates, and broadcasts only the changed player. This avoids a continuous high-frequency alarm; WebSockets can hibernate between events.

The Godot player controller switches to network mode after the welcome packet. It sends joystick/keyboard direction at about 20 Hz and follows its latest server position. The main scene renders other connected players as simple capsule placeholders.

## Current limits

The session is not persisted across app restarts and there is no automatic session refresh. Network movement is horizontal only and jump is disabled. The server now checks approximate static greybox building/landmark footprints in X/Z, but trees, water, slopes and vertical collisions are not modeled; Godot/Android collision parity remains unverified. There is no reconciliation or lag compensation. The MatchInstance binding has not been deployed. WebSocket runtime integration, Godot editor import, Android device testing and 50-player load/cost testing remain pending.


## Phase 14 handoff fields

When the server returns a matched ticket, the existing `matchmaking_ticket_updated(ticket)` signal includes:

- `instance.instanceId`, `mapId`, `mapVersion`, `region` and `runtimeStatus`.
- `teamId`, `teamIndex`, `teamPosition` and team size metadata.
- `spawn.zoneId`, `spawn.position` (`x`, `y`, `z`) and `spawn.rotationY`.

The matchmaking overlay displays the assigned team and spawn X/Z values. It does not teleport the local training player or connect to a server: `runtimeStatus` remains `not_provisioned` until an authoritative game runtime is built and deployed.


The WebSocket URL carries a high-entropy grant with a two-minute expiry. The Worker only issues it after checking the signed-in player's matched ticket, and the Durable Object stores only the grant digest and consumes it once.
