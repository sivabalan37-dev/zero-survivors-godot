# Phase 7 — backend identity and session foundation

## Architecture

The game client authenticates with the separate Firebase project **zero-survivors-19c4a**. It sends its Firebase ID token to the API over HTTPS. The API calls Firebase Identity Toolkit accounts:lookup, uses the returned localId as the trusted player UID, and signs a short-lived 15-minute game-session JWT with SESSION_SIGNING_SECRET.

The client must use the returned game-session token for protected API requests. Player IDs are always read from the verified session, never accepted from an untrusted request body.

## Routes

| Method | Route | Purpose |
| --- | --- | --- |
| GET | /health | API and binding configuration |
| POST | /v1/sessions | Validate Firebase ID token and issue game session |
| GET | /v1/me | Return authenticated player ID |
| POST | /v1/usernames/claim | Atomically reserve unique username in D1 |
| GET | /v1/rooms/{roomId} | Legacy authenticated WebSocket handshake routed to MatchRoom |
| POST | /v1/matches/{matchId}/connect | Verify match ownership and issue one-time connection grant |
| GET | /v1/instances/{instanceId}/connect | Consume grant and open MatchInstance WebSocket |

## Username consistency

The player_usernames table uses normalized_username as its primary key and user_id as a unique key. D1's unique constraints decide concurrent claim races atomically. The same player can retry the same claim; a different player cannot claim the same normalized name. Username changes are not supported by this first endpoint.

A successful D1 claim is followed by the existing client-side Firestore profile write. If Firestore is temporarily unavailable, the D1 reservation remains owned by that same UID and the same username can be retried.

## Cloudflare resources

The config creates **zero-survivors-api-v2**, not the already-live **zero-survivors-api**. It binds to the existing D1 database **zero-survivors-db** and the existing **MatchRoom** Durable Object namespace from zero-survivors-api. No live Cloudflare resource was modified while preparing this source.

Apply backend/worker/schema.sql once to D1. The SESSION_SIGNING_SECRET binding is a Cloudflare secret and must be set during deployment. It must never be stored in GitHub or in the Godot project.

## Not production-ready yet

- Firebase token revocation checking and refresh-token lifecycle
- Native Android Google sign-in plugin
- API rate limits and abuse detection
- Firebase token revocation checks, API rate limits and refresh-token lifecycle
- Full server-authoritative simulation, obstacle collisions, jump handling, inventory and match scoring
- Reconnect backoff, heartbeat timeout policy, match lifecycle/cleanup and room capacity testing
- Load, abuse, security and Android device testing

The separate MatchInstance Durable Object now has prototype source for one-time connection grants, WebSocket membership, event-driven server-authoritative horizontal movement, per-player state updates and reconnect persistence. It ignores stale input and client-supplied positions. It is not deployed or validated in the Cloudflare runtime, and it is not a production 50-player game server.


## MatchInstance movement cadence clarification

The current MatchInstance source is **event-driven**, not a 20 Hz background tick. Each accepted input advances the previous bounded input using elapsed server time, caps the simulation step, persists the position and broadcasts an update. Stale movement input is ignored after 250 ms. The client cannot submit coordinates or a delta time.

A continuous fixed-rate simulation loop, heartbeat/idle timeout policy, interpolation/reconciliation and obstacle collision checks remain future work. Do not describe this prototype as a 20 Hz server simulation.


## Phase 16 collision model

The MatchInstance now uses the shared Veyra X/Z collision model to block the greybox's generated building footprints, landmark bases, hangar, dam wall and quarry/fort rocks. Movement is axis-resolved in short increments using a 0.55-unit player radius; spawn authorization rejects positions inside the same blockers. This is simplified server-side 2D collision, not full 3D terrain physics.

Trees and water strips are still non-colliding in the current scene. Jumping, slopes, vertical collision, moving objects and doors remain unimplemented. See [WORLD_COLLISION.md](WORLD_COLLISION.md). Automated source tests do not replace Godot editor or Android device validation.
