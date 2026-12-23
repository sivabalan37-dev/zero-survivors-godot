# Veyra Island Vehicles

The first vehicle prototype adds eight server-owned vehicles to each MatchInstance: alternating Trail Rovers and Sand Buggies. Both are two-seat vehicles with a driver seat and a passenger seat. Their spawn points are deterministic, separated and checked against the shared Veyra collision map with a larger vehicle footprint.

## Enter and exit

A player within 7 world units can use the on-screen vehicle button. The server assigns the driver seat first, then the passenger seat. A third player receives `VEHICLE_FULL`. Eliminated players cannot enter.

Exit is accepted only when the vehicle speed is at or below 1.5 world units/second. The server chooses a nearby safe exit point; blocked exits are rejected. A disconnected or eliminated occupant releases their seat. If the driver leaves, the vehicle is stopped.

## Driving authority

The driver sends only bounded steering and throttle input with a monotonic sequence number. The MatchInstance calculates acceleration, reverse/forward speed limits, steering, position, and rotation using server elapsed time. Client-supplied coordinates, speed, damage or vehicle state are ignored. Driving is checked against the island collision map and other vehicles. Ordinary on-foot movement is rejected while a player is seated.

The server publishes vehicle snapshots and synchronized occupant positions. The passenger receives the same vehicle transform but cannot send driving controls. Godot renders original low-poly Trail Rover and Sand Buggy models, with a two-seat status label. The joystick is reused: horizontal input steers and vertical input accelerates or reverses. The tactical minimap shows all eight vehicle locations, using separate R/B markers and a brighter tint for occupied vehicles.

## Prototype limits

This is a first driving implementation, not a production vehicle physics stack. Vehicle suspension, wheel rotation/steering animation, damage, fuel, repair, vehicle weapons, vehicle-specific sound, seat switching, and a physical Android playtest remain future work. The current vehicle movement uses a simplified flat-ground model and conservative map collision radius. Cloudflare deployment and real multi-device multiplayer verification have not been performed.


## Validation status

Backend CI passed 111/111 tests for vehicle spawning, seat assignment, right-steering direction, driving authority, safe exits, elimination cleanup and vehicle-to-vehicle blocking. Godot 4 headless project import and scene startup passed for the vehicle visuals, mobile controls and minimap integration. Physical Android handling and performance tests, Cloudflare deployment and live multi-device passenger verification remain outstanding.
