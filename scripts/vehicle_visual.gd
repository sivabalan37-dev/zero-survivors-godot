extends Node3D
class_name ZeroSurvivorsVehicleVisual
## Lightweight original Trail Rover and Sand Buggy with local presentation effects.

var vehicle_id := ""
var vehicle_type := "trail_rover"
var vehicle_speed := 0.0
var vehicle_steer := 0.0
var vehicle_health := 300.0
var vehicle_max_health := 300.0
var vehicle_destroyed := false
var seat_label: Label3D
var health_label: Label3D
var body_shape: CollisionShape3D
var body_visual: Node3D
var wheel_rigs: Array[Dictionary] = []
var engine_audio: AudioStreamPlayer3D
var horn_audio: AudioStreamPlayer3D
var left_headlight: SpotLight3D
var right_headlight: SpotLight3D
var brake_light_material: StandardMaterial3D
var reverse_light_material: StandardMaterial3D
var previous_speed := 0.0
var visual_clock := 0.0
var visual_update_elapsed := 0.0
var label_lod_elapsed := 0.0
var suspension_phase := 0.0
var body_base_y := 0.0

func _ready() -> void:
    set_process(true)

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
    vehicle_steer = float(details.get("steer", 0.0))
    vehicle_health = float(details.get("health", 300.0))
    vehicle_max_health = maxf(1.0, float(details.get("maxHealth", 300.0)))
    vehicle_destroyed = bool(details.get("destroyed", vehicle_health <= 0.0))
    var headlights_on := bool(details.get("headlights", false))
    if is_instance_valid(left_headlight):
        left_headlight.visible = headlights_on and not vehicle_destroyed
    if is_instance_valid(right_headlight):
        right_headlight.visible = headlights_on and not vehicle_destroyed
    var braking := bool(details.get("brakeLights", false))
    if is_instance_valid(brake_light_material):
        brake_light_material.emission = Color("#ff2418") * (2.8 if braking else 0.12)
    var reversing := bool(details.get("reverseLights", false))
    if is_instance_valid(reverse_light_material):
        reverse_light_material.emission = Color("#e8f3ff") * (1.8 if reversing else 0.08)
    if is_instance_valid(seat_label):
        var driver := "DRIVER" if not str(details.get("driverRef", "")).is_empty() else "DRIVER OPEN"
        var passenger := "PASSENGER" if not str(details.get("passengerRef", "")).is_empty() else "SEAT OPEN"
        seat_label.text = "%s  •  %s" % [driver, passenger]
    if is_instance_valid(health_label):
        health_label.text = "WRECKED" if vehicle_destroyed else "VEHICLE  %d / %d" % [roundi(vehicle_health), roundi(vehicle_max_health)]
        health_label.modulate = Color("#ff765e") if vehicle_health <= vehicle_max_health * 0.33 else Color("#d9e8d4")
    if is_instance_valid(engine_audio):
        var occupied := not str(details.get("driverRef", "")).is_empty() or not str(details.get("passengerRef", "")).is_empty()
        if occupied and not vehicle_destroyed:
            if not engine_audio.playing:
                engine_audio.play()
        elif engine_audio.playing:
            engine_audio.stop()

