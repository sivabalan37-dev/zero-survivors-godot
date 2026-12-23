# ZERO SURVIVORS API — Phase 7 source

This folder contains the API v2 source target. It is intentionally named **zero-survivors-api-v2** so the existing live **zero-survivors-api** Worker is not overwritten.

## Existing Cloudflare resources reused

- D1 binding: **DB** → **zero-survivors-db**
- Durable Object binding: **MATCH_ROOMS** → the existing **MatchRoom** class exported by **zero-survivors-api**
- Public Firebase project: **zero-survivors-19c4a**

The cloudflare.config.ts points to those existing resources. It creates a separate Worker target; it does not change the existing Worker or its Durable Object.

## API

- GET /health — configuration health only; online gameplay remains disabled.
- POST /v1/sessions — accepts a Firebase ID token in the Authorization bearer header, asks Firebase Identity Toolkit to validate it, then issues a 15-minute HMAC-signed game session.
- GET /v1/me — returns the player ID from the verified game session.
- POST /v1/usernames/claim — atomically reserves a case-insensitive 3–20 character username in D1 using primary-key and unique-user constraints.
- GET /v1/rooms/{roomId} — WebSocket handshake requiring a valid game session; the Worker derives the player UID and forwards the connection to the existing MatchRoom Durable Object.

The server never trusts a player UID supplied in a request body. The username table stores only the UID, normalized username, display username and creation time.

## Setup still required before deployment

1. Apply schema.sql once to the existing zero-survivors-db D1 database.
2. Deploy this source as the separate zero-survivors-api-v2 Worker.
3. Set SESSION_SIGNING_SECRET as a Cloudflare Worker secret with at least 32 bytes of random data. Never commit it or put it in Godot.
4. Confirm the D1 and MATCH_ROOMS bindings in the new Worker settings.
5. Set the HTTPS Worker URL in Godot Project Settings as zero_survivors/api_base_url.
6. Test invalid Firebase tokens, expired game sessions, duplicate usernames and authenticated WebSocket handshakes before enabling matchmaking.

FIREBASE_API_KEY is the Firebase web API key and is public client configuration. It is not a service-account key. No Firebase service-account JSON, Cloudflare API token or private signing key belongs in this repository.

## Security and scope

Firebase accounts:lookup validates the ID token and returns the authoritative localId; the Worker uses that value to create the server session. The game session expires after 15 minutes. This foundation does not yet check Firebase token revocation, add request rate limits, provide refresh-token renewal, or implement matchmaking and authoritative gameplay simulation.

The existing MatchRoom object currently returns room status and ping/pong only. This is not a real-time 50-player match server. Server-side movement validation, game-state ownership, match assignment, load tests, abuse controls and anti-cheat review remain future work.
