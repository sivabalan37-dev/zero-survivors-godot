# ZERO SURVIVORS — Currency security foundation

## Current project target
- Engine: Godot 4.3 / GDScript
- Platform target: Android
- Backend: Cloudflare Worker + D1
- Identity: Firebase ID token exchanged for a short-lived server session
- Currency: Diamonds and Gold Coins (non-crypto game balances)

## Security model
The Worker derives the player UID from the verified game session. No wallet route accepts a UID, balance, currency reward, pack reward, or payment status as authority from the client. D1 owns the wallet. The client can request a balance and request a purchase/spend action, but it cannot mint currency.

The ledger is append-only by application policy. Each mutation has a server-generated transaction ID and a unique per-player idempotency key. Wallet balances are non-negative integers. The purchase receipt table makes store transaction IDs and hashed purchase tokens unique so one store purchase cannot be credited twice.

## D1 schema
Apply `schema.sql` to the existing `zero-survivors-db` D1 database. It is additive and preserves the existing username table. It creates:
- `player_wallets`: authoritative Diamonds and Gold Coins.
- `currency_transactions`: audit ledger for grants, spends, purchases, refunds and reversals.
- `currency_shop_packs`: trusted store product-to-reward mapping. New packs are inactive by default.
- `currency_purchase_receipts`: unique store transaction / token records; raw payment tokens are not stored.
- `currency_admins`, `currency_admin_sessions`, `currency_admin_audit`: admin identity, session and audit storage foundations.\n- `currency_spend_items`, `player_item_inventory`: server-priced soft-currency shop items and player-owned item quantities.

## API contract (implementation stages)
All routes require `Authorization: Bearer <game-session>` except the later isolated admin authentication routes.

- `GET /v1/wallet`: implemented. Returns only the authenticated player's own two balances and active public purchase-pack catalogue; creates a zero-balance wallet on first access.
- `POST /v1/wallet/spend`: implemented for server-configured soft-currency items. Accepts only an item ID and idempotency key; price/currency come from `currency_spend_items`. A D1 batch debits the wallet, writes the ledger and increments item inventory together. Client-supplied price, balance, currency, and user ID are ignored.
- `POST /v1/purchases/google-play/verify`: accept a Google Play purchase token and product ID; verify it with the Google Play Developer API from the Worker; map the verified product ID to an active pack; store a unique receipt; credit only once. Until Google Play Developer API credentials and package/product configuration are set up, this route must fail closed.
- Admin login requires password plus TOTP (two-step verification). Admin routes additionally require a short-lived admin session and recent step-up verification. The player game session alone must never grant admin access.
- Admin gifting and pack edits must create audit records and ledger entries. No public or player route can call the grant operation.

## Google Play purchase verification
Do not credit currency based on a client callback, client screenshot, order ID alone, or a request saying `success=true`. The Worker must independently query Google Play using a server-only service identity and verify package name, product ID, purchase token, purchase state, and acknowledgement/consumption state. Persist the unique store transaction and hashed purchase token before crediting. Refund/revocation notifications must reverse the original credited amount once and must never create a negative wallet.

This repository currently has no verified Google Play service-account configuration or Play Console product catalogue. Payment verification and real-money purchases are therefore deliberately NOT enabled. Do not deploy a purchase-credit route until those prerequisites and platform policy checks are complete. Do not put service-account credentials in GitHub, Godot, or a mobile build.

## Admin protection
The admin account must be provisioned through a private operator-only setup process, not a public registration route. Use a strong password hash (Argon2id or scrypt), encrypted TOTP secret, short-lived session, replay-resistant TOTP counter/window, login throttling, and audit every admin action. Prefer Cloudflare Access as an additional perimeter for the admin dashboard. Never store an admin password, TOTP seed, session token, or signing secret in the game client.

## Abuse and monitoring
- Enforce per-player and per-IP limits at the Worker edge and inside mutation routes.
- Reject malformed IDs, negative/zero amounts, unknown currencies and oversized bodies.
- Use idempotency keys and unique store receipt constraints.
- Alert on repeated invalid purchase proofs, repeated spend failures, unusual grant sizes, admin logins and refund spikes.
- Keep secrets in Worker secrets, not `wrangler.jsonc` or source control.
- Return `Cache-Control: no-store` for private wallet responses.

## Test plan
1. Player A requests wallet: only Player A's balances are returned.
2. Player A supplies Player B's UID: route schema must reject/ignore it; server uses session UID.
3. Client tries to submit a balance or reward amount: reject; no credit endpoint exists for players.
4. Unknown currency, negative amount, zero amount, malformed item ID: reject.
5. Replay an idempotency key: no second debit or credit.
6. Concurrent spends that exceed balance: only affordable spends succeed; balance never becomes negative.
7. Reuse a store transaction ID or purchase token: second credit is rejected.
8. Invalid/unverified Google Play token: no wallet change.
9. Refunded purchase: original credit is reversed at most once.
10. Player session calls admin route: reject.
11. Admin missing second factor or using a replayed TOTP: reject.
12. Disabled admin or expired admin session: reject.

## Status
Current source status: additive D1 schema, authenticated `GET /v1/wallet`, idempotent `POST /v1/wallet/spend`, and basic API abuse tests are committed. The D1 migration has NOT been applied, and these routes have NOT been deployed or runtime-tested. Godot shop UI, Google Play verification, admin two-step login, production rate limiting/alerts, and full concurrency/replay integration tests remain pending. No Cloudflare resources are changed by a GitHub source commit.


