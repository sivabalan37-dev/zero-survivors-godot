# ZERO SURVIVORS — Godot prototype

Original mobile battle-royale project. Phase 2 adds a virtual joystick, smoother third-person camera follow and a responsive training HUD. This remains a prototype, not a finished multiplayer game.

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
- Procedurally assembled training island blockout
- Third-person placeholder player with collision and gravity
- Left-side virtual joystick with deadzone and touch tracking
- Smoothed camera follow and clamped camera pitch
- Responsive anchored HUD and jump control
- Simulation countdown and contracting Null Storm visual
- Compatibility renderer configuration

## Not implemented yet
Online matchmaking, authoritative multiplayer, combat systems, inventory, vehicles, character abilities, production map art, audio, anti-cheat, Firebase native sign-in, Cloudflare session services, and Android export signing.

## Planned phases
1. Movement sandbox — implemented, awaiting device verification.
2. Mobile joystick, camera polish and HUD — implemented in source, awaiting Godot/device verification.
3. Veyra Island greybox with 12 original locations and traversal.
4. Inventory, pickups and equipment prototype.
5. Null Storm rules, match flow and bot foundations.
6. Account/profile integration and backend session services.
7. Multiplayer architecture, server validation, load tests and security review.
8. Art/audio, optimization, QA and Android release pipeline.

## Security
- Use original names, maps, characters, UI, art and audio.
- Never commit Firebase service-account keys, Cloudflare API tokens, signing keys or passwords.
- Multiplayer must be server-authoritative; clients must not decide match results.
