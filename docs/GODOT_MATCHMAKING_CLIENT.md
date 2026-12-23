# Godot matchmaking client integration

The `scripts/backend_client.gd` API client exposes the Phase 8 matchmaking endpoints for the signed-in Firebase player. The Godot HUD now opens `scripts/matchmaking_panel.gd`, which shares that same client with the account panel.

## Methods

- `join_matchmaking(mode, region = "asia")` — POSTs to `/v1/matchmaking/queue`.
- `get_matchmaking_status(mode, region = "asia")` — GETs `/v1/matchmaking/status`.
- `leave_matchmaking(mode, region = "asia")` — POSTs to `/v1/matchmaking/leave`.

Supported modes are `solo`, `duo`, and `squad`. Supported logical regions are `asia`, `europe`, and `north-america`.

All methods require a non-expired game session created by `create_session(firebase_id_token)`. The client derives no player ID; the server obtains it from the signed session. A successful response emits `matchmaking_ticket_updated(ticket)`. Errors emit `request_failed("matchmaking", message)`.

## Integration pattern

The main scene creates one shared backend client and passes it to both the account panel and matchmaking overlay. Tap MATCH, choose a mode and region, then tap FIND MATCH after signing in. The overlay polls every five seconds while queued and offers CANCEL and REFRESH STATUS controls.

## Current limits

This is API-client source only. It does not yet add matchmaking buttons or queue UI to the Godot scene, persist the session across app restarts, automatically refresh sessions, or connect a matched ticket to a playable match room. The server-side Matchmaker binding/migration also remains undeployed. No Godot editor import or Android device test has been performed.


## Phase 14 handoff fields

When the server returns a matched ticket, the existing `matchmaking_ticket_updated(ticket)` signal includes:

- `instance.instanceId`, `mapId`, `mapVersion`, `region` and `runtimeStatus`.
- `teamId`, `teamIndex`, `teamPosition` and team size metadata.
- `spawn.zoneId`, `spawn.position` (`x`, `y`, `z`) and `spawn.rotationY`.

The matchmaking overlay displays the assigned team and spawn X/Z values. It does not teleport the local training player or connect to a server: `runtimeStatus` remains `not_provisioned` until an authoritative game runtime is built and deployed.
