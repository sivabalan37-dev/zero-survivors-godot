# Phase 4 test plan — pickups and inventory

## Import and launch
1. Import `project.godot` in Godot 4.x.
2. Run `scenes/main.tscn`; check the debugger for parse/runtime errors.
3. Confirm the six pickup types appear around the player spawn and nearby map locations.

## Collection
4. Walk close to Light Ammo; confirm it is collected and the pickup disappears.
5. Collect Energy Cells, Field Kits, Armor Plates, Barrier Pods and the Viper Rifle.
6. Confirm a pickup notice shows the item name and accepted quantity.
7. Open BAG; confirm each collected stack is listed.
8. Confirm the one-item weapon stack cap is enforced.
9. Confirm armor level does not exceed three.
10. Confirm a full stack refuses extra items and leaves the pickup in the world.

## Mobile and edge cases
11. Test movement and pickup collection with the virtual joystick on Android.
12. Test pickup collection while the inventory panel is open.
13. Confirm UI remains readable in landscape on the target screen.
14. Record Godot version, device model, frame rate and any errors.

Known scope limits: pickups auto-collect on proximity; Field Kits are stored but do not restore health yet; Armor Plates update a placeholder level only; the Viper Rifle is a stored item and has no firing behavior. This phase has not yet been run in Godot or tested on a real phone.
