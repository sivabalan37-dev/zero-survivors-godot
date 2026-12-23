# Weapon animation and combat feedback

## Implemented source
- Original low-poly hero rigs use weapon-specific recoil strength and attack-pose timing for the Arc Tool, Pulse Carbine and Nova Repeater.
- A short cyan/teal/amber pulse beam is rendered locally when the client sends a fire request.
- The beam is a brief visual tracer only. It does not determine collision, target selection or damage.
- A confirmed server hit displays a hit notice and a short impact flash at the known remote target position when available.
- Short synthesized one-shot tones provide firing and confirmed-hit feedback without external audio assets.
- Visual effects and audio are kept lightweight for mobile compatibility.

## Authority and limitations
- The server remains authoritative for fire rate, ammo, target selection, damage, shields, armor, health and elimination.
- The client may predict the firing animation and tracer after sending a valid fire request; only a server-confirmed result displays hit confirmation.
- Current tracer and impact visuals are local to the firing client. Other players do not yet receive synchronized shot/impact events.
- Sounds are generated procedurally and are placeholders, not final authored sound design.
- No physical projectile simulation, camera recoil, spread, attachment animation, reload animation or hit reaction animation is included.
- Godot CI import/startup checks do not replace visual inspection or Android device testing.

## Synchronized multiplayer feedback
- The match instance broadcasts server-generated shot and reload events to connected players in that instance.
- Shot events include the server-owned shooter reference, weapon ID, muzzle-origin estimate, facing direction and (when confirmed) target reference/impact position.
- Remote clients render the firing pulse and reload pose; the target client plays a brief hit reaction when its player reference is the confirmed target.
- The firing client still uses its immediate local firing prediction and ignores its own echoed shot event to avoid duplicate tracers.
- Event data is visual feedback only. Clients cannot submit these events, select targets or set damage.
- These are event-driven visual effects, not a continuous projectile simulation. Network latency and interpolation may make effects appear slightly after the actual server action.
