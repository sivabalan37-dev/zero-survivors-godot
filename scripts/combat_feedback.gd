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
