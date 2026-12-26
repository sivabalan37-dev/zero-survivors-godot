# Server Inventory, Loot and Equipment

## Online item catalog

The match server owns the item catalogue, inventory contents and equipment state:

| Item | Stack limit | Behavior |
|---|---:|---|
| Arc Tool | 1 | Original fictional starter tool; cosmetic visual only |
| Barrier Pod | 1 | Equippable gadget slot with a visual attachment |
| Field Kit | 5 | Server validates use and restores up to 35 HP |
| Armor Plate | 3 | Raises the server-owned armor level to a maximum of 3 |
| Energy Cell | 60 | Server validates use and restores up to 20 MP |

Inventory supports 12 distinct item stacks. The client cannot choose quantities, change inventory contents, or supply its own location for a pickup.

## Island loot

- The instance creates 24 deterministic island supply drops plus six fixed building drops (30 total before scheduled airdrops).
- Candidate locations are filtered through the same Veyra server collision map used for movement and spawning.
- The server sends the unclaimed loot snapshot in the match welcome packet.
- The Godot client displays touch-to-collect supply crates.
- A claim contains only the server-issued drop ID. The server checks player session, active connection, alive state, distance (4.5 world units), inventory capacity and whether the drop has already been claimed.
- A storage transaction adds the item and marks the drop claimed atomically. Concurrent claims cannot duplicate a drop.
- Remaining loot is broadcast to all connected clients after a successful claim.
- Six server-owned drops are placed inside the Greenfall residence and Rustyard garage ground floors: Pulse Cell, Field Kit, Barrier Pod, Energy Cell, Armor Plate and Nova Repeater. All coordinates, item IDs and quantities are fixed by the Worker, not the client.
- The seeding routine backfills missing building drops into existing match storage without overwriting claimed drops from an earlier initialization.
- Upper-floor loot is intentionally not enabled until the server supports authoritative vertical and stair movement.

## Equipment and consumables

- Arc Tool is equipped as the starter tool.
- Barrier Pod can be equipped only after it is in the player's server inventory.
- The equipped gadget and armor level are included in public player state so remote clients can render equipment without receiving private item stacks.
- Field Kit and Energy Cell are consumed only after the server confirms there is room to restore HP or MP.
- Detailed item stacks are sent only to the owning client; other players receive the equipped-slot summary, not the private inventory.

## Armor and elimination caches

- Damage is processed by the server in this order: shield absorption, armor reduction, then HP loss.
- Each carried Armor Plate contributes 10% damage reduction after shields, with a 30% maximum at three plates. This is a game-balance value, not a real-world protection model.
- When a player is eliminated, all transferable inventory stacks move into a server-owned elimination cache. The starter Arc Tool remains with the eliminated player as a cosmetic starter item. An empty cache is still shown when the player had no transferable items.
- Cache contents are stored privately. Other clients receive only the cache ID, position and remaining item count. Empty caches are visual-only and cannot be claimed.
- A living, connected survivor can claim a nearby cache within 4.5 world units. The server transfers only the amounts that fit the survivor's item stack limits and 12-stack inventory capacity.
- If only part of the cache fits, the remainder stays in the cache for another survivor. Empty caches are deleted.
- The cache transfer and inventory update happen inside one storage transaction, preventing duplicate claims.

## Scope limits

This phase does not add realistic weapon mechanics or firing behavior. The Arc Tool is a fictional cosmetic prop. Armor mitigates server damage but does not add an armor durability or degradation system. Cache expiration, player-initiated item dropping, more equipment slots, inventory drag-and-drop, and a full combat loop remain future work.

## Validation

Backend coverage includes the fixed indoor building drop coordinates, incremental seeding, server-owned item data, range checks and successful/failed pickup claims, alongside inventory limits, ownership checks, safe island loot seeding, duplicate and concurrent claims, consumable use, armor mitigation, elimination inventory extraction, partial cache claims and client-forgery rejection. Both new indoor-loot tests pass. The full Worker suite currently reports 171/182 passing; the same 11 unrelated existing tests also fail on the unchanged main branch (169/180), so this feature did not introduce those failures. Godot headless import and scene-startup checks pass, but do not replace Android device testing. The Cloudflare backend source is not deployed to the live service, so live multiplayer inventory behavior remains unverified.
