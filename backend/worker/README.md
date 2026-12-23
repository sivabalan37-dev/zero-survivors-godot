# ZERO SURVIVORS API — Phase 7 source

This folder contains the API v2 source target. It is intentionally named **zero-survivors-api-v2** so the existing live **zero-survivors-api** Worker is not overwritten.

## Existing Cloudflare resources reused

- D1 binding: **DB** → **zero-survivors-db**
- Durable Object binding: **MATCH_ROOMS** → the existing **MatchRoom** class exported by **zero-survivors-api**
- Public Firebase project: **zero-survivors-19c4a**

The cloudflare.config.ts points to those existing resources. It creates a separate Worker target; it does not change the existing Worker or its Durable Object.

## API

- GET /health — configuration and Durable Object binding status; gameplay is still a prototype.
- POST /v1/sessions — accepts a Firebase ID token in the Authorization bearer header, asks Firebase Identity Toolkit to validate it, then issues a 15-minute HMAC-signed game session.
- GET /v1/me — returns the player ID from the verified game session.
- POST /v1/usernames/claim — atomically reserves a case-insensitive 3–20 character username in D1 using primary-key and unique-user constraints.
- GET /v1/rooms/{roomId} — WebSocket handshake requiring a valid game session; the Worker derives the player UID and forwards the connection to the existing MatchRoom Durable Object.

The server never trusts a player UID supplied in a request body. The username table stores only the UID, normalized username, display username and creation time.

## Setup still required before deployment

Use `wrangler.jsonc` as the Wrangler deployment configuration. It declares the separate `zero-survivors-api-v2` target, the SQLite-backed `Matchmaker` and `MatchInstance` exports with their bindings, the existing D1 database, and the external legacy `MATCH_ROOMS` binding to `zero-survivors-api`.

Follow [DEPLOYMENT.md](./DEPLOYMENT.md) from the `backend/worker` directory. In summary: configure `SESSION_SIGNING_SECRET` interactively as a Worker secret, apply `schema.sql` to the existing D1 database if needed, then deploy with `npx wrangler@latest deploy --config wrangler.jsonc`. Review the account and Durable Object changes before confirming deployment.

After deployment, verify `/health` and all bindings before setting the HTTPS Worker URL in Godot Project Settings as `zero_survivors/api_base_url`. The live deployment and integration tests are still pending.

FIREBASE_API_KEY is the Firebase web API key and is public client configuration. It is not a service-account key. No Firebase service-account JSON, Cloudflare API token or private signing key belongs in this repository.

## Security and scope

Firebase accounts:lookup validates the ID token and returns the authoritative localId; the Worker uses that value to create the server session. The game session expires after 15 minutes. This foundation does not yet check Firebase token revocation, add API rate limits, or provide refresh-token renewal.

The existing legacy MatchRoom object still returns room status and ping/pong only. A separate MatchInstance source now implements one-time connection grants, a hibernatable WebSocket room, event-driven server-authoritative horizontal movement, persisted positions, presence and reconnect state. It is not yet deployed or load-tested. It has no terrain collision checks, jump simulation, prediction/lag compensation, authoritative inventory, match scoring, or full 50-player QA.


## Phase 8 — matchmaking queue foundation

The Worker source now exports a `Matchmaker` Durable Object and authenticated endpoints:

- `POST /v1/matchmaking/queue` — join a Solo, Duo or Squad queue. JSON: `{"mode":"solo","region":"asia"}`.
- `GET /v1/matchmaking/status?mode=solo&region=asia` — check the signed-in player's ticket.
- `POST /v1/matchmaking/leave` — leave a waiting queue. JSON: `{"mode":"solo","region":"asia"}`.

The Worker obtains the player UID from the verified session; clients cannot choose another player's UID. Queues are isolated by mode and broad region. When 50 tickets are waiting, the Durable Object atomically records a 50-player match group and marks those tickets matched. A repeat join is idempotent; leaving a queued ticket removes it from the waiting list.

**Important limits:** Players still enter as individual tickets; pre-made party grouping and invites are not implemented. Phase 13 adds deterministic Solo, Duo and Squad team assignments after the 50-player group is assembled. The region labels are logical queue partitions, not a promise of a specific data-center location. "Matched" means grouped in storage only: there is no gameplay server allocation, map instance, player spawning, state replication, reconnect flow or 50-player simulation yet.

### Deployment prerequisites for Phase 8

1. Create a new SQLite-backed Durable Object class migration for `Matchmaker` in the separate `zero-survivors-api-v2` Worker.
2. Add a `MATCHMAKERS` Durable Object binding to that Worker.
3. Upload both `src/index.js` and `src/matchmaker.js` as Worker modules.
4. Deploy the new Worker version and verify the binding.
5. Test with multiple authenticated Firebase accounts before exposing the queue to players.

Do not point the existing `MATCH_ROOMS` binding at this class; it remains the separate room connection service.


## Phase 13 — deterministic team assignment

When a 50-player group is assembled, the Matchmaker now stores stable team records and writes each matched player's team metadata onto their ticket:

