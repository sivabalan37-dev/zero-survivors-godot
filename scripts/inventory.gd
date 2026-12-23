extends Node
## Local prototype inventory. Multiplayer authority must move to the server later.

signal inventory_changed(snapshot: Dictionary)
signal item_collected(display_name: String, amount: int)

const ITEM_DATA := {
    "light_ammo": {"name":"Light Ammo","category":"ammo","max_stack":180},
    "energy_cell": {"name":"Energy Cell","category":"ammo","max_stack":120},
    "field_kit": {"name":"Field Kit","category":"healing","max_stack":5},
    "armor_plate": {"name":"Armor Plate","category":"armor","max_stack":3},
    "barrier_pod": {"name":"Barrier Pod","category":"utility","max_stack":3},
    "viper_rifle": {"name":"Viper Rifle","category":"weapon","max_stack":1},
    "pulse_carbine": {"name":"Pulse Carbine","category":"weapon","max_stack":1},
    "nova_repeater": {"name":"Nova Repeater","category":"weapon","max_stack":1},
    "pulse_cell": {"name":"Pulse Cell","category":"ammo","max_stack":120},
    "nova_charge": {"name":"Nova Charge","category":"ammo","max_stack":90}
}

var stacks: Dictionary = {}
var equipped_weapon := ""
var armor_level := 0

func add_item(item_id: String, amount: int = 1) -> int:
    if not ITEM_DATA.has(item_id) or amount <= 0:
        return 0
    var item: Dictionary = ITEM_DATA[item_id]
    var current := int(stacks.get(item_id, 0))
    var capacity := int(item.max_stack) - current
    var accepted := mini(amount, maxi(0, capacity))
    if accepted <= 0:
        return 0
    stacks[item_id] = current + accepted
    if item.category == "weapon":
        equipped_weapon = item_id
    if item.category == "armor":
        armor_level = mini(3, armor_level + accepted)
    inventory_changed.emit(get_snapshot())
    item_collected.emit(str(item.name), accepted)
    return accepted

func get_snapshot() -> Dictionary:
    return {
        "stacks": stacks.duplicate(true),
        "equipped_weapon": equipped_weapon,
        "armor_level": armor_level
    }

func get_item_count(item_id: String) -> int:
    return int(stacks.get(item_id, 0))

func get_display_lines() -> Array[String]:
    var lines: Array[String] = []
    for item_id in stacks:
        var item: Dictionary = ITEM_DATA[item_id]
        lines.append("%s  x%d" % [item.name, stacks[item_id]])
    if lines.is_empty():
        lines.append("Inventory empty")
    return lines

func use_field_kit() -> bool:
    if get_item_count("field_kit") <= 0:
        return false
    stacks["field_kit"] -= 1
    if stacks["field_kit"] <= 0:
        stacks.erase("field_kit")
    inventory_changed.emit(get_snapshot())
    return true
