extends Area3D
## Touch-to-collect world pickup. Server validation will replace client authority online.

@export_enum("light_ammo","energy_cell","field_kit","armor_plate","barrier_pod","pulse_carbine","nova_repeater","pulse_cell","nova_charge","viper_rifle") var item_id := "light_ammo"
@export_range(1, 180, 1) var amount := 30
@export var display_label := ""

var collected := false

func _ready() -> void:
    monitoring = true
    monitorable = true
    collision_layer = 0
    collision_mask = 1
    var shape_node := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 1.6
    shape_node.shape = sphere
    add_child(shape_node)
    _build_visual()
    body_entered.connect(_on_body_entered)

func _build_visual() -> void:
    var mesh_node := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.8,0.45,0.8)
    mesh_node.mesh = mesh
    mesh_node.position.y = 0.35
    var material := StandardMaterial3D.new()
    material.albedo_color = _item_color()
    material.emission_enabled = true
    material.emission = _item_color() * 0.22
    mesh_node.material_override = material
    add_child(mesh_node)

    var label := Label3D.new()
    label.text = display_label if not display_label.is_empty() else item_id.replace("_"," ").to_upper()
    label.position.y = 1.0
    label.font_size = 24
    label.outline_size = 5
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    add_child(label)

func _item_color() -> Color:
    match item_id:
        "light_ammo", "energy_cell", "pulse_cell":
            return Color(0.25,0.7,0.95)
        "field_kit":
            return Color(0.25,0.85,0.48)
        "armor_plate":
            return Color(0.65,0.7,0.78)
        "barrier_pod":
            return Color(0.15,0.9,0.9)
        "pulse_carbine", "nova_repeater", "nova_charge", "viper_rifle":
            return Color(0.95,0.68,0.22)
        _:
            return Color.WHITE

func _on_body_entered(body: Node3D) -> void:
    if collected or not body.has_method("collect_pickup"):
        return
    if body.collect_pickup(item_id, amount):
        collected = true
        queue_free()
