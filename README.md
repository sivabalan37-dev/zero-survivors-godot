# ZERO SURVIVORS — Godot prototype

Original mobile battle-royale project. Phase 7 adds a separate Cloudflare API source foundation for Firebase-verified game sessions, D1 username claims and authenticated room handshakes. Phase 6 adds a Firebase email/password account and profile foundation for the dedicated ZERO SURVIVORS Firebase project. Phase 5 adds a six-stage Null Storm schedule, match timer/state tracking and roaming bot movement prototypes, building on the Phase 4 inventory and pickup systems for the Veyra Island greybox. Phase 20 adds a 200 HP pool and a 200 MP reserve prototype with server-side gradual MP-to-HP restoration. The source now also includes an original 18-hero roster with unique skill concepts and a local training selector. This remains a prototype, not a finished or deployed multiplayer game.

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
- Cloudflare Worker source for Firebase ID-token verification and 15-minute HMAC game sessions
- D1-backed unique username claim and authenticated WebSocket room gateway source
- Godot API client for obtaining the game session and claiming a username
- Proximity pickups, collection notifications and BAG inventory panel
- First enterable Greenfall Village house with interior floor, walls, doorway collision, nearby Android door button and animated open/close door
- Two-level Rustyard City Garage blockout with workshop bay, upper office, external stairs, collision geometry and animated touch-operated shutter
- Collectible local-training loot placed inside the Greenfall house and Rustyard garage; pickups update the player's BAG inventory and collection notice.
- Anchored HUD, 200 HP and MP bars, match timer and Null Storm phase/radius display
- Server-authoritative health, bounded damage events, elimination placeholder and gradual MP-to-HP conversion source

## Not implemented yet
Weapon/projectile hit detection, active storm/fall damage sources, MP pickups/objectives, armor damage absorption, healing items, crate looting and server-authoritative indoor loot distribution, weapon firing, ammo consumption, item dropping, random loot tables, production multi-storey building interiors beyond the initial garage blockout, vehicles, bot decision-making and navigation, native Google sign-in plugin, refresh-token renewal, deployed Cloudflare session services, live multiplayer validation, anti-cheat, production art/audio and Android export signing.

## Planned phases
1. Movement sandbox — source implemented; awaiting device verification.
2. Mobile controls, camera and HUD — source implemented; awaiting device verification.
3. Veyra Island greybox — source implemented; awaiting Godot import and device verification.
4. Inventory and pickups — source implemented; awaiting Godot import and device verification.
5. Null Storm rules and match flow — local prototype implemented; awaiting Godot/device validation. Roaming bot movement foundation included.
6. Firebase email/password and profile client foundation — source added; requires Firebase Console setup, rules and Android validation. Native Google plugin remains pending.
7. Cloudflare identity/session and username-claim source foundation — source added; requires D1 schema setup, a separate Worker deployment and integration tests.
8. Matchmaking, authoritative multiplayer simulation, load tests and security review.
9. Art/audio, optimization, QA and Android release pipeline.

## Security
- Use original names, maps, characters, UI, art and audio.
- Never commit Firebase service-account keys, Cloudflare API tokens, signing keys or passwords.
- Multiplayer must be server-authoritative; clients must not decide match results or inventory ownership.


## Original hero visuals

ZERO SURVIVORS includes 18 original procedural low-poly hero visual variants, basic walk-cycle animation and a generated portrait preview in the character selector. These are prototype placeholder models; see [Hero Models](docs/HERO_MODELS.md) for limits and validation status.


## Hero equipment and remote appearance

The procedural heroes now include a cosmetic Arc Tool, basic idle/walk/jump/fall/skill poses, and remote players render the hero selected by the server. These remain visual prototypes; see [Hero Equipment & Animation](docs/HERO_EQUIPMENT_ANIMATION.md). No firing or damage gameplay is included in this visual phase.


## Server inventory and island loot

The match server now owns a 12-stack inventory, deterministic Veyra supply drops, one-time proximity claims, gadget equipment, and bounded Field Kit / Energy Cell use. The client receives private item stacks while remote players only receive public equipment state. See [Game Inventory](docs/GAME_INVENTORY.md). This backend source is tested but not yet deployed to live Cloudflare multiplayer.


## Combat prototype

Server-authoritative fictional Arc Tool pulse combat with server-side target selection, fixed game damage, magazine tracking and timed reload. See `docs/COMBAT_SYSTEM.md`.


## Weapon prototype

Three original fictional energy-tool classes (Arc Tool, Pulse Carbine and Nova Repeater) use server-defined stats, ownership, magazines and reserve ammunition. Weapon/ammo loot and mobile inventory switching are included in source. See `docs/WEAPON_SYSTEM.md`.


## Enterable building foundation — development branch
The `feature/enterable-building-foundation` branch adds the first walk-in building at Greenfall Village. The house is built from procedural Godot 3D geometry and includes a physical doorway, an animated hinged door, an entrance proximity area, and an on-screen interaction button for touch devices. This is an initial playable building blockout, not final production art. The feature still needs an Android Godot import/run test and device verification before it can be marked validated.


## City Garage — development branch
The `feature/enterable-building-foundation` branch adds a two-level Rustyard City Garage blockout. It includes a ground-floor workshop bay, upper office deck, exterior stair access, equipment props, a physical sliding shutter and a nearby Android touch button. This is procedural placeholder geometry and has not yet been imported or tested in the Godot runtime on Android.
