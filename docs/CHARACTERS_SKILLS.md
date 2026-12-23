# ZERO SURVIVORS — Original character roster and skills

ZERO SURVIVORS uses an original cast. The supplied anime names, character designs, logos, signature attacks and other protected franchise elements are not copied into the game. The roster below uses broad character archetypes only, with new names, appearances and skill concepts.

## Roster

| Original hero | Role | Active skill | Prototype effect |
|---|---|---|---|
| Kael Veyron | Rally Captain | Frontier Drive | Short movement-speed burst |
| Mira Tide | Pathfinder | Tide Mend | Restore a small amount of HP |
| Ren Solari | Combat Adept | Solar Lift | Improved jump |
| Aya Kestrel | Blade Dancer | Kestrel Dash | Forward mobility burst |
| Taro Ember | Guardian | Ember Ward | Temporary shield reserve |
| Sena Void | Tactician | Quiet Field | Temporary translucent visual |
| Dax Storm | Storm Runner | Static Rush | Strong short speed burst |
| Niko Arclight | Energy Specialist | Arc Recharge | Restore MP |
| Elara Wisp | Scout | Wisp Pulse | Reveal nearby training bots |
| Orion Crest | Strategist | Command Link | Local movement boost; no team sync yet |
| Lyra Frost | Defender | Frost Barrier | Larger temporary shield reserve |
| Kairo Nova | Explorer | Nova Leap | Stronger jump boost |
| Vesper Quill | Analyst | Threat Mark | Reveal nearby training bots at longer range |
| Bram Ironwell | Bulwark | Iron Stance | Large temporary shield reserve |
| Zuri Flash | Courier | Flash Step | Forward mobility burst |
| Noa Harmony | Support | Second Wind | Restore more HP |
| Silas Echo | Recon | Echo Map | Wide training-bot scan |
| Rhea Comet | All-Rounder | Comet Rhythm | Combined movement and jump boost |

## Skill rules

- Each character has one active skill, cooldown, duration/value tuning and a passive bonus category.
- The HUD includes a character selector, skill description and active skill button.
- The first character is selected by default; the player can change selection in the local training scene.
- Recon skills temporarily highlight training bots within range.
- Mobility, jump, dash, healing, MP, shield and stealth effects are prototype effects.
- Online character selection and skill activation now have server-side message validation and per-character cooldown timestamps. Clients cannot supply skill values, healing amounts, MP, shield points or cooldown durations.
- Server-side heal, MP and shield skills update stored player state. Shield absorbs trusted server damage before HP.
- Server-authoritative movement now applies speed, short dash bursts and jump multipliers. Team-speed creates an 18 m teammate aura, calculated from server-owned team and position state.
- Scan skills return a server-calculated list of connected nearby opponents to the activating player. Stealth state is server-owned and remote avatars hide while its timed effect is active.
- The Godot character selector and skill button now send online actions, and the UI receives server confirmation, cooldown information and scan counts.
- Remaining work: validate GDScript in Godot, add a proper minimap/radar for scan results, improve stealth feedback, and test the full experience with multiple live clients.
- Shield points are stored locally but cannot absorb damage yet because the authoritative damage/armor pipeline is not connected.
- Healing and MP skills affect local training values only; they do not modify server player state.
- Team buffs currently affect only the local training player.

## Art and licensing direction

Create original 3D models, outfits, colors, animations, portraits, voice lines and effects for each hero. Do not use anime screenshots, logos, character models, signature costumes or recognisable franchise-specific moves. A commercial crossover would require permission/licensing from the relevant rights holders.

## Validation status

Backend skill rules and WebSocket validation have automated source tests. Source implementation only: backend CI does not parse or run Godot GDScript. Godot editor import, visual layout, animation, Android touch testing, full movement/visibility/team skill effects and UI-to-server integration remain pending.
