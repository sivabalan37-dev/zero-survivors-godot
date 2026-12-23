extends Node3D
class_name ZeroSurvivorsAirdropFlyover
## Lightweight original aircraft and parachute visuals driven by server snapshots.

var airdrop_id := ""
var plane_root: Node3D
var parachute_root: Node3D
var plane_tween: Tween
var parachute_tween: Tween

func _ready() -> void:
    _build_aircraft()
    _build_parachute()
    update_from_server({})

func update_from_server(state: Dictionary) -> void:
    airdrop_id = str(state.get("airdropId", airdrop_id))
    var aircraft_active := bool(state.get("aircraftActive", false))
    plane_root.visible = aircraft_active
    if aircraft_active:
        var plane_data: Dictionary = state.get("aircraftPosition", {}) if state.get("aircraftPosition", {}) is Dictionary else {}
        var plane_target := Vector3(
            float(plane_data.get("x", 0.0)),
            float(plane_data.get("y", 32.0)),
            float(plane_data.get("z", 0.0))
        )
        plane_root.rotation.y = float(state.get("aircraftRotationY", -PI * 0.5))
        _move_visual(plane_root, plane_target, 4.6, true)

    var parachute_active := bool(state.get("parachuteActive", false))
    parachute_root.visible = parachute_active
    if parachute_active:
        var crate_data: Dictionary = state.get("parachutePosition", {}) if state.get("parachutePosition", {}) is Dictionary else {}
        var crate_target := Vector3(
            float(crate_data.get("x", 0.0)),
            float(crate_data.get("y", 30.0)),
            float(crate_data.get("z", 0.0))
        )
        _move_visual(parachute_root, crate_target, 4.6, false)

func _move_visual(node: Node3D, target: Vector3, duration: float, aircraft: bool) -> void:
    var old_tween: Tween = plane_tween if aircraft else parachute_tween
    if is_instance_valid(old_tween):
        old_tween.kill()
    var tween := create_tween()
    tween.set_trans(Tween.TRANS_LINEAR)
    tween.tween_property(node, "position", target, duration)
    if aircraft:
        plane_tween = tween
    else:
        parachute_tween = tween

func _build_aircraft() -> void:
    plane_root = Node3D.new()
    plane_root.name = "SupplyAircraft"
    add_child(plane_root)

    var body_material := _material(Color("#a9bac5"), 0.12)
    var wing_material := _material(Color("#657e8c"), 0.08)
    var glass_material := _material(Color("#43c7df"), 0.42)

    _add_box(plane_root, "Fuselage", Vector3(1.25, 0.9, 5.8), Vector3(0, 0, 0), body_material)
    _add_box(plane_root, "MainWing", Vector3(9.0, 0.22, 1.45), Vector3(0, -0.04, -0.15), wing_material)
    _add_box(plane_root, "TailWing", Vector3(3.2, 0.16, 0.82), Vector3(0, 0.32, 2.25), wing_material)
    _add_box(plane_root, "TailFin", Vector3(0.18, 1.15, 1.05), Vector3(0, 0.72, 2.18), body_material)
    _add_box(plane_root, "Cockpit", Vector3(0.92, 0.38, 1.25), Vector3(0, 0.58, -1.75), glass_material)
    for side in [-1.0, 1.0]:
        _add_box(plane_root, "Engine", Vector3(0.72, 0.62, 1.35), Vector3(side * 2.35, -0.35, 0.08), body_material)
        _add_box(plane_root, "EngineIntake", Vector3(0.48, 0.48, 0.08), Vector3(side * 2.35, -0.35, -0.63), glass_material)

func _build_parachute() -> void:
    parachute_root = Node3D.new()
    parachute_root.name = "DescendingSupplyCrate"
    add_child(parachute_root)

    var canopy := MeshInstance3D.new()
    var canopy_mesh := SphereMesh.new()
    canopy_mesh.radius = 2.0
    canopy_mesh.height = 1.25
    canopy_mesh.radial_segments = 18
    canopy_mesh.rings = 8
    canopy.mesh = canopy_mesh
    canopy.scale = Vector3(1.0, 0.72, 1.0)
    canopy.position.y = 4.1
    canopy.material_override = _material(Color("#f59d38"), 0.28)
    parachute_root.add_child(canopy)

    var line_material := _material(Color("#dce8ec"), 0.0)
    for x_sign in [-1.0, 1.0]:
        for z_sign in [-1.0, 1.0]:
            var line := MeshInstance3D.new()
            var line_mesh := CylinderMesh.new()
            line_mesh.top_radius = 0.025
            line_mesh.bottom_radius = 0.025
            line_mesh.height = 3.7
            line.mesh = line_mesh
            line.position = Vector3(x_sign * 0.32, 2.15, z_sign * 0.32)
            line.rotation.z = -x_sign * 0.07
            line.rotation.x = z_sign * 0.07
            line.material_override = line_material
            parachute_root.add_child(line)

    var crate := MeshInstance3D.new()
    var crate_mesh := BoxMesh.new()
    crate_mesh.size = Vector3(1.2, 0.82, 1.0)
    crate.mesh = crate_mesh
    crate.position.y = 0.0
    crate.material_override = _material(Color("#d77e2b"), 0.2)
    parachute_root.add_child(crate)

    var crate_band := MeshInstance3D.new()
    var band_mesh := BoxMesh.new()
    band_mesh.size = Vector3(1.24, 0.12, 1.04)
    crate_band.mesh = band_mesh
    crate_band.position.y = 0.08
    crate_band.material_override = _material(Color("#f7c66b"), 0.18)
    parachute_root.add_child(crate_band)

func _add_box(parent: Node3D, node_name: String, dimensions: Vector3, at: Vector3, material: Material) -> void:
    var part := MeshInstance3D.new()
    part.name = node_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    part.mesh = mesh
    part.position = at
    part.material_override = material
    parent.add_child(part)

func _material(color: Color, glow: float = 0.0) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    if glow > 0.0:
        material.emission_enabled = true
        material.emission = color * glow
    return material
