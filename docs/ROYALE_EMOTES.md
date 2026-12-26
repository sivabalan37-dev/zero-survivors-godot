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
- The match HUD sends an emote-play action without specifying an emote ID; the match server looks up the account's equipped emote in D1, verifies the current live player connection, alive/on-foot state and a 3.5-second cooldown, then broadcasts `emote_played` to the match. The Godot client replicates the animation on remote avatars.

## Migration and validation

Apply `backend/worker/migrations/0004_royale_emotes.sql` to the configured D1 database before using these endpoints. The migration is additive and does not rewrite existing accounts, currency balances, characters or pets.

Source tests cover both reward thresholds, claim idempotency, equip ownership, and live emote broadcast/validation. Godot headless CI validates the UI and animation scripts. No production Worker deployment, live D1 migration or Android device test is performed by these source changes.
