# Godot matchmaking client integration

The `scripts/backend_client.gd` API client exposes the Phase 8 matchmaking endpoints for the signed-in Firebase player.

## Methods

- `join_matchmaking(mode, region = "asia")` — POSTs to `/v1/matchmaking/queue`.
- `get_matchmaking_status(mode, region = "asia")` — GETs `/v1/matchmaking/status`.
- `leave_matchmaking(mode, region = "asia")` — POSTs to `/v1/matchmaking/leave`.

Supported modes are `solo`, `duo`, and `squad`. Supported logical regions are `asia`, `europe`, and `north-america`.

All methods require a non-expired game session created by `create_session(firebase_id_token)`. The client derives no player ID; the server obtains it from the signed session. A successful response emits `matchmaking_ticket_updated(ticket)`. Errors emit `request_failed("matchmaking", message)`.

## Integration pattern

Add the script as an autoload or a node in the game scene, connect its signals, then call `join_matchmaking("solo", "asia")` after Firebase sign-in and game-session creation. Poll status only when the UI needs an update; avoid rapid polling. Call `leave_matchmaking` when the player chooses to cancel.

## Current limits

This is API-client source only. It does not yet add matchmaking buttons or queue UI to the Godot scene, persist the session across app restarts, automatically refresh sessions, or connect a matched ticket to a playable match room. The server-side Matchmaker binding/migration also remains undeployed. No Godot editor import or Android device test has been performed.
