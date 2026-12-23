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

- The instance creates a deterministic set of up to 24 supply drops.
- Candidate locations are filtered through the same Veyra server collision map used for movement and spawning.
- The server sends the unclaimed loot snapshot in the match welcome packet.
- The Godot client displays touch-to-collect supply crates.
- A claim contains only the server-issued drop ID. The server checks player session, active connection, alive state, distance (4.5 world units), inventory capacity and whether the drop has already been claimed.
- A storage transaction adds the item and marks the drop claimed atomically. Concurrent claims cannot duplicate a drop.
- Remaining loot is broadcast to all connected clients after a successful claim.

## Equipment and consumables

- Arc Tool is equipped as the starter tool.
- Barrier Pod can be equipped only after it is in the player's server inventory.
- The equipped gadget is included in public player state so remote clients can render it.
- Field Kit and Energy Cell are consumed only after the server confirms there is room to restore HP or MP.
- Detailed item stacks are sent only to the owning client; other players receive the equipped-slot summary, not the private inventory.

## Scope limits

This phase does not add realistic weapon mechanics or firing behavior. The Arc Tool is a fictional cosmetic prop. The armor level is stored and displayed but does not yet change damage calculations. Player-dropped items, elimination-crate contents, loot respawn timers, inventory drag-and-drop, and additional equipment slots remain future work.

## Validation

Backend tests cover item limits, ownership checks, safe loot seeding, proximity, duplicate and concurrent claims, server-side consumable use, and client-forgery rejection. Godot headless import/startup checks parse and start the project but do not replace Android device testing. The Cloudflare backend source is not yet deployed to the live service, so live multiplayer inventory behavior has not been verified.
