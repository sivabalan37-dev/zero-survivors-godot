# Server-authoritative combat prototype

The current online combat prototype uses the original fictional Arc Tool pulse. It is a stylized game mechanic, not a real-world weapon simulation.

## Rules
- Server-owned magazine: 12 pulses.
- Server-owned reload duration: 1.5 seconds.
- Server-enforced minimum interval: 650 ms between accepted pulses.
- Fixed prototype damage: 25 HP before shield and armor mitigation.
- Maximum target range: 20 world units.
- Target selection uses server-stored player positions and facing direction.
- Teammates, disconnected players, eliminated players, targets behind the attacker and targets outside range are excluded.
- Clients send only a monotonically increasing fire sequence or a reload request. They cannot choose damage, target ID, hit result, ammo count, projectile position or reload duration.
- Damage flows through the existing server shield, armor, health and elimination/cache pipeline.
- Empty magazines require a server-timed reload. Reloading does not refill the magazine immediately.

## Current limitations
- This is a server-validated forward-cone pulse hit check, not a replicated physical projectile.
- No projectile travel, weapon spread, recoil, attachment system, multiple weapon classes, or server tick-based continuous firing.
- Fire and reload controls are wired in the Godot HUD source. Godot headless CI checks parsing/startup; no Android touch playtest has been performed.
- Combat only runs in a live match connection. The local training bots are not combat targets.
- The Cloudflare Worker / Durable Object has not been deployed for this phase, so live network combat remains unverified.

## Validation
Backend unit tests cover input validation, forward-only target selection, teammate exclusion, fixed server damage, ammo consumption, fire-rate enforcement and server-timed reload.
