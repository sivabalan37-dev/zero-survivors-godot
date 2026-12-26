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


## Four-slot loadout

Players can assign claimed emotes to one of four saved slots from the Royale panel. The mobile match HUD opens a touch-friendly slot picker; the selected slot number is sent to the match server, which looks up the emote from the authenticated player's D1 loadout. Clients cannot choose an arbitrary emote ID. Migration `0005_royale_emote_slots.sql` creates the slot table and copies the previous single equipped emote into slot 1. Slots are account-backed and do not consume Diamonds or other currency.


## Live loadout display and touch wheel

The lobby Royale panel mirrors all four server-saved slots and labels each slot with its equipped emote. After a claim or equip request, the client reloads the collection from the API so the display reflects the saved D1 state. During online matches, the EMOTES HUD control opens an animated radial selector; empty slots are disabled, and a selected slot number is sent to the server. The server resolves that slot against the authenticated account's saved loadout before broadcasting the emote animation.


## Saved-slot lobby animation preview

The Royale lobby panel builds four preview controls from the latest authenticated collection response. Occupied slots play the corresponding emote on the in-panel 3D hero; empty slots remain disabled. The hero preview is advanced each visible UI frame so the complete wave or salute action can play. This is a local cosmetic preview only and does not equip an emote, send a match action or change account data.

The preview character follows the account's selected lobby hero. Changing the character in Collection updates the Royale preview model without changing the saved emote slots.


## Profile and squad previews

The authenticated profile response includes the account's server-saved equipped Royale emote slots. The squad overview returns each squad member's public equipped character and emote slots from the same server-owned collection tables. The profile panel and squad hub provide local 3D previews for those saved slots; selecting a preview does not equip an emote, alter squad state, or send an emote action to a live match. While the squad hub is open, it polls the authenticated squad overview every eight seconds for updated membership, readiness, character, and emote-slot data. Polling pauses while the shared backend HTTP request is busy or the session is unavailable, preventing overlap with invite and ready actions.

Only the two catalogued emote IDs are accepted by the preview UI. Squad data omits account IDs and exposes only the cosmetic character/emote fields needed by squad members.

