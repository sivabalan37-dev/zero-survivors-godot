# Phase 5 test plan — match flow and roaming bots

## Match flow
1. Import and run the project in Godot 4.x; check the debugger for errors.
2. Confirm the match timer starts at 10:00 and counts down.
3. Confirm the Null Storm announces six phases and the displayed radius decreases at each phase.
4. Confirm the final phase reaches an 18 m radius.
5. Confirm the simulation transitions to RESULTS at 00:00 and stops advancing.

## Roaming bot foundation
6. Confirm four placeholder bots spawn at the listed test locations.
7. Observe each bot move between randomly selected nearby points and pause briefly.
8. Confirm bots remain non-combatant placeholders and do not target or damage the player.

## Regression and mobile
9. Recheck joystick movement, camera drag, jump, pickup collection and inventory.
10. Test in landscape on Android and record device, Godot version, FPS and debugger output.

The phase schedule is a prototype timing model, not yet tuned from live-match playtests. The storm is currently a visual boundary only: it does not apply gameplay pressure or damage. Bots use simple local roaming, not navigation meshes, matchmaking, squad logic or server authority. No Godot runtime or Android test has yet been completed.
