extends CharacterBody3D

const INVENTORY_SCRIPT := preload("res://scripts/inventory.gd")
var inventory: Node

@export var move_speed := 7.0
@export var jump_velocity := 5.2
@export_range(0.001, 0.02, 0.001) var look_sensitivity := 0.004
@export_range(4.0, 12.0, 0.5) var camera_distance := 6.5
@export_range(4.0, 20.0, 0.5) var camera_follow_speed := 12.0

var yaw := 0.0
var pitch := -0.18
var camera_pivot: Node3D
var camera: Camera3D
var touch_move := Vector2.ZERO
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _ready() -> void:
    _ensure_actions()
    inventory = INVENTORY_SCRIPT.new()
    inventory.name = "Inventory"
    add_child(inventory)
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
    camera_pivot.name = "CameraRig"
    camera_pivot.top_level = true
    get_tree().current_scene.add_child(camera_pivot)
    camera_pivot.global_position = global_position + Vector3.UP * 1.45

    camera = Camera3D.new()
    camera.position = Vector3(0, 2.2, camera_distance)
    camera.look_at(Vector3(0, 1.0, 0), Vector3.UP)
    camera_pivot.add_child(camera)
    camera.current = true

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta
    if Input.is_action_just_pressed("jump") and is_on_floor():
        velocity.y = jump_velocity

    var keyboard_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var input_dir := keyboard_dir
    if touch_move.length() > 0.08:
        input_dir = touch_move
    var move_basis := Basis(Vector3.UP, yaw)
    var direction := (move_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    if direction.length_squared() > 0.001:
        velocity.x = direction.x * move_speed
        velocity.z = direction.z * move_speed
    else:
        velocity.x = move_toward(velocity.x, 0.0, move_speed * 5.0 * delta)
        velocity.z = move_toward(velocity.z, 0.0, move_speed * 5.0 * delta)
    move_and_slide()

func _process(delta: float) -> void:
    if is_instance_valid(camera_pivot):
        var target := global_position + Vector3.UP * 1.45
        camera_pivot.global_position = camera_pivot.global_position.lerp(target, 1.0 - exp(-camera_follow_speed * delta))

func set_touch_move(value: Vector2) -> void:
    touch_move = value.limit_length(1.0)

func collect_pickup(item_id: String, amount: int) -> bool:
    if not is_instance_valid(inventory):
        return false
    return inventory.add_item(item_id, amount) > 0

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
        _look(event.relative)
    elif event is InputEventScreenDrag and event.position.x > get_viewport().get_visible_rect().size.x * 0.42:
        _look(event.relative)

func _look(relative: Vector2) -> void:
    yaw -= relative.x * look_sensitivity
    pitch = clampf(pitch - relative.y * look_sensitivity, -0.85, 0.45)
    rotation.y = yaw
    camera_pivot.rotation.x = pitch
    camera_pivot.rotation.y = yaw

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
        if InputMap.action_get_events(action).is_empty():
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
    if not InputMap.action_has_event(action, event):
        InputMap.action_add_event(action, event)
