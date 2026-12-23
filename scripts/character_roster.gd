extends RefCounted
class_name ZeroSurvivorsRoster

# Original characters for ZERO SURVIVORS. These are not licensed anime characters.
# Each hero has one active skill and distinct passive tuning.
const CHARACTERS := [
    {"id":"kael_vanguard","name":"Kael Veyron","role":"Rally Captain","skill":"Frontier Drive","skill_type":"speed","description":"Gain a short movement-speed burst.","duration":6.0,"cooldown":32.0,"value":1.35,"passive":"Steady Pace: slightly faster movement.","passive_value":1.04,"passive_type":"speed"},
    {"id":"mira_tide","name":"Mira Tide","role":"Pathfinder","skill":"Tide Mend","skill_type":"heal","description":"Restore a small amount of health in training mode.","duration":0.0,"cooldown":48.0,"value":30.0,"passive":"Field Care: healing pickups are more effective.","passive_value":1.1,"passive_type":"heal"},
    {"id":"ren_sol","name":"Ren Solari","role":"Combat Adept","skill":"Solar Lift","skill_type":"jump","description":"Temporarily improve jump control.","duration":7.0,"cooldown":36.0,"value":1.45,"passive":"Light Step: slightly softer movement acceleration.","passive_value":1.05,"passive_type":"speed"},
    {"id":"aya_kestrel","name":"Aya Kestrel","role":"Blade Dancer","skill":"Kestrel Dash","skill_type":"dash","description":"Perform a quick forward mobility burst.","duration":0.0,"cooldown":28.0,"value":12.0,"passive":"Quick Recovery: shorter skill cooldowns.","passive_value":0.95,"passive_type":"cooldown"},
    {"id":"taro_ember","name":"Taro Ember","role":"Guardian","skill":"Ember Ward","skill_type":"shield","description":"Gain temporary protective shield points.","duration":8.0,"cooldown":42.0,"value":35.0,"passive":"Resilient: slightly stronger shield effects.","passive_value":1.1,"passive_type":"shield"},
    {"id":"sena_void","name":"Sena Void","role":"Tactician","skill":"Quiet Field","skill_type":"stealth","description":"Become harder to spot in the local training prototype.","duration":5.0,"cooldown":44.0,"value":0.35,"passive":"Low Profile: reduced visual marker range.","passive_value":0.9,"passive_type":"stealth"},
    {"id":"dax_storm","name":"Dax Storm","role":"Storm Runner","skill":"Static Rush","skill_type":"speed","description":"Gain a powerful but brief speed burst.","duration":4.0,"cooldown":38.0,"value":1.55,"passive":"Storm Legs: slightly faster movement.","passive_value":1.03,"passive_type":"speed"},
    {"id":"niko_arc","name":"Niko Arclight","role":"Energy Specialist","skill":"Arc Recharge","skill_type":"mp","description":"Restore a little MP in training mode.","duration":0.0,"cooldown":50.0,"value":25.0,"passive":"Efficient Core: MP pickups are more effective.","passive_value":1.1,"passive_type":"mp"},
    {"id":"elara_wisp","name":"Elara Wisp","role":"Scout","skill":"Wisp Pulse","skill_type":"scan","description":"Reveal nearby training bots with a brief pulse.","duration":4.0,"cooldown":40.0,"value":28.0,"passive":"Wide Awareness: scan range increased.","passive_value":1.15,"passive_type":"scan"},
    {"id":"orion_crest","name":"Orion Crest","role":"Strategist","skill":"Command Link","skill_type":"team_speed","description":"Briefly boost nearby training allies; online team sync is not connected.","duration":6.0,"cooldown":46.0,"value":1.2,"passive":"Clear Orders: slightly longer team effects.","passive_value":1.08,"passive_type":"duration"},
    {"id":"lyra_frost","name":"Lyra Frost","role":"Defender","skill":"Frost Barrier","skill_type":"shield","description":"Create a stronger temporary shield reserve.","duration":7.0,"cooldown":48.0,"value":50.0,"passive":"Cold Guard: shield effects last longer.","passive_value":1.12,"passive_type":"shield"},
    {"id":"kairo_nova","name":"Kairo Nova","role":"Explorer","skill":"Nova Leap","skill_type":"jump","description":"Gain a high, controlled jump boost.","duration":5.0,"cooldown":34.0,"value":1.7,"passive":"Explorer: slightly faster movement.","passive_value":1.03,"passive_type":"speed"},
    {"id":"vesper_quill","name":"Vesper Quill","role":"Analyst","skill":"Threat Mark","skill_type":"scan","description":"Briefly mark nearby training bots.","duration":6.0,"cooldown":42.0,"value":36.0,"passive":"Sharp Read: scan range increased.","passive_value":1.2,"passive_type":"scan"},
    {"id":"bram_iron","name":"Bram Ironwell","role":"Bulwark","skill":"Iron Stance","skill_type":"shield","description":"Gain a moderate shield and slower movement.","duration":9.0,"cooldown":52.0,"value":65.0,"passive":"Heavy Frame: stronger shield reserve.","passive_value":1.15,"passive_type":"shield"},
    {"id":"zuri_flash","name":"Zuri Flash","role":"Courier","skill":"Flash Step","skill_type":"dash","description":"Quickly move in the direction you are facing.","duration":0.0,"cooldown":30.0,"value":15.0,"passive":"Fleet: slightly faster movement.","passive_value":1.06,"passive_type":"speed"},
    {"id":"noa_harmony","name":"Noa Harmony","role":"Support","skill":"Second Wind","skill_type":"heal","description":"Restore health in the local training prototype.","duration":0.0,"cooldown":54.0,"value":45.0,"passive":"Support Care: healing effects improved.","passive_value":1.15,"passive_type":"heal"},
    {"id":"silas_echo","name":"Silas Echo","role":"Recon","skill":"Echo Map","skill_type":"scan","description":"Pulse a wider area around your position.","duration":5.0,"cooldown":50.0,"value":44.0,"passive":"Echo Sense: scan range increased.","passive_value":1.25,"passive_type":"scan"},
    {"id":"rhea_comet","name":"Rhea Comet","role":"All-Rounder","skill":"Comet Rhythm","skill_type":"balanced","description":"Briefly improve movement and jump together.","duration":6.0,"cooldown":45.0,"value":1.18,"passive":"Adaptable: small movement bonus.","passive_value":1.025,"passive_type":"speed"}
]

static func get_all() -> Array:
    return CHARACTERS.duplicate(true)

static func get_by_id(character_id: String) -> Dictionary:
    for character in CHARACTERS:
        if character.id == character_id:
            return character.duplicate(true)
    return CHARACTERS[0].duplicate(true)
