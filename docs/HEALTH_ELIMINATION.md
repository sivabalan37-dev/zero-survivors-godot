# Server-authoritative health and elimination

## Phase 19 prototype

- New match-instance players start with 100 health and a maximum of 100.
- Health is stored with the player's server-side match record and included in player snapshots.
- Damage is applied by the internal `MatchInstance.applyServerDamage()` method. It is not an HTTP route and is not accepted as a WebSocket client command.
- Trusted server systems must first validate a gameplay event, then call this method with a unique event ID and an allowed cause (`gameplay`, `storm`, or `fall`).
- Each event ID is stored transactionally so retries cannot apply the same damage twice.
- Damage values must be finite, greater than zero and no more than 100 per event.
- Reaching zero health marks the player eliminated, stops further movement input, and creates a persistent loot-crate world marker at the player's last server position.
- Godot displays health, hides an eliminated player, and creates a simple non-graphic crate visual for eliminated players.

## Important scope limits

This phase provides the authoritative health state and a trusted damage application primitive. No weapon, projectile, hit-detection, storm, or fall system calls it yet, so normal matches do not currently cause damage. Client messages cannot choose a target, amount, or health value.

The crate is only a visual placeholder. Inventory is still local to the client and is not transferred into the crate. There is no crate looting interaction, armor absorption, healing item action, revive, spectator camera, or winner/result handling in this phase.

## Verification

Backend tests cover bounded damage, duplicate-event protection, unknown targets, elimination, crate placement, rejection of client damage commands, and blocking movement after elimination. A passing backend workflow validates server JavaScript tests only. Godot parser/editor import, a live Cloudflare Worker, multiplayer integration and Android device behavior still require separate validation.
