# Phase 3 test plan — Veyra Island

## Import and launch
1. Import `project.godot` in Godot 4.x.
2. Run `scenes/main.tscn`; confirm there are no parse errors or runtime errors.
3. Confirm the player spawns near the central Zero Tower area and the camera follows.

## Map verification
4. Confirm all 12 location labels appear: Zero Tower, Research Lab, Rustyard, Clifftop Fort, Harbor 7, Greenfall Village, Market Square, Airstrip, Dam Gate, Old Quarry, Monsoon Marsh and Lighthouse Point.
5. Confirm roads connect the main locations.
6. Confirm water channels and all three bridge decks are visible.
7. Walk into a building shell and bridge edge; confirm static collision prevents walking through solid structures.
8. Confirm trees and five Reboot Beacon placeholders appear across the island.
9. Check that no major location is hidden under the player spawn or camera.

## Mobile verification
10. Test landscape orientation and both touch controls on the target Android device.
11. Check frame rate, memory use, loading time and thermal behavior on the 3 GB RAM target.
12. Record Godot version, device model, average frame rate and errors.

Known scope limits: the island is a flat greybox; rivers are visual only; buildings are not enterable; beacons are not interactive. Do not mark Phase 3 device-tested until it has been run on a real phone.
