# Phase 4 — pickups and inventory

## Prototype item catalog

| Item | Category | Stack cap | Prototype behavior |
|---|---|---:|---|
| Light Ammo | Ammo | 180 | Collected into inventory |
| Energy Cell | Ammo | 120 | Collected into inventory |
| Field Kit | Healing | 5 | Stored; use action and health system are future work |
| Armor Plate | Armor | 3 | Stored and increments the placeholder armor level |
| Barrier Pod | Utility | 3 | Stored; placement and barrier behavior are future work |
| Viper Rifle | Weapon | 1 | Stored and marked as the equipped placeholder weapon |

## Pickup behavior
- Pickups are visible colored world objects with labels.
- Entering a pickup's proximity automatically attempts collection.
- The inventory enforces stack caps and refuses unknown item IDs.
- A pickup disappears only if at least one item is accepted.
- The HUD shows a short collection notice and a BAG toggle opens the inventory panel.

## Security and multiplayer boundary
This is an offline client prototype. Never trust this local inventory for online match outcomes. In multiplayer, the authoritative server must validate item spawn, distance, ownership, stack limits, equipment changes and match persistence. Do not send client-declared inventory as proof of ownership.

## Not implemented
Health restoration, armor damage absorption, weapon firing, ammo consumption, item dropping, loot rarity, random loot tables, backpack capacity UI, server persistence and multiplayer synchronization.
