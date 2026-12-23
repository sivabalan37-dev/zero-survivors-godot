extends Node3D
class_name ZeroSurvivorsVehicleVisual
## Lightweight, original low-poly Veyra off-road vehicle.

var vehicle_id := ""
var vehicle_type := "trail_rover"
var vehicle_speed := 0.0
var seat_label: Label3D
var body_shape: CollisionShape3D

func configure(details: Dictionary) -> void:
    vehicle_id = str(details.get("vehicleId", ""))
    vehicle_type = str(details.get("vehicleType", "trail_rover"))
    var position_data: Dictionary = details.get("position", {}) if details.get("position", {}) is Dictionary else {}
    position = Vector3(
        float(position_data.get("x", 0.0)),
        float(position_data.get("y", 1.0)),
        float(position_data.get("z", 0.0))
    )
    rotation.y = float(details.get("rotationY", 0.0))
    vehicle_speed = float(details.get("speed", 0.0))
    _build_vehicle()
    update_from_server(details)

func update_from_server(details: Dictionary) -> void:
    var position_data: Dictionary = details.get("position", {}) if details.get("position", {}) is Dictionary else {}
    var target := Vector3(
        float(position_data.get("x", position.x)),
        float(position_data.get("y", position.y)),
        float(position_data.get("z", position.z))
    )
    position = position.lerp(target, 0.72)
    rotation.y = lerp_angle(rotation.y, float(details.get("rotationY", rotation.y)), 0.72)
    vehicle_speed = float(details.get("speed", 0.0))
    if is_instance_valid(seat_label):
        var driver := "DRIVER" if not str(details.get("driverRef", "")).is_empty() else "DRIVER OPEN"
        var passenger := "PASSENGER" if not str(details.get("passengerRef", "")).is_empty() else "SEAT OPEN"
        seat_label.text = "%s  •  %s" % [driver, passenger]

func _build_vehicle() -> void:
    var rover := vehicle_type == "trail_rover"
    var primary := _material(Color("#556b43") if rover else Color("#bd7335"), 0.04)
    var trim := _material(Color("#28343a"), 0.0)
    var glass := _material(Color("#66c7d8"), 0.16)
    var light := _material(Color("#f6d48a"), 0.34)
    var chassis := StaticBody3D.new()
    chassis.name = "VehicleCollision"
    var shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = Vector3(3.0, 1.55, 4.3) if rover else Vector3(2.65, 1.35, 3.7)
    shape.shape = box
    shape.position.y = 0.95
    chassis.add_child(shape)
    body_shape = shape
    add_child(chassis)

    _add_box("LowerChassis", Vector3(2.75, 0.38, 4.0) if rover else Vector3(2.4, 0.32, 3.5), Vector3(0, 0.62, 0), trim)
    _add_box("FrontHood", Vector3(2.35, 0.62, 1.15), Vector3(0, 1.02, -1.34), primary)
    _add_box("RearDeck", Vector3(2.25, 0.48, 0.98), Vector3(0, 0.95, 1.35), primary)
    _add_box("FrontGrille", Vector3(1.0, 0.38, 0.08), Vector3(0, 0.82, -1.94), trim)
    _add_box("LeftHeadlight", Vector3(0.38, 0.24, 0.10), Vector3(-0.88, 1.04, -1.94), light)
    _add_box("RightHeadlight", Vector3(0.38, 0.24, 0.10), Vector3(0.88, 1.04, -1.94), light)

    if rover:
        _add_box("Cabin", Vector3(2.0, 1.0, 1.85), Vector3(0, 1.48, 0.05), primary)
        _add_box("Roof", Vector3(2.3, 0.18, 2.0), Vector3(0, 2.08, 0.05), trim)
        _add_box("Windshield", Vector3(1.75, 0.62, 0.07), Vector3(0, 1.62, -0.92), glass)
        _add_box("RearWindow", Vector3(1.55, 0.52, 0.07), Vector3(0, 1.63, 1.02), glass)
        _add_box("LeftWindow", Vector3(0.07, 0.53, 1.4), Vector3(-1.02, 1.65, 0.05), glass)
        _add_box("RightWindow", Vector3(0.07, 0.53, 1.4), Vector3(1.02, 1.65, 0.05), glass)
    else:
        _add_box("BuggyNoseBar", Vector3(2.25, 0.16, 0.18), Vector3(0, 1.43, -0.92), trim)
        _add_box("RollBarFront", Vector3(0.15, 1.45, 0.15), Vector3(-0.92, 1.47, -0.18), trim)
        _add_box("RollBarRear", Vector3(0.15, 1.45, 0.15), Vector3(0.92, 1.47, 0.45), trim)
        _add_box("RollBarTop", Vector3(2.0, 0.15, 0.15), Vector3(0, 2.16, 0.12), trim)
        _add_box("RollBarSideLeft", Vector3(0.13, 0.13, 1.0), Vector3(-0.92, 2.02, 0.12), trim)
        _add_box("RollBarSideRight", Vector3(0.13, 0.13, 1.0), Vector3(0.92, 2.02, 0.12), trim)
        _add_box("SeatBack", Vector3(1.55, 0.58, 0.18), Vector3(0, 1.14, 0.15), trim)

    for x in [-1.28, 1.28]:
        for z in [-1.45, 1.45]:
            var wheel := MeshInstance3D.new()
            wheel.name = "OffroadWheel"
            var wheel_mesh := CylinderMesh.new()
            wheel_mesh.top_radius = 0.54
            wheel_mesh.bottom_radius = 0.54
            wheel_mesh.height = 0.34
            wheel_mesh.radial_segments = 12
            wheel.mesh = wheel_mesh
            wheel.position = Vector3(x, 0.52, z)
            wheel.rotation.z = PI * 0.5
            wheel.material_override = trim
            add_child(wheel)
            var hub := MeshInstance3D.new()
            var hub_mesh := CylinderMesh.new()
            hub_mesh.top_radius = 0.20
            hub_mesh.bottom_radius = 0.20
            hub_mesh.height = 0.36
            hub.mesh = hub_mesh
            hub.position = wheel.position
            hub.rotation.z = PI * 0.5
            hub.material_override = light
            add_child(hub)

    seat_label = Label3D.new()
    seat_label.name = "SeatStatus"
    seat_label.position.y = 2.65
    seat_label.font_size = 24
    seat_label.outline_size = 5
    seat_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    seat_label.text = "DRIVER OPEN  •  SEAT OPEN"
    add_child(seat_label)

func _add_box(node_name: String, dimensions: Vector3, at: Vector3, material: Material) -> void:
    var part := MeshInstance3D.new()
    part.name = node_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    part.mesh = mesh
    part.position = at
    part.material_override = material
    add_child(part)

func _material(color: Color, glow: float) -> StandardMaterial3D:
    var result := StandardMaterial3D.new()
    result.albedo_color = color
    if glow > 0.0:
        result.emission_enabled = true
        result.emission = color * glow
    return result
