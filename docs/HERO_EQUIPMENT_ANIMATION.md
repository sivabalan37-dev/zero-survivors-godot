# Hero Equipment, Animation and Remote Appearance

## Included in this prototype

- Every original hero visual now carries a small stylized Arc Tool prop built from simple geometry and a glowing cyan emitter. It is a cosmetic placeholder, not a functioning weapon.
- The local hero rig has idle breathing, movement-based arm/leg swing, jump/fall poses and a short skill-action pose.
- Vertical movement feeds jump/fall pose selection.
- The remote-player renderer now uses the same procedural hero rig instead of a generic capsule.
- Remote hero appearance follows the server-owned `characterId` field in player state.
- Remote walk animation uses observed rendered movement speed; remote skill-action and full animation replication are not yet synchronized.

## Not implemented yet

- Functional firing, projectile simulation, damage, reload, ammunition or weapon inventory.
- Weapon selection/attachments or distinct weapon classes.
- Dedicated animation clips, skeletal rigs, blend trees, facial animation, hit reactions, landing recovery, crouch/prone, emotes or animation retargeting.
- Server-synchronized animation events and full remote action replication.
- Artist-authored hero/weapon assets.

## Validation

Source changes are covered by the repository's Godot headless import and startup workflow. This is not a substitute for visual inspection in the Godot editor or testing on Android hardware.
