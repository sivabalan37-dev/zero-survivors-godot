extends Node3D
class_name ZeroSurvivorsAirdropFlyover
## Original low-poly aircraft and parachute presentation driven by server snapshots.

var airdrop_id := ""
var plane_root: Node3D
var parachute_root: Node3D
var engine_audio: AudioStreamPlayer3D
var wind_audio: AudioStreamPlayer3D
var propeller_left: Node3D
var propeller_right: Node3D
var canopy: MeshInstance3D
var plane_target := Vector3.ZERO
var parachute_target := Vector3.ZERO
var plane_has_position := false
var parachute_has_position := false
var visual_clock := 0.0
var canopy_open_time := -1.0

func _ready() -> void:
    _build_aircraft()
    _build_parachute()
    _build_audio()
    set_process(true)
    update_from_server({})

func _process(delta: float) -> void:
    visual_clock += delta
    if plane_root.visible:
        plane_root.position = plane_root.position.lerp(plane_target, 1.0 - exp(-4.0 * delta))
        plane_root.rotation.z = sin(visual_clock * 0.9) * 0.025
        plane_root.rotation.x = sin(visual_clock * 0.55) * 0.012
        if is_instance_valid(propeller_left):
            propeller_left.rotation.z += delta * 34.0
        if is_instance_valid(propeller_right):
            propeller_right.rotation.z -= delta * 34.0
        if is_instance_valid(engine_audio):
            engine_audio.pitch_scale = 0.985 + sin(visual_clock * 1.7) * 0.018
    if parachute_root.visible:
        parachute_root.position = parachute_root.position.lerp(parachute_target, 1.0 - exp(-3.0 * delta))
        parachute_root.rotation.z = sin(visual_clock * 1.45) * 0.045
        parachute_root.rotation.x = cos(visual_clock * 1.1) * 0.028
        if is_instance_valid(canopy):
            var canopy_scale := 1.0
            if canopy_open_time >= 0.0:
                canopy_scale = minf(1.0, (visual_clock - canopy_open_time) / 0.65)
            canopy.scale = Vector3(1.0, 0.72, 1.0) * canopy_scale
        if is_instance_valid(wind_audio):
            wind_audio.pitch_scale = 0.97 + sin(visual_clock * 1.3) * 0.035

func update_from_server(state: Dictionary) -> void:
    airdrop_id = str(state.get("airdropId", airdrop_id))
    var aircraft_active := bool(state.get("aircraftActive", false))
    if aircraft_active:
        var plane_data: Dictionary = state.get("aircraftPosition", {}) if state.get("aircraftPosition", {}) is Dictionary else {}
        plane_target = Vector3(
            float(plane_data.get("x", 0.0)),
            float(plane_data.get("y", 32.0)),
            float(plane_data.get("z", 0.0))
        )
        plane_root.rotation.y = float(state.get("aircraftRotationY", -PI * 0.5))
        if not plane_has_position:
            plane_root.position = plane_target
            plane_has_position = true
        plane_root.visible = true
        _set_audio(engine_audio, true)
    else:
        plane_root.visible = false
        _set_audio(engine_audio, false)

    var parachute_active := bool(state.get("parachuteActive", false))
    if parachute_active:
        var crate_data: Dictionary = state.get("parachutePosition", {}) if state.get("parachutePosition", {}) is Dictionary else {}
        parachute_target = Vector3(
            float(crate_data.get("x", 0.0)),
            float(crate_data.get("y", 30.0)),
            float(crate_data.get("z", 0.0))
        )
        if not parachute_has_position:
            parachute_root.position = parachute_target
            parachute_has_position = true
            canopy_open_time = visual_clock
        parachute_root.visible = true
        _set_audio(wind_audio, true)
    else:
        parachute_root.visible = false
        _set_audio(wind_audio, false)

