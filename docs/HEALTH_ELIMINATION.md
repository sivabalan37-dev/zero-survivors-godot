# Server-authoritative health and elimination

## Phase 19–20 prototype

- New match-instance players start with 200 health and a maximum of 200 HP.
- Players have a 200 MP reserve, initially empty.
- MP gradually restores missing HP at 0.5 HP per second, consuming the same amount of MP. Conversion stops at 200 HP or 0 MP.
- MP awards are capped at 200 and are accepted only through trusted server-side events with unique IDs. No client WebSocket command can award or set MP.
- Health is stored with the player's server-side match record and included in player snapshots.
- Damage is applied by the internal `MatchInstance.applyServerDamage()` method. It is not an HTTP route and is not accepted as a WebSocket client command.
- Trusted server systems must first validate a gameplay event, then call this method with a unique event ID and an allowed cause (`gameplay`, `storm`, or `fall`).
- Each event ID is stored transactionally so retries cannot apply the same damage twice.
- Damage values must be finite, greater than zero and no more than 100 per event. The 200 HP pool therefore takes at least two maximum-size damage events to deplete.
- Reaching zero health marks the player eliminated, stops further movement input, and creates a persistent loot-crate world marker at the player's last server position.
- Godot displays health, hides an eliminated player, and creates a simple non-graphic crate visual for eliminated players.

## Important scope limits

This phase provides the authoritative health state and a trusted damage application primitive. No weapon, projectile, hit-detection, storm, or fall system calls damage yet, so normal matches do not currently cause damage. No MP pickup, objective, or bonus source awards MP yet; the internal award method is ready for server-validated sources. Client messages cannot choose a target, amount, or health value.

The crate is only a visual placeholder. Inventory is still local to the client and is not transferred into the crate. There is no crate looting interaction, armor absorption, healing item action, revive, spectator camera, or winner/result handling in this phase.

## Verification

Backend tests cover bounded damage, duplicate-event protection, unknown targets, elimination, crate placement, rejection of client damage commands, and blocking movement after elimination. A passing backend workflow validates server JavaScript tests only. Godot parser/editor import, a live Cloudflare Worker, multiplayer integration and Android device behavior still require separate validation.


## MP tuning

MP is the game's own energy reserve name. It is not presented as a copy of another game's branded mechanic. Current prototype tuning is deliberately simple: 1 MP restores 1 HP over 2 seconds (0.5 HP/second). This is server-simulated during accepted player movement updates. A future server tick will be needed to guarantee regeneration while a player is fully idle or temporarily disconnected.

The server stores MP as a decimal value to support gradual conversion. The HUD displays HP and MP separately. Android/Godot UI behavior is still unverified.

## Visual feedback and spectator follow-up
- Server damage processing now broadcasts a compact `damage_state` event with target reference, remaining HP/shield, absorbed shield/armor amounts and elimination state. The event is emitted only after the server commits the damage transaction.
- Godot displays a cyan shield-break ring when the server reports shield absorption has reduced shield to zero.
- Local and remote hero visuals play a brief, non-graphic collapse/fade animation after server-confirmed elimination. The server-created loot cache remains the persistent world marker.
- Eliminated local players can cycle a spectator camera between connected, non-eliminated remote players. The camera follows the selected survivor; if none are available it remains at the eliminated player's position.
- Spectator selection is client-side viewing only. It does not change match membership, revive players, reveal hidden players or grant gameplay actions.
- These are source-level visuals. They still require Godot editor inspection, multiple-client testing and Android device validation.
