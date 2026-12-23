# Veyra Island Vehicles

The first vehicle prototype adds eight server-owned vehicles to each MatchInstance: alternating Trail Rovers and Sand Buggies. Both are two-seat vehicles with a driver seat and a passenger seat. Their spawn points are deterministic, separated and checked against the shared Veyra collision map with a larger vehicle footprint.

## Enter and exit

A player within 7 world units can use the on-screen vehicle button. The server assigns the driver seat first, then the passenger seat. A third player receives `VEHICLE_FULL`. Eliminated players cannot enter.

Exit is accepted only when the vehicle speed is at or below 1.5 world units/second. The server chooses a nearby safe exit point; blocked exits are rejected. A disconnected or eliminated occupant releases their seat. If the driver leaves, the vehicle is stopped.

## Driving authority

The driver sends only bounded steering and throttle input with a monotonic sequence number. The MatchInstance calculates acceleration, reverse/forward speed limits, steering, position, and rotation using server elapsed time. Client-supplied coordinates, speed, damage or vehicle state are ignored. Driving is checked against the island collision map and other vehicles. Ordinary on-foot movement is rejected while a player is seated.

The server publishes vehicle snapshots and synchronized occupant positions. The passenger receives the same vehicle transform but cannot send driving controls. Godot renders original low-poly Trail Rover and Sand Buggy models, with a two-seat status label. The joystick is reused: horizontal input steers and vertical input accelerates or reverses. The tactical minimap shows all eight vehicle locations, using separate R/B markers and a brighter tint for occupied vehicles.

## Engine, wheels and suspension

Each vehicle has a procedural positional engine loop that starts while at least one seat is occupied and stops when the vehicle is empty or destroyed. Audio pitch and volume respond to server-reported speed. Wheel rigs rotate from vehicle speed, front wheels visibly steer from the server-reported steering input, and the body uses a subtle speed-dependent suspension/bounce animation. These are lightweight visual/audio effects, not physical spring or tire simulation.

## Mobile performance notes

Vehicle wheel, suspension and engine-pitch presentation updates are capped at 30 Hz rather than running every rendered frame. Seat and health labels are hidden beyond 48 world units and their distance check runs four times per second. The nearby vehicle interaction HUD refreshes at approximately 6.7 Hz; server vehicle snapshots still update the actual vehicle state and visual transforms. These are presentation optimizations only and do not reduce server validation frequency.

## Lights and horn

The driver can toggle server-owned headlights. Headlight state is included in vehicle snapshots, and Godot renders two low-cost SpotLight3D beams with shadows disabled. Brake lamps illuminate when a moving vehicle is coasting/braking, and reverse lamps illuminate while reverse throttle is active. The horn is available to either occupant; the MatchInstance checks seat occupancy and applies a 1.2-second per-player cooldown before broadcasting the horn event. The client plays a short positional procedural horn tone.

## Match day/night

A lightweight 10-minute lighting cycle follows the match clock: daylight fades toward a darker midpoint and returns toward dawn by match end. The DirectionalLight3D has shadows disabled, and ambient environment energy is adjusted smoothly to keep the scene readable on low-end mobile devices. The cycle is presentation-only and does not change gameplay visibility, AI, or server hit validation.

## Damage and repair

Each vehicle starts with 300 server-owned health. Damage comes only from server-detected collisions: impact damage scales from the vehicle's previous server speed, is capped at 75 per collision event, and a vehicle-to-vehicle impact also applies half that amount to the other vehicle. Clients cannot send health, damage or impact coordinates. A vehicle at zero health is destroyed and cannot be driven or entered, but occupants can exit once it has stopped.

A Vehicle Repair Kit is added to the server inventory and one appears in the deterministic island loot table. A player must be outside a vehicle and within 6 world units of a damaged vehicle to repair it. Each kit restores up to 125 health, capped at 300, with a 1.5-second server cooldown. The repair amount and kit consumption are calculated by the server. The HUD shows vehicle health, impact alerts and a repair button when a damaged vehicle is nearby.

## Prototype limits

This is a first driving implementation, not a production vehicle physics stack. The flat-ground model does not simulate physical spring forces, tire grip, terrain deformation, wheel traction, fuel, vehicle weapons, or weapon damage against vehicles. A physical Android playtest, low-end audio/performance tuning, Cloudflare deployment and real multi-device multiplayer verification have not been performed.


## Validation status

Backend CI passed 114/114 tests for vehicle spawning, seat assignment, right-steering direction, driving authority, safe exits, elimination cleanup, vehicle-to-vehicle blocking, impact damage, destruction, and repair-kit rules. Godot 4 headless project import and scene startup passed for the vehicle models, engine audio, wheel/suspension animation, mobile controls and minimap integration. Physical Android handling and performance tests, Cloudflare deployment and live multi-device passenger verification remain outstanding.
