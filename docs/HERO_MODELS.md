# Original Hero Models and Portraits

## Implemented

- `scripts/hero_visual.gd` builds an original low-poly hero from lightweight Godot primitive meshes.
- The player controller creates the rig at runtime and rebuilds its palette/equipment layout when a different hero is selected.
- The rig includes a helmet/head, visor, chest plate/core, backpack, shoulder armor, arms, legs and boots.
- A lightweight procedural walk cycle animates the arms and legs from horizontal movement speed.
- Eighteen distinct color palettes correspond to the original ZERO SURVIVORS roster.
- `scripts/hero_portrait.gd` draws a small stylized portrait in the character-selection HUD and updates when the selected hero changes.
- No downloaded assets, licensed anime likenesses or external model files are used.

## Deliberate prototype limits

These are low-poly procedural placeholders, not final artist-authored character models. They do not yet include facial expressions, hair variation, detailed outfits, weapon attachments, emotes, hit reactions, crouch/prone animations, jump/landing animation sets, or skeletal retargeting. Remote multiplayer players still use the earlier capsule placeholder and do not yet receive the local hero rig.

## Validation status

Source committed only. Godot editor import, scene execution, animation quality, mobile rendering performance and Android touch/layout behavior have not yet been tested. Do not mark the character-art phase production-ready until those checks pass.
