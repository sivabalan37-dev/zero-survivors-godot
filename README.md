# ZERO SURVIVORS — Godot prototype

Original mobile battle-royale project. Phase 3 adds the first Veyra Island map greybox with twelve original named locations, connected roads, water channels, cover and five visual Reboot Beacon placeholders. This remains a prototype, not a finished multiplayer game.

## Engine
- Godot 4.x / GDScript
- Compatibility renderer for broad Android support
- Procedural 3D placeholder geometry; original art and audio will be added later

## Run
1. Install the official Godot 4 Android Editor or open the project in Godot on desktop.
2. Download this repository and import `project.godot`.
3. Run the project.

## Controls
- Keyboard: WASD or arrow keys; Space to jump.
- Mobile: left virtual joystick to move; right-side screen drag to look; JUMP button.
- Desktop camera: hold the right mouse button and move.

## Included
- Veyra Island 12-location greybox
- Roads, water channels, bridge crossings and scattered low-poly cover
- Five visual Reboot Beacon placeholders
- Collision on the ground, bridge decks and building blockouts
- Third-person placeholder player, virtual joystick and smoothed camera
- Anchored HUD, simulation timer and contracting Null Storm visual

## Not implemented yet
Enterable buildings and doors, real terrain sculpting, loot, inventory, vehicles, combat systems, bots, online matchmaking, authoritative multiplayer, native Firebase sign-in, Cloudflare session services, anti-cheat, production art/audio and Android export signing.

## Planned phases
1. Movement sandbox — source implemented; awaiting device verification.
2. Mobile controls, camera and HUD — source implemented; awaiting device verification.
3. Veyra Island greybox — source implemented; awaiting Godot import and device verification.
4. Inventory, pickups and equipment prototype.
5. Null Storm rules, match flow and bot foundations.
6. Account/profile integration and backend session services.
7. Multiplayer architecture, server validation, load tests and security review.
8. Art/audio, optimization, QA and Android release pipeline.

## Security
- Use original names, maps, characters, UI, art and audio.
- Never commit Firebase service-account keys, Cloudflare API tokens, signing keys or passwords.
- Multiplayer must be server-authoritative; clients must not decide match results.
