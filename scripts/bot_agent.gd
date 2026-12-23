extends CharacterBody3D
## Non-combat roaming bot foundation. No targeting, weapons or damage behavior.
@export var move_speed := 2.2
@export var roam_radius := 12.0
@export var pause_min := 1.0
@export var pause_max := 3.0
var home_position := Vector3.ZERO
var destination := Vector3.ZERO
var pause_timer := 0.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var scan_reveal_remaining := 0.0
var bot_material: StandardMaterial3D

func _ready() -> void:
    add_to_group("training_bot")
    home_position = global_position
    _choose_destination()
    _build_placeholder()

func _process(delta: float) -> void:
    if scan_reveal_remaining > 0.0:
        scan_reveal_remaining = maxf(0.0, scan_reveal_remaining - delta)
    if is_instance_valid(bot_material):
        bot_material.emission_enabled = scan_reveal_remaining > 0.0
        bot_material.emission = Color(0.1, 0.85, 1.0) if scan_reveal_remaining > 0.0 else Color.BLACK

func reveal_for_scan(duration: float) -> void:
    scan_reveal_remaining = maxf(scan_reveal_remaining, clampf(duration, 0.5, 10.0))

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta
    if pause_timer > 0.0:
        pause_timer -= delta
        velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 2.0)
        velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 2.0)
    else:
        var offset := destination - global_position
        offset.y = 0.0
        if offset.length() < 1.2:
            pause_timer = randf_range(pause_min, pause_max)
            _choose_destination()
        elif offset.length_squared() > 0.01:
            var direction := offset.normalized()
            velocity.x = direction.x * move_speed
            velocity.z = direction.z * move_speed
            rotation.y = atan2(direction.x, direction.z)
    move_and_slide()
func _choose_destination() -> void:
    var angle := randf_range(0.0, TAU)
    var distance := randf_range(3.0, roam_radius)
    destination = home_position + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
func _build_placeholder() -> void:
    var visual := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.38
    capsule.height = 1.65
    visual.mesh = capsule
    visual.position.y = 0.82
    bot_material = StandardMaterial3D.new()
    bot_material.albedo_color = Color(0.35, 0.68, 0.78)
    visual.material_override = bot_material
    add_child(visual)
    var collider := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.38
    shape.height = 1.65
    collider.shape = shape
    collider.position.y = 0.82
    add_child(collider)
