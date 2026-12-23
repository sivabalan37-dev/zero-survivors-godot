# Authoritative movement and jumping

## Phase 18 prototype

The MatchInstance Durable Object accepts bounded movement intent only. It does not accept client-supplied coordinates, vertical velocity, jump height, or elapsed time.

- Movement input includes a boolean `jump` intent.
- The server applies a fixed jump impulse (5.2 world units/second) and gravity (9.8 world units/second squared).
- A jump begins only on a rising edge of the jump input while grounded.
- Holding the jump input does not retrigger the jump.
- The ground height is taken from the trusted matchmaking spawn and is fixed for this flat greybox prototype.
- The server clamps simulation steps to 100 ms and persists vertical velocity and grounded state with the player.
- Godot sends the mobile/keyboard jump action as intent and renders the returned authoritative transform.

## Limitations

This is not full 3D collision or terrain physics. The current map has a flat ground assumption; slopes, stairs, ledges, falling off elevated structures, moving platforms, canopy collisions, and fall damage are not implemented. Godot editor import, multiplayer runtime, and Android device validation are still required. The live Cloudflare Worker has not been updated by these source commits.

## Verification

Backend unit tests cover jump initiation, fixed impulse/gravity, landing at the trusted ground height, held-button behavior, and rejection of client-selected vertical coordinates/velocity. Passing CI does not validate Godot runtime behavior.
