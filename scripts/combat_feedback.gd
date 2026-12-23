extends Node3D
class_name ZeroSurvivorsCombatFeedback

const WEAPON_COLORS := {
    "arc_tool": Color("#62eaff"),
    "pulse_carbine": Color("#70ffd2"),
    "nova_repeater": Color("#ffb85c")
}

var shot_audio: AudioStreamPlayer
var hit_audio: AudioStreamPlayer

func _ready() -> void:
    shot_audio = AudioStreamPlayer.new()
    shot_audio.name = "PulseShotAudio"
    shot_audio.volume_db = -15.0
    shot_audio.stream = _make_tone(520.0, 0.075, 0.28)
    add_child(shot_audio)
    hit_audio = AudioStreamPlayer.new()
    hit_audio.name = "ConfirmedHitAudio"
    hit_audio.volume_db = -11.0
    hit_audio.stream = _make_tone(980.0, 0.11, 0.32)
    add_child(hit_audio)

func play_shot(origin: Vector3, direction: Vector3, weapon_id: String) -> void:
    var forward := direction.normalized()
    if forward.length_squared() < 0.5:
        return
    var length := 13.0
    var beam := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.055, 0.055, length)
    beam.mesh = mesh
    var material := StandardMaterial3D.new()
    var tint: Color = WEAPON_COLORS.get(weapon_id, WEAPON_COLORS.arc_tool)
    material.albedo_color = tint
    material.emission_enabled = true
    material.emission = tint
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    beam.material_override = material
    add_child(beam)
    beam.global_position = origin + forward * (length * 0.5)
    beam.look_at(beam.global_position + forward, Vector3.UP)
    shot_audio.play()
    get_tree().create_timer(0.095).timeout.connect(beam.queue_free)

func play_confirmed_hit(at: Vector3) -> void:
    var burst := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 0.22
    mesh.height = 0.44
    burst.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#fff1a6")
    material.emission_enabled = true
    material.emission = Color("#ffcf5c")
    burst.material_override = material
    add_child(burst)
    burst.global_position = at
    hit_audio.play()
    get_tree().create_timer(0.16).timeout.connect(burst.queue_free)

func _make_tone(frequency: float, duration: float, amplitude: float) -> AudioStreamWAV:
    var sample_rate := 22050
    var count := int(sample_rate * duration)
    var bytes := PackedByteArray()
    bytes.resize(count * 2)
    for index in range(count):
        var time := float(index) / float(sample_rate)
        var envelope := 1.0 - float(index) / float(count)
        var sample := sin(TAU * frequency * time) * amplitude * envelope
        bytes.encode_s16(index * 2, int(sample * 32767.0))
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = bytes
    return stream

func play_energy_wall_deploy(at: Vector3, facing: float, wall_width: float) -> void:
    var ring := _make_energy_ring(0.48, Color("#59eaff"))
    add_child(ring)
    ring.global_position = at + Vector3.UP * 0.12
    ring.rotation = Vector3(0.0, facing, 0.0)
    var target_scale := Vector3(maxf(1.0, wall_width / 2.0), 1.0, 1.0)
    var tween := create_tween()
    tween.tween_property(ring, "scale", target_scale, 0.32).from(Vector3(0.12, 1.0, 0.12))
    get_tree().create_timer(0.36).timeout.connect(ring.queue_free)

    for side in [-1.0, 1.0]:
        var pillar := MeshInstance3D.new()
        var pillar_mesh := CylinderMesh.new()
        pillar_mesh.top_radius = 0.035
        pillar_mesh.bottom_radius = 0.11
        pillar_mesh.height = 2.8
        pillar.mesh = pillar_mesh
        pillar.material_override = _energy_material(Color("#65eaff"), 0.72)
        add_child(pillar)
        pillar.global_position = at + Vector3(side * wall_width * 0.46, 1.4, 0.0)
        pillar.rotation.y = facing
        var pillar_tween := create_tween()
        pillar_tween.tween_property(pillar, "scale", Vector3(1.0, 0.08, 1.0), 0.28).from(Vector3(0.35, 1.0, 0.35))
        get_tree().create_timer(0.32).timeout.connect(pillar.queue_free)

func play_energy_wall_impact(at: Vector3, destroyed: bool = false) -> void:
    var tint := Color("#ffcf72") if destroyed else Color("#7beeff")
    var flash := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.32 if destroyed else 0.2
    sphere.height = sphere.radius * 2.0
    flash.mesh = sphere
    flash.material_override = _energy_material(tint, 0.9)
    add_child(flash)
    flash.global_position = at
    var flash_tween := create_tween()
    flash_tween.tween_property(flash, "scale", Vector3.ONE * (2.2 if destroyed else 1.5), 0.22).from(Vector3.ONE * 0.25)
    get_tree().create_timer(0.25).timeout.connect(flash.queue_free)

    for ring_index in range(2 if destroyed else 1):
        var ring := _make_energy_ring(0.24 + float(ring_index) * 0.16, tint)
        add_child(ring)
        ring.global_position = at
        ring.rotation = Vector3(PI * 0.5, 0.0, 0.0)
        var ring_tween := create_tween()
        ring_tween.tween_property(ring, "scale", Vector3.ONE * (2.8 if destroyed else 1.8), 0.3).from(Vector3.ONE * 0.35)
        get_tree().create_timer(0.34).timeout.connect(ring.queue_free)

func _make_energy_ring(radius: float, tint: Color) -> MeshInstance3D:
    var ring := MeshInstance3D.new()
    var mesh := TorusMesh.new()
    mesh.inner_radius = radius
    mesh.outer_radius = radius + 0.045
    mesh.rings = 20
    mesh.ring_segments = 8
    ring.mesh = mesh
    ring.material_override = _energy_material(tint, 0.78)
    return ring

func _energy_material(tint: Color, alpha: float) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.albedo_color = Color(tint.r, tint.g, tint.b, alpha)
    material.emission_enabled = true
    material.emission = tint
    material.emission_energy_multiplier = 1.8
    return material