func _process(delta: float) -> void:
    visual_update_elapsed += delta
    if visual_update_elapsed < (1.0 / 30.0):
        return
    delta = visual_update_elapsed
    visual_update_elapsed = 0.0
    visual_clock += delta
    label_lod_elapsed += delta
    if label_lod_elapsed >= 0.25:
        label_lod_elapsed = 0.0
        var active_camera := get_viewport().get_camera_3d()
        var show_labels := true
        if is_instance_valid(active_camera):
            show_labels = global_position.distance_to(active_camera.global_position) < 48.0
        if is_instance_valid(seat_label):
            seat_label.visible = show_labels
        if is_instance_valid(health_label):
            health_label.visible = show_labels
    var speed_ratio := clampf(absf(vehicle_speed) / 12.0, 0.0, 1.0)
    var ride_amount := 0.008 + speed_ratio * 0.035
    var ride_rate := 7.0 + speed_ratio * 7.0
    var bounce := sin(visual_clock * ride_rate + suspension_phase) * ride_amount
    if is_instance_valid(body_visual):
        body_visual.position.y = body_base_y + bounce
        body_visual.rotation.z = sin(visual_clock * ride_rate * 0.5) * speed_ratio * 0.018
        body_visual.rotation.x = cos(visual_clock * ride_rate * 0.62) * speed_ratio * 0.012
    var wheel_spin := vehicle_speed * delta / 0.54
    for rig in wheel_rigs:
        var pivot: Node3D = rig.get("pivot")
        if not is_instance_valid(pivot):
            continue
        pivot.rotation.x += wheel_spin
        var is_front := bool(rig.get("front", false))
        pivot.rotation.y = lerpf(pivot.rotation.y, vehicle_steer * 0.34 if is_front else 0.0, 1.0 - exp(-12.0 * delta))
        pivot.position.y = 0.52 + sin(visual_clock * ride_rate + float(rig.get("phase", 0.0))) * ride_amount * 0.75
    if is_instance_valid(engine_audio) and engine_audio.playing:
        engine_audio.pitch_scale = 0.82 + speed_ratio * 0.58
        engine_audio.volume_db = -24.0 + speed_ratio * 3.0

func _build_vehicle() -> void:
    var rover := vehicle_type == "trail_rover"
    var primary := _material(Color("#556b43") if rover else Color("#bd7335"), 0.04)
    var trim := _material(Color("#28343a"), 0.0)
    var glass := _material(Color("#66c7d8"), 0.16)
    var light := _material(Color("#f6d48a"), 0.34)
    brake_light_material = _material(Color("#ff2418"), 0.12)
    reverse_light_material = _material(Color("#e8f3ff"), 0.08)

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

    body_visual = Node3D.new()
    body_visual.name = "SuspendedBody"
    add_child(body_visual)
    body_base_y = 0.0

    _add_box("LowerChassis", Vector3(2.75, 0.38, 4.0) if rover else Vector3(2.4, 0.32, 3.5), Vector3(0, 0.62, 0), trim)
    _add_box("FrontHood", Vector3(2.35, 0.62, 1.15), Vector3(0, 1.02, -1.34), primary)
    _add_box("RearDeck", Vector3(2.25, 0.48, 0.98), Vector3(0, 0.95, 1.35), primary)
    _add_box("FrontGrille", Vector3(1.0, 0.38, 0.08), Vector3(0, 0.82, -1.94), trim)
    _add_box("LeftHeadlight", Vector3(0.38, 0.24, 0.10), Vector3(-0.88, 1.04, -1.94), light)
    _add_box("RightHeadlight", Vector3(0.38, 0.24, 0.10), Vector3(0.88, 1.04, -1.94), light)
    _add_box("LeftBrakeLight", Vector3(0.34, 0.22, 0.10), Vector3(-0.88, 0.98, 1.96), brake_light_material)
    _add_box("RightBrakeLight", Vector3(0.34, 0.22, 0.10), Vector3(0.88, 0.98, 1.96), brake_light_material)
    _add_box("LeftReverseLight", Vector3(0.20, 0.16, 0.10), Vector3(-0.48, 0.98, 1.97), reverse_light_material)
    _add_box("RightReverseLight", Vector3(0.20, 0.16, 0.10), Vector3(0.48, 0.98, 1.97), reverse_light_material)
    left_headlight = _make_headlight("LeftHeadlightBeam", Vector3(-0.88, 1.05, -1.98))
    right_headlight = _make_headlight("RightHeadlightBeam", Vector3(0.88, 1.05, -1.98))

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

    var wheel_index := 0
    for x in [-1.28, 1.28]:
        for z in [-1.45, 1.45]:
            var pivot := Node3D.new()
            pivot.name = "WheelRig_%d" % wheel_index
            pivot.position = Vector3(x, 0.52, z)
            add_child(pivot)

            var wheel := MeshInstance3D.new()
            wheel.name = "OffroadWheel"
            var wheel_mesh := CylinderMesh.new()
            wheel_mesh.top_radius = 0.54
            wheel_mesh.bottom_radius = 0.54
            wheel_mesh.height = 0.34
            wheel_mesh.radial_segments = 12
            wheel.mesh = wheel_mesh
            wheel.rotation.z = PI * 0.5
            wheel.material_override = trim
            pivot.add_child(wheel)

            var hub := MeshInstance3D.new()
            var hub_mesh := CylinderMesh.new()
            hub_mesh.top_radius = 0.20
            hub_mesh.bottom_radius = 0.20
            hub_mesh.height = 0.36
            hub.mesh = hub_mesh
            hub.rotation.z = PI * 0.5
            hub.material_override = light
            pivot.add_child(hub)
            wheel_rigs.append({"pivot": pivot, "front": z < 0.0, "phase": float(wheel_index) * 0.8})
            wheel_index += 1

    seat_label = Label3D.new()
    seat_label.name = "SeatStatus"
    seat_label.position.y = 2.65
    seat_label.font_size = 20
    seat_label.outline_size = 5
    seat_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    seat_label.text = "DRIVER OPEN  •  SEAT OPEN"
    add_child(seat_label)

    health_label = Label3D.new()
    health_label.name = "VehicleHealth"
    health_label.position.y = 3.05
    health_label.font_size = 18
    health_label.outline_size = 5
    health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    add_child(health_label)

    engine_audio = AudioStreamPlayer3D.new()
    engine_audio.name = "VehicleEngineAudio"
    engine_audio.volume_db = -24.0
    engine_audio.max_distance = 65.0
    engine_audio.unit_size = 10.0
    engine_audio.stream = _make_engine_loop()
    add_child(engine_audio)
    horn_audio = AudioStreamPlayer3D.new()
    horn_audio.name = "VehicleHornAudio"
    horn_audio.volume_db = -5.0
    horn_audio.max_distance = 55.0
    horn_audio.stream = _make_horn_tone()
    add_child(horn_audio)