func _set_audio(player: AudioStreamPlayer3D, enabled: bool) -> void:
    if not is_instance_valid(player):
        return
    if enabled and not player.playing:
        player.play()
    elif not enabled and player.playing:
        player.stop()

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
        var propeller := Node3D.new()
        propeller.position = Vector3(side * 2.35, -0.35, -0.68)
        plane_root.add_child(propeller)
        _add_box(propeller, "PropellerBladeA", Vector3(0.12, 1.6, 0.10), Vector3.ZERO, glass_material)
        var second_blade := MeshInstance3D.new()
        second_blade.name = "PropellerBladeB"
        var second_blade_mesh := BoxMesh.new()
        second_blade_mesh.size = Vector3(0.12, 1.6, 0.10)
        second_blade.mesh = second_blade_mesh
        second_blade.rotation.z = PI * 0.5
        second_blade.material_override = glass_material
        propeller.add_child(second_blade)
        if side < 0.0:
            propeller_left = propeller
        else:
            propeller_right = propeller
        _add_smoke_trail(Vector3(side * 2.35, -0.35, 0.72))

func _add_smoke_trail(at: Vector3) -> void:
    var smoke := GPUParticles3D.new()
    smoke.name = "EngineSmokeTrail"
    smoke.position = at
    smoke.amount = 10
    smoke.lifetime = 1.35
    smoke.preprocess = 0.5
    smoke.explosiveness = 0.0
    smoke.randomness = 0.28
    smoke.emitting = true
    smoke.visibility_aabb = AABB(Vector3(-3, -3, -5), Vector3(6, 6, 10))
    var process_material := ParticleProcessMaterial.new()
    process_material.direction = Vector3(0, 0, 1)
    process_material.spread = 18.0
    process_material.initial_velocity_min = 0.7
    process_material.initial_velocity_max = 1.6
    process_material.gravity = Vector3(0, 0.25, 0)
    process_material.scale_min = 0.07
    process_material.scale_max = 0.15
    process_material.color = Color(0.72, 0.78, 0.82, 0.48)
    smoke.process_material = process_material
    var puff := SphereMesh.new()
    puff.radius = 0.16
    puff.height = 0.32
    smoke.draw_pass_1 = puff
    plane_root.add_child(smoke)

func _build_parachute() -> void:
    parachute_root = Node3D.new()
    parachute_root.name = "DescendingSupplyCrate"
    add_child(parachute_root)

    canopy = MeshInstance3D.new()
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

func _build_audio() -> void:
    engine_audio = AudioStreamPlayer3D.new()
    engine_audio.name = "AircraftEngineAudio"
    engine_audio.volume_db = -18.0
    engine_audio.max_distance = 145.0
    engine_audio.unit_size = 24.0
    engine_audio.stream = _make_looping_tone(84.0, 1.0, true)
    plane_root.add_child(engine_audio)

    wind_audio = AudioStreamPlayer3D.new()
    wind_audio.name = "ParachuteWindAudio"
    wind_audio.volume_db = -22.0
    wind_audio.max_distance = 90.0
    wind_audio.unit_size = 18.0
    wind_audio.stream = _make_looping_tone(110.0, 2.0, false)
    parachute_root.add_child(wind_audio)

func _make_looping_tone(base_frequency: float, duration: float, engine: bool) -> AudioStreamWAV:
    var sample_rate := 22050
    var count := int(sample_rate * duration)
    var bytes := PackedByteArray()
    bytes.resize(count * 2)
    for index in range(count):
        var time := float(index) / float(sample_rate)
        var value := 0.0
        if engine:
            var rumble := sin(TAU * base_frequency * time) * 0.54
            var harmonic := sin(TAU * base_frequency * 2.0 * time) * 0.22
            var rattle := sin(TAU * 251.0 * time) * 0.10
            var pulse := 0.82 + 0.18 * sin(TAU * 3.0 * time)
            value = (rumble + harmonic + rattle) * pulse * 0.24
        else:
            var low_wind := sin(TAU * 83.0 * time) * 0.20
            var mid_wind := sin(TAU * 91.0 * time) * 0.16
            var high_wind := sin(TAU * 167.0 * time) * 0.08
            var gust := 0.76 + 0.24 * sin(TAU * 0.5 * time)
            value = (low_wind + mid_wind + high_wind) * gust * 0.26
        bytes.encode_s16(index * 2, int(clampf(value, -1.0, 1.0) * 32767.0))
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = bytes
    stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
    stream.loop_begin = 0
    stream.loop_end = count
    return stream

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

func _exit_tree() -> void:
    _set_audio(engine_audio, false)
    _set_audio(wind_audio, false)