## Godot currency shop UI

The Godot client now includes a landscape SHOP overlay. It reads the authenticated wallet and the server-defined `currency_spend_items` catalogue through `GET /v1/wallet`. The response includes `shopItems` (server-controlled item IDs and costs) and `ownedItems` (the signed-in player's persistent quantities). The client sends only an item ID and a fresh idempotency key to `POST /v1/wallet/spend`; it never submits a price, currency amount, or player ID.

The client refreshes the wallet after a successful server response. Purchases are recorded in `player_item_inventory`; this is a persistent ownership record and is not yet wired into the live match equipment/inventory system. The active catalogue is intentionally empty until trusted server-side item definitions and prices are configured. No real-money purchase flow, store receipt verification, refund processing, or admin gifting is enabled by this UI.

Private wallet responses use `Cache-Control: no-store`. The Cloudflare D1 schema still must be applied before these routes can work. Source changes have been committed, but they have not been runtime-tested or deployed.


## Persistent shop items entering a match

At match connection, the authoritative MatchInstance checks the authenticated player ID and match ID against D1. Compatible purchased items are transferred from `player_item_inventory` into a match-scoped grant ledger (`player_match_item_grants`), then added to the server-owned live inventory. The unique (user, match, item) key and the Durable Object's `shopItemsProvisioned` marker make reconnect retries idempotent. Only item IDs defined in the server's `GAME_ITEMS` catalog are eligible; client requests cannot select quantities.

This is source implementation only. Apply the additive D1 schema migration before deploying. It has not been run against a live D1 database or tested in a live multiplayer match.


## Admin currency gifts (two-step authorization)

The Worker includes `POST /v1/admin/currency/gift`. It requires a valid Firebase-backed game session (first factor), an allowlisted Firebase UID, and a current six-digit TOTP authenticator code (second factor). Admin allowlist and per-UID Base32 TOTP secrets are read only from Worker secrets `ADMIN_UIDS` and `ADMIN_TOTP_SECRETS_JSON`; never put these values in the game client, GitHub, or chat. Each TOTP 30-second step can authorize only one privileged request, including concurrent attempts. Gifts are limited to 1–100,000 tokens per request, are idempotent, update only the server wallet, and create both a currency ledger row and admin audit row.

The endpoint is intentionally not exposed in the player UI. It does not implement admin password provisioning, shop-pack editing, account recovery, or a dedicated admin dashboard. Do not configure or use it until an owner has securely provisioned an admin UID and authenticator secret through the Cloudflare secret manager and applied the D1 schema. No real-money currency crediting is included.


## Admin dashboard

A mobile-friendly static dashboard is available at `admin/index.html`. It accepts a short-lived game session token in memory only, checks access by requesting `GET /v1/admin/currency/audit`, and can submit TOTP-protected currency gifts. It never stores the token in localStorage or cookies. The dashboard is source-only until the static page is deliberately published; the API Worker has not been deployed. The API CORS allowlist includes the Pages project origin `https://zero-survivors-game.pages.dev` and the earlier `https://zero-survivors.pages.dev` origin. If the Pages project uses a different custom domain, that exact origin must be added to the Worker allowlist before browser requests will work.


## Character and pet collection (Gold Coin purchases)

The Worker now exposes authenticated collection routes:
- `GET /v1/collection`: returns the server-owned character/pet catalogue, the signed-in player's owned asset IDs, and current equipped character/pet. The default character `kael_vanguard` is granted automatically.
- `POST /v1/collection/purchase`: accepts only `assetId` and `idempotencyKey`. The Worker resolves the item type and Gold Coin price from `src/collection.js`; the client cannot submit a price, currency, quantity, or player ID. Wallet debit, ownership insert, and currency ledger insert are issued in one D1 batch.
- `POST /v1/collection/equip`: accepts only an asset ID and checks that the authenticated player owns it before saving the loadout. Changing the character preserves the equipped pet, and changing the pet preserves the character.

The initial catalogue uses original ZERO SURVIVORS characters (Kael Vanguard, Nyra Flux, Orion Spark) and cosmetic-only pets (Emberling, Holo Fox, Skyfinch). Pets provide no combat advantage. Prices are development defaults held in trusted Worker source, not production balancing. No Dragon Ball, Naruto, or One Piece franchise characters or assets are included; use of those protected characters requires the appropriate licences.

The additive D1 schema adds `player_collection_ownership` and `player_collection_loadouts`. Apply the full schema migration before using these endpoints. The collection service and catalogue validation tests are committed, but no D1 migration, deployment, Godot lobby integration, or database-backed concurrency test has been performed. Treat this as source foundation only until those checks are complete.


## Godot character and pet collection UI

The landscape Godot lobby now has a separate `COLLECTION` entry beside `SHOP`. The panel has Characters and Pets tabs, shows the equipped loadout and Gold Coin balance, and displays server-returned ownership and prices. Unlock and Equip buttons call the authenticated collection API; the UI does not calculate or submit prices. The collection and wallet requests are sequenced because the current HTTP client permits one request at a time.

The UI is source-integrated through `scripts/collection_panel.gd`, `scripts/backend_client.gd`, and `scripts/main.gd`. It has not yet been opened in the Godot editor or tested on Android. It requires a valid game session and the additive D1 schema to be applied. Character model rendering, pet 3D companions, and applying the saved character selection to the actual match spawn remain separate tasks.
