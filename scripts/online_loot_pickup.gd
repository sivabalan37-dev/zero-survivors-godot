extends Area3D
class_name ZeroSurvivorsOnlineLootPickup

signal claim_requested(drop_id: String)

var drop_id := ""
var item_id := ""
var is_crate := false
var amount := 1
var pending := false
var pickup_label: Label3D

func configure(drop: Dictionary) -> void:
    is_crate = drop.has("crateId")
    drop_id = str(drop.get("crateId", drop.get("dropId", "")))
    item_id = str(drop.get("itemId", ""))
    amount = maxi(0 if is_crate else 1, int(drop.get("itemCount", drop.get("amount", 1))))
    var position_data: Dictionary = drop.get("position", {}) if drop.get("position", {}) is Dictionary else {}
    position = Vector3(
        float(position_data.get("x", 0.0)),
        float(position_data.get("y", 0.25)),
        float(position_data.get("z", 0.0))
    )
    if is_instance_valid(pickup_label):
        pickup_label.text = _display_text()

func _ready() -> void:
    monitoring = not is_crate or amount > 0
    monitorable = true
    collision_layer = 0
    collision_mask = 1
    var shape_node := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 2.0
    shape_node.shape = sphere
    add_child(shape_node)
    _build_visual()
    body_entered.connect(_on_body_entered)

func _build_visual() -> void:
    var mesh_node := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(1.0, 0.68, 0.82) if is_crate else Vector3(0.72, 0.42, 0.72)
    mesh_node.mesh = mesh
    mesh_node.position.y = 0.35
    var material := StandardMaterial3D.new()
    material.albedo_color = _item_color()
    material.emission_enabled = true
    material.emission = material.albedo_color * 0.28
    mesh_node.material_override = material
    add_child(mesh_node)

    pickup_label = Label3D.new()
    pickup_label.text = _display_text()
    pickup_label.position.y = 1.0
    pickup_label.font_size = 22
    pickup_label.outline_size = 5
    pickup_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    add_child(pickup_label)

func set_pending(value: bool) -> void:
    pending = value
    if is_instance_valid(pickup_label):
        pickup_label.text = "CLAIMING…" if pending else _display_text()

func _on_body_entered(body: Node3D) -> void:
    if pending or (is_crate and amount <= 0) or body.name != "Player" or drop_id.is_empty():
        return
    set_pending(true)
    claim_requested.emit(drop_id)

func _display_text() -> String:
    if not is_crate:
        return _display_name().to_upper()
    return "ELIMINATION CACHE • EMPTY" if amount <= 0 else "ELIMINATION CACHE • %d ITEMS" % amount

func _display_name() -> String:
    if is_crate:
        return "Elimination Cache"
    match item_id:
        "arc_tool": return "Arc Tool"
        "barrier_pod": return "Barrier Pod"
        "field_kit": return "Field Kit"
        "armor_plate": return "Armor Plate"
        "energy_cell": return "Energy Cell"
        _: return "Supply"

func _item_color() -> Color:
    if is_crate:
        return Color("#d99036")
    match item_id:
        "field_kit": return Color("#45d483")
        "armor_plate": return Color("#b8c7d9")
        "energy_cell": return Color("#44bce8")
        "barrier_pod": return Color("#48e3df")
        _: return Color("#e8bd54")
