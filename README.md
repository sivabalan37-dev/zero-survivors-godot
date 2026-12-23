# ZERO SURVIVORS — Godot prototype

Original mobile battle-royale project. Phase 6 adds a Firebase email/password account and profile foundation for the dedicated ZERO SURVIVORS Firebase project. Phase 5 adds a six-stage Null Storm schedule, match timer/state tracking and roaming bot movement prototypes, building on the Phase 4 inventory and pickup systems for the Veyra Island greybox. This remains an offline prototype, not a finished multiplayer game.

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
- Walk close to a world item to collect it; tap BAG to view inventory.

## Included
- Veyra Island 12-location greybox with roads, channels, bridges and cover
- Five visual Reboot Beacon placeholders
- Third-person placeholder player, virtual joystick and smoothed camera
- Local inventory with stack limits for six original item types
- Six-stage, 10-minute Null Storm and match-results transition
- Four non-combat roaming bot movement prototypes
- Firebase email/password account panel and owner-scoped Firestore profile write foundation
- Proximity pickups, collection notifications and BAG inventory panel
- Anchored HUD, match timer and Null Storm phase/radius display

## Not implemented yet
Health restoration, armor damage absorption, weapon firing, ammo consumption, item dropping, random loot tables, enterable buildings, vehicles, bot decision-making and navigation, online matchmaking, server-authoritative inventory, native Google sign-in plugin, refresh-token renewal, Cloudflare session services, anti-cheat, production art/audio and Android export signing.

## Planned phases
1. Movement sandbox — source implemented; awaiting device verification.
2. Mobile controls, camera and HUD — source implemented; awaiting device verification.
3. Veyra Island greybox — source implemented; awaiting Godot import and device verification.
4. Inventory and pickups — source implemented; awaiting Godot import and device verification.
5. Null Storm rules and match flow — local prototype implemented; awaiting Godot/device validation. Roaming bot movement foundation included.
6. Firebase email/password and profile client foundation — source added; requires Firebase Console setup, rules and Android validation. Native Google plugin and trusted username-claim service still pending.
7. Multiplayer architecture, server validation, load tests and security review.
8. Art/audio, optimization, QA and Android release pipeline.

## Security
- Use original names, maps, characters, UI, art and audio.
- Never commit Firebase service-account keys, Cloudflare API tokens, signing keys or passwords.
- Multiplayer must be server-authoritative; clients must not decide match results or inventory ownership.
