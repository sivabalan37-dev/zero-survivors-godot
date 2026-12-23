# Phase 2 test plan

## Import and launch
1. Import `project.godot` in Godot 4.x.
2. Run `scenes/main.tscn`; confirm there are no parse errors or runtime errors.
3. Confirm the player, training ground, HUD and storm ring appear.

## Movement and camera
4. Test WASD and arrow-key movement on desktop.
5. Test the virtual joystick with mouse input in the editor.
6. On Android, drag the left joystick in all directions; confirm movement stops when the touch is released.
7. Confirm the joystick deadzone prevents unwanted movement from tiny touches.
8. Drag on the right side of the screen; confirm the camera rotates and pitch remains clamped.
9. Move around the training area; confirm the camera smoothly follows the player.
10. Press and release JUMP; confirm one jump per grounded press.

## HUD and performance
11. Confirm the HUD and controls remain inside the screen in portrait/landscape test sizes; adjust project orientation before final mobile release.
12. Confirm timer counts down and the Null Storm label changes after 30 seconds.
13. Check touch responsiveness, frame rate, memory use and thermal behavior on the target Android phone.

Record Godot version, device model, screen orientation, average frame rate and error messages. Do not mark device-tested until tested on a real device. Phase 2 source changes have not yet been validated by running Godot.