func _make_headlight(node_name: String, at: Vector3) -> SpotLight3D:
    var lamp := SpotLight3D.new()
    lamp.name = node_name
    lamp.position = at
    lamp.rotation.x = deg_to_rad(-7.0)
    lamp.light_energy = 2.0
    lamp.spot_range = 22.0
    lamp.spot_angle = 34.0
    lamp.shadow_enabled = false
    lamp.visible = false
    add_child(lamp)
    return lamp

func play_horn() -> void:
    if is_instance_valid(horn_audio):
        horn_audio.play()

func _make_horn_tone() -> AudioStreamWAV:
    var sample_rate := 22050
    var duration := 0.48
    var count := int(sample_rate * duration)
    var bytes := PackedByteArray()
    bytes.resize(count * 2)
    for i in range(count):
        var t := float(i) / float(sample_rate)
        var envelope := minf(1.0, t * 18.0) * (1.0 - t / duration)
        var wave := sin(TAU * 440.0 * t) * 0.58 + sin(TAU * 554.0 * t) * 0.42
        var sample := int(clampf(wave * envelope * 12000.0, -32768.0, 32767.0))
        bytes[i * 2] = sample & 0xff
        bytes[i * 2 + 1] = (sample >> 8) & 0xff
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = bytes
    return stream

func _add_box(node_name: String, dimensions: Vector3, at: Vector3, material: Material) -> void:
    var part := MeshInstance3D.new()
    part.name = node_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    part.mesh = mesh
    part.position = at
    part.material_override = material
    body_visual.add_child(part)

func _material(color: Color, glow: float) -> StandardMaterial3D:
    var result := StandardMaterial3D.new()
    result.albedo_color = color
    if glow > 0.0:
        result.emission_enabled = true
        result.emission = color * glow
    return result

func _make_engine_loop() -> AudioStreamWAV:
    var sample_rate := 22050
    var count := sample_rate
    var bytes := PackedByteArray()
    bytes.resize(count * 2)
    for index in range(count):
        var time := float(index) / float(sample_rate)
        var rumble := sin(TAU * 68.0 * time) * 0.52
        var harmonic := sin(TAU * 136.0 * time) * 0.22
        var engine_pulse := sin(TAU * 4.0 * time) * 0.08
        var sample := (rumble + harmonic + engine_pulse) * (0.82 + 0.18 * sin(TAU * 2.0 * time)) * 0.22
        bytes.encode_s16(index * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = bytes
    stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
    stream.loop_begin = 0
    stream.loop_end = count
    return stream

func _exit_tree() -> void:
    if is_instance_valid(engine_audio) and engine_audio.playing:
        engine_audio.stop()
