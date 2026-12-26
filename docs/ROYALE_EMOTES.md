# Royale emote rewards

## Guaranteed progression

ZERO SURVIVORS currently defines two original, cosmetic-only emotes:

| Track | Emote | Unlock requirement |
|---|---|---:|
| Lucky Royale | Lucky Wave | 3 completed, server-verified matches |
| Diamond Royale | Diamond Salute | 8 completed, server-verified matches |

Both rewards are fixed. No spins, random reward tables, entry fees, currency costs or Diamond spending are implemented.

## Server ownership

- The Worker reads progress from `verified_match_results`; the client cannot submit match totals.
- Claims are stored in `player_royale_emote_claims` with one claim per player and track.
- `player_equipped_royale_emotes` stores one equipped emote per account.
- Authenticated endpoints: `POST /v1/royale/emotes/claim` and `POST /v1/royale/emotes/equip`.
- The collection response includes current verified-match progress, claim status and equipped emote.

## Migration and validation

Apply `backend/worker/migrations/0004_royale_emotes.sql` to the configured D1 database before using these endpoints. The migration is additive and does not rewrite existing accounts, currency balances, characters or pets.

Source tests cover both thresholds, locked claims, repeat-claim idempotency, equip ownership and invalid IDs. The Godot lobby offers animation preview, but in-match multiplayer emote playback still requires a server-broadcast action and client-side replication. No production Worker deployment or live database migration is performed by these source changes.
