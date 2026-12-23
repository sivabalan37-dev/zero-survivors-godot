# ZERO SURVIVORS — Godot prototype

Original mobile battle-royale project. This is **Phase 1: playable movement sandbox**, not a finished multiplayer game.

## Engine
- Godot 4.x / GDScript
- Compatibility renderer for broad Android support
- 3D placeholder geometry; original art and audio will be added later

## Run
1. Install the official Godot 4 Android Editor or open in Godot on desktop.
2. Download or clone this repository.
3. Import `project.godot`.
4. Run the project.

## Controls
- Keyboard: WASD or arrow keys; Space to jump.
- Mobile: on-screen directional buttons and Jump.
- Look: drag on the right side of the screen. Desktop: hold right mouse button and move.

## Included
- Procedurally assembled training island blockout
- Third-person placeholder player with collision and gravity
- Basic mobile touch buttons
- Simulation countdown and shrinking training ring visual
- Compatibility renderer configuration

## Not implemented yet
Online matchmaking, authoritative multiplayer, combat systems, inventory, vehicles, character abilities, production map art, audio, anti-cheat, Firebase native sign-in, Cloudflare session services, and Android export signing.

## Planned phases
1. Movement sandbox — current.
2. Camera polish, mobile joystick, interaction prompts, settings and device profiling.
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
