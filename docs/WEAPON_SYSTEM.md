# Weapon classes, pickups and switching

ZERO SURVIVORS uses three original, fictional energy-tool classes. All statistics below are game-balance values, not real-world weapon specifications.

## Classes

| Class | Magazine | Reload | Damage | Effective range |
|---|---:|---:|---:|---:|
| Arc Tool | 12 | 1.5 s | 25 | 20 m |
| Pulse Carbine | 24 | 1.9 s | 16 | 32 m |
| Nova Repeater | 6 | 2.2 s | 42 | 26 m |

The Pulse Carbine uses Pulse Cells; the Nova Repeater uses Nova Charges. The Arc Tool is the starter tool and does not consume reserve ammunition.

## Server authority
- Weapon ownership and equipped tool are stored in the server inventory.
- Equip requests are accepted only for an owned weapon.
- Weapon class determines its cooldown, range, damage and magazine size on the server.
- The client sends only a fire sequence or reload request; it cannot provide a weapon ID, target, damage, ammo amount or reload duration.
- Target selection uses server-held position and facing, excludes teammates and eliminated/disconnected players, and applies the existing shield/armor/health pipeline.
- Reserve ammo is stored in inventory. A completed reload transfers only available reserve ammo into the server-owned magazine.
- Island loot includes weapon and ammunition pickups. Godot local training pickups also include both classes.
- Mobile inventory controls allow switching to an owned Pulse Carbine or Nova Repeater; the existing PULSE and RELOAD controls operate the equipped server weapon.

## Prototype limits
- Attacks are validated forward-cone pulse hits, not physical projectile simulation.
- No attachments, recoil, spread, weapon-specific animation, projectile travel, or firing sound is implemented.
- No live Cloudflare deployment or Android playtest has been performed.
- Loot seeding uses a fixed prototype set; loot respawn and match-wide balance remain future work.
