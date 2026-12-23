# ZERO SURVIVORS API v2 — deployment runbook

This runbook deploys only the separate `zero-survivors-api-v2` Worker. It does not replace the existing `zero-survivors-api` Worker or its MatchRoom Durable Object.

## Included configuration

- `wrangler.jsonc` is the Wrangler deployment source of truth.
- `MATCHMAKERS` is a new SQLite-backed Durable Object class exported by this Worker.
- `MATCH_INSTANCES` is a separate SQLite-backed Durable Object class for per-match WebSocket rooms and prototype authoritative movement.
- `MATCH_ROOMS` remains an external binding to the existing legacy `MatchRoom` class in `zero-survivors-api`.
- `DB` points to the existing `zero-survivors-db` D1 database.
- `FIREBASE_API_KEY` is public Firebase client configuration, not a private credential.
- `SESSION_SIGNING_SECRET` is intentionally absent from source control and must be configured as a Worker secret.

## Before deployment

1. Confirm the Cloudflare account selected in Wrangler is the account that owns `zero-survivors-db` and `zero-survivors-api`.
2. Confirm the D1 database ID in `wrangler.jsonc` matches the existing database.
3. From this directory, configure the session secret interactively:
   `npx wrangler@latest secret put SESSION_SIGNING_SECRET`
   Use a securely generated random value of at least 32 bytes. Do not paste it into GitHub, this repository, Godot, or chat.
4. Apply the idempotent D1 schema if it has not already been applied:
   `npx wrangler@latest d1 execute zero-survivors-db --remote --file=./schema.sql`
5. Review the planned Durable Object export and binding changes before confirming deployment.

## Deploy

From `backend/worker`:

```sh
npx wrangler@latest deploy --config wrangler.jsonc
```

The first deployment that declares `Matchmaker` and `MatchInstance` as SQLite-backed exported classes creates their Durable Object namespaces. Do not manually create duplicate namespaces for either class.

## Verify after deployment

1. Request `GET https://zero-survivors-api-v2.kakarotserver.workers.dev/health`.
2. Confirm `authentication` is `configured`, `database` is `bound`, and `matchRooms` is `bound`.
3. Confirm the deployed Worker has the `MATCHMAKERS` binding.
4. Test authenticated matchmaking with separate test accounts. Never test by supplying a player ID in the client body; identity must come from the signed session.
5. Confirm a 50-ticket group is only reported as assembled. It is not a playable match until a separate authoritative game server and room handoff exist.

## Safety and rollback notes

- Do not deploy this configuration under the name `zero-survivors-api`.
- Do not remove or repoint `MATCH_ROOMS`.
- Do not print, commit, or share `SESSION_SIGNING_SECRET`.
- A Worker deployment enables only the prototype movement room source; it does not complete production 50-player gameplay or validate Godot collisions.
- If verification fails, stop and inspect the Worker deployment/version and bindings before changing the Godot API URL.
