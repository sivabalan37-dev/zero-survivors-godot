extends Node3D
class_name ZeroSurvivorsPetVisual

# Small procedural cosmetic companions. No gameplay, collision, or combat effects.
var pet_id := ""
var phase := 0.0
var base_offset := Vector3(0.82, 0.78, 0.42)

func _ready() -> void:
    position = base_offset

func build(value: String) -> void:
    pet_id = value if value in ["emberling", "holo_fox", "skyfinch"] else ""
    for child in get_children():
        child.queue_free()
    visible = not pet_id.is_empty()
    if pet_id.is_empty():
        return
    var shell_color := Color("#ff9954")
    var glow_color := Color("#ffe0a0")
    var dark_color := Color("#78452e")
    match pet_id:
        "holo_fox":
            shell_color = Color("#8c8cff")
            glow_color = Color("#d9dcff")
            dark_color = Color("#393a70")
        "skyfinch":
            shell_color = Color("#63cbb7")
            glow_color = Color("#d6fff3")
            dark_color = Color("#245f5a")
    _sphere("Body", Vector3(0, 0, 0), Vector3(0.30, 0.24, 0.34), shell_color)
    _sphere("Head", Vector3(0, 0.19, -0.20), Vector3(0.22, 0.21, 0.22), glow_color)
    _sphere("Left eye", Vector3(-0.09, 0.21, -0.39), Vector3(0.035, 0.045, 0.025), dark_color)
    _sphere("Right eye", Vector3(0.09, 0.21, -0.39), Vector3(0.035, 0.045, 0.025), dark_color)
    match pet_id:
        "emberling":
            _cone("Flame crest", Vector3(0, 0.43, -0.18), 0.11, 0.32, Color("#ffcf69"))
            _sphere("Tail glow", Vector3(0, 0.02, 0.34), Vector3(0.12, 0.15, 0.18), glow_color)
        "holo_fox":
            _cone("Left ear", Vector3(-0.13, 0.40, -0.19), 0.07, 0.25, glow_color)
            _cone("Right ear", Vector3(0.13, 0.40, -0.19), 0.07, 0.25, glow_color)
            _sphere("Fox tail", Vector3(0, 0.08, 0.38), Vector3(0.14, 0.16, 0.30), shell_color)
        "skyfinch":
            _sphere("Left wing", Vector3(-0.28, 0.02, 0.02), Vector3(0.20, 0.07, 0.16), glow_color)
            _sphere("Right wing", Vector3(0.28, 0.02, 0.02), Vector3(0.20, 0.07, 0.16), glow_color)
            _cone("Beak", Vector3(0, 0.16, -0.43), 0.06, 0.14, Color("#f2bd58"))

func _process(delta: float) -> void:
    if not visible:
        return
    phase += delta * 1.35
    position = base_offset + Vector3(
        sin(phase) * 0.16,
        sin(phase * 2.0) * 0.045,
        cos(phase) * 0.14
    )
    rotation.y = sin(phase * 0.5) * 0.12

func _sphere(label: String, at: Vector3, dimensions: Vector3, color: Color) -> void:
    var mesh := MeshInstance3D.new()
    mesh.name = label
    var sphere := SphereMesh.new()
    sphere.radius = 0.5
    sphere.height = 1.0
    mesh.mesh = sphere
    mesh.scale = dimensions
    mesh.position = at
    mesh.material_override = _material(color)
    add_child(mesh)

func _cone(label: String, at: Vector3, radius: float, height: float, color: Color) -> void:
    var mesh := MeshInstance3D.new()
    mesh.name = label
    var cone := CylinderMesh.new()
    cone.top_radius = 0.0
    cone.bottom_radius = radius
    cone.height = height
    mesh.mesh = cone
    mesh.position = at
    mesh.material_override = _material(color)
    add_child(mesh)

func _material(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.72
    return material
