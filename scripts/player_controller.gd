extends CharacterBody3D

const SPEED := 7.0
const JUMP_VELOCITY := 5.2
const LOOK_SENSITIVITY := 0.004

var yaw := 0.0
var pitch := -0.18
var camera_pivot: Node3D
var camera: Camera3D

func _ready() -> void:
    _ensure_actions()
    var body_mesh := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.42
    capsule.height = 1.8
    body_mesh.mesh = capsule
    body_mesh.position.y = 0.9
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.92, 0.72, 0.28)
    body_mesh.material_override = material
    add_child(body_mesh)

    var collider := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.42
    shape.height = 1.8
    collider.shape = shape
    collider.position.y = 0.9
    add_child(collider)

    camera_pivot = Node3D.new()
    camera_pivot.position.y = 1.45
    add_child(camera_pivot)
    camera = Camera3D.new()
    camera.position = Vector3(0, 2.2, 6.5)
    camera.look_at(Vector3(0, 1.0, 0), Vector3.UP)
    camera_pivot.add_child(camera)
    camera.current = true

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= 9.8 * delta
    if Input.is_action_just_pressed("jump") and is_on_floor():
        velocity.y = JUMP_VELOCITY

    var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var direction := (global_transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    if direction:
        velocity.x = direction.x * SPEED
        velocity.z = direction.z * SPEED
    else:
        velocity.x = move_toward(velocity.x, 0.0, SPEED * 5.0 * delta)
        velocity.z = move_toward(velocity.z, 0.0, SPEED * 5.0 * delta)
    move_and_slide()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
        _look(event.relative)
    elif event is InputEventScreenDrag:
        if event.position.x > get_viewport().size.x * 0.42:
            _look(event.relative)

func _look(relative: Vector2) -> void:
    yaw -= relative.x * LOOK_SENSITIVITY
    pitch = clampf(pitch - relative.y * LOOK_SENSITIVITY, -0.85, 0.45)
    rotation.y = yaw
    camera_pivot.rotation.x = pitch

func _ensure_actions() -> void:
    var actions := {
        "move_forward": KEY_W,
        "move_back": KEY_S,
        "move_left": KEY_A,
        "move_right": KEY_D,
        "jump": KEY_SPACE
    }
    for action in actions:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
            var event := InputEventKey.new()
            event.physical_keycode = actions[action]
            InputMap.action_add_event(action, event)
    _add_arrow_key("move_forward", KEY_UP)
    _add_arrow_key("move_back", KEY_DOWN)
    _add_arrow_key("move_left", KEY_LEFT)
    _add_arrow_key("move_right", KEY_RIGHT)

func _add_arrow_key(action: String, keycode: Key) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = keycode
    InputMap.action_add_event(action, event)