- **Solo:** 50 teams of one player.
- **Duo:** 25 teams of two players.
- **Squad:** 12 teams of four plus one explicitly marked two-player partial team.

Each team record contains a stable team ID, one-based team index, member list, capacity and partial-team flag. Each matched ticket contains its team ID, team index, within-team position, team size and capacity. Queue order determines team membership; this is not yet party/invite grouping.

The two-player final Squad team is a transparent prototype rule to preserve the 50-player group size. It is not a final competitive-balance decision. No bots are generated to fill it. Match formation is still a storage operation only; no gameplay instance is started. See [MATCH_TEAMS.md](../../docs/MATCH_TEAMS.md) for the layout and remaining limits.


## Phase 14 — match instance reservation and spawn handoff

When a 50-player group is assembled, the Matchmaker now creates a logical instance reservation and assigns each team a spawn zone on the Veyra greybox. The matched ticket returned to each player contains:

- Instance ID, region, map ID/version and runtime status.
- Team identity and team member position.
- Spawn zone ID and a server-generated position/rotation transform.

Spawn candidates are generated on the 220×220 greybox using a fixed grid, excluding the current landmark and water-channel areas. A match-specific seeded shuffle distributes teams across the candidate locations. Players in a team receive nearby but non-identical positions.

**Runtime boundary:** the instance status is deliberately `not_provisioned`. This is allocation metadata and a spawn handoff contract only. It does not create a compute process, provision a game server, open a match room, validate terrain collisions in Godot, or start simulation. The matchmaking overlay displays the assignment while clearly stating that the server runtime is not deployed.


## Phase 15 — authoritative multiplayer movement prototype

The Worker source exports `MatchInstance` as a separate SQLite-backed Durable Object. A matched client calls:

- `POST /v1/matches/{matchId}/connect` with its mode and region. The Worker verifies the signed session and checks that the authenticated player's ticket belongs to that match.
- The Worker creates a 256-bit one-time connection grant, stores only its SHA-256 digest in the instance, and returns a short-lived WSS URL.
- `GET /v1/instances/{instanceId}/connect?grant=...` upgrades to WebSocket. The Durable Object consumes the grant once and attaches the player to the instance.

The room stores the last bounded movement input from each client. On each accepted input, the Durable Object advances the previous input using server-measured elapsed time (capped per step), expires stale input after 250 ms, persists the resulting position and broadcasts player updates. Client-supplied positions and delta times are ignored. This is event-driven movement, not a 20 Hz background simulation loop. A reconnect uses a fresh grant and resumes the persisted player position; stale close events cannot mark a newer connection offline.

The Godot API client requests the grant, polls the WebSocket, submits horizontal movement input, and reads snapshots. The local player follows the server position and other players appear as simple placeholder capsules.

**Prototype limits:** the event-driven movement handler is a proof of concept, not a production-grade 50-player simulation. Phase 16 adds approximate server-side X/Z collision against static greybox buildings and landmark solids. Jump support, slopes, vertical collision, trees/water collision, reconciliation, lag compensation, authoritative match timer/zone and full gameplay state are still missing. Per-input WebSocket fan-out and storage writes need Cloudflare load/cost testing. WebSocket runtime integration and Godot/Android tests remain pending.


## Phase 16 — server-side greybox collision validation

The MatchInstance imports the shared `world_collision.js` model. It applies a 0.55-unit circular player footprint to the static X/Z footprints of the island's generated buildings, tower/lighthouse bases, Airstrip hangar, Dam Gate and quarry/fort rocks. Axis movement is resolved in small increments to prevent tunneling through these boxes while allowing wall sliding. World-edge movement clamps the player center to the walkable margin.

The Matchmaker uses the same blocker model to reject unsafe team spawn centers, and MatchInstance rejects a connection grant whose spawn is inside a blocker. The quarry/fort rocks also gained matching Godot static collision bodies.

**Limits:** this is simplified 2D X/Z collision for the current greybox, not full 3D physics. Trees and water remain decorative/non-colliding, and jumping, slopes, vertical collision, movable obstacles and building interiors are not implemented. Godot and Android collision parity still needs manual validation. See [WORLD_COLLISION.md](../../docs/WORLD_COLLISION.md).


## Phase 17 — tree obstacles, water boundaries and bridge crossings

The map now uses a fixed layout of 90 trees rather than runtime-random X/Z coordinates. Each tree trunk has a Godot static cylinder collider; the canopy remains visual-only. The backend shares the same tree centers and adds the player footprint when checking trunk collisions.

All three water channels are blocked on the server. Three oriented bridge decks provide the only allowed crossings. Their centers are (-23, -12), (90, -10) and (6, -91), with 10-unit deck width. Godot creates static collision barriers along each channel but leaves a 10-unit gap aligned beneath its matching bridge deck. The bridge deck itself has a matching static collision body.

**Limits:** this is still a flat greybox and horizontal X/Z ruleset. It does not implement swimming, water depth, boats, jump-over-water behavior, slopes or authoritative vertical physics. Automated source tests do not replace Godot editor import and Android device testing. See [WORLD_COLLISION.md](../../docs/WORLD_COLLISION.md).
