extends CharacterBody3D

const INVENTORY_SCRIPT := preload("res://scripts/inventory.gd")
const HERO_VISUAL_SCRIPT := preload("res://scripts/hero_visual.gd")
const PET_VISUAL_SCRIPT := preload("res://scripts/pet_companion_visual.gd")
var inventory: Node
var pet_visual: Node3D
var collection_preview_active := false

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
var multiplayer_backend: Node
var network_mode_enabled := false
var network_send_elapsed := 0.0
var network_jump_pending := false
var authoritative_health := 200
var authoritative_max_health := 200
var authoritative_mp := 0.0
var authoritative_max_mp := 200.0
var network_eliminated := false
var selected_character: Dictionary = {}
var skill_cooldown_remaining := 0.0
var skill_effect_remaining := 0.0
var skill_speed_multiplier := 1.0
var skill_jump_multiplier := 1.0
var skill_shield_points := 0.0
var skill_stealth_active := false
var passive_speed_multiplier := 1.0
var passive_cooldown_multiplier := 1.0
var passive_effect_multiplier := 1.0
var body_collider: CollisionShape3D
var player_body_material: StandardMaterial3D
var hero_visual: ZeroSurvivorsHeroVisual
var has_server_position := false
var server_target_position := Vector3.ZERO
var server_target_yaw := 0.0
var spectator_target: Node3D
var vehicle_id := ""
var vehicle_seat := ""
var vehicle_mode_enabled := false
var sensitivity_multiplier := 1.0

func _ready() -> void:
    _ensure_actions()
    inventory = INVENTORY_SCRIPT.new()
    inventory.name = "Inventory"
    add_child(inventory)
    var body_mesh := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    body_mesh.name = "HeroCore"
    capsule.radius = 0.34
    capsule.height = 1.05
    body_mesh.mesh = capsule
    body_mesh.position.y = 1.0
    player_body_material = StandardMaterial3D.new()
    player_body_material.albedo_color = Color(0.92, 0.72, 0.28)
    body_mesh.material_override = player_body_material
    body_mesh.visible = false
    add_child(body_mesh)

    hero_visual = HERO_VISUAL_SCRIPT.new()
    hero_visual.name = "HeroVisual"
    add_child(hero_visual)
    hero_visual.build("kael_vanguard")

    pet_visual = PET_VISUAL_SCRIPT.new()
    pet_visual.name = "CosmeticPet"
    add_child(pet_visual)
    pet_visual.build("")

    body_collider = CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.42
    shape.height = 1.8
    body_collider.shape = shape
    body_collider.position.y = 0.9
    add_child(body_collider)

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
    if skill_cooldown_remaining > 0.0:
        skill_cooldown_remaining = maxf(0.0, skill_cooldown_remaining - delta)
    if skill_effect_remaining > 0.0:
        skill_effect_remaining = maxf(0.0, skill_effect_remaining - delta)
        if skill_effect_remaining <= 0.0:
            skill_speed_multiplier = 1.0
            skill_jump_multiplier = 1.0
            skill_stealth_active = false
    if network_mode_enabled:
        _network_physics(delta)
        return
    if not is_on_floor():
        velocity.y -= gravity * delta
    if Input.is_action_just_pressed("jump") and is_on_floor():
        velocity.y = jump_velocity * skill_jump_multiplier

    var keyboard_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var input_dir := keyboard_dir
    if touch_move.length() > 0.08:
        input_dir = touch_move
    var move_basis := Basis(Vector3.UP, yaw)
    var direction := (move_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    if direction.length_squared() > 0.001:
        velocity.x = direction.x * move_speed * passive_speed_multiplier * skill_speed_multiplier
        velocity.z = direction.z * move_speed * passive_speed_multiplier * skill_speed_multiplier
    else:
        velocity.x = move_toward(velocity.x, 0.0, move_speed * 5.0 * delta)
        velocity.z = move_toward(velocity.z, 0.0, move_speed * 5.0 * delta)
    move_and_slide()

func _process(delta: float) -> void:
    if is_instance_valid(hero_visual):
        hero_visual.animate(delta, Vector2(velocity.x, velocity.z).length(), velocity.y)
        if collection_preview_active and not network_mode_enabled:
            hero_visual.rotation.y = wrapf(hero_visual.rotation.y + delta * 0.32, -PI, PI)
    if network_mode_enabled and has_server_position:
        global_position = global_position.lerp(server_target_position, 1.0 - exp(-18.0 * delta))
        rotation.y = server_target_yaw
    if is_instance_valid(player_body_material):
        player_body_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if skill_stealth_active else BaseMaterial3D.TRANSPARENCY_DISABLED
        player_body_material.albedo_color = Color(0.92, 0.72, 0.28, 0.3) if skill_stealth_active else Color(0.92, 0.72, 0.28, 1.0)
    if is_instance_valid(camera_pivot):
        var follow_position := global_position
        if network_eliminated and is_instance_valid(spectator_target) and spectator_target.visible:
            follow_position = spectator_target.global_position
            camera_pivot.global_rotation.y = lerp_angle(
                camera_pivot.global_rotation.y,
                spectator_target.global_rotation.y,
                1.0 - exp(-camera_follow_speed * delta)
            )
        var target := follow_position + Vector3.UP * 1.45
        camera_pivot.global_position = camera_pivot.global_position.lerp(target, 1.0 - exp(-camera_follow_speed * delta))

func set_authoritative_equipment(equipment: Dictionary) -> void:
    if is_instance_valid(hero_visual):
        hero_visual.set_equipment(equipment)

func play_mastery_skill_visual(effect_id: String) -> void:
    if is_instance_valid(hero_visual):
        hero_visual.play_mastery_skill_visual(effect_id)

func play_visual_action(action_name: String, duration: float = 0.35) -> void:
    if is_instance_valid(hero_visual):
        hero_visual.play_action(action_name, duration)

func play_royale_emote(emote_id: String) -> void:
    if not network_mode_enabled or network_eliminated or vehicle_mode_enabled:
        return
    if is_instance_valid(hero_visual):
        hero_visual.play_emote(emote_id)

func play_weapon_visual_action(weapon_id: String) -> void:
    if is_instance_valid(hero_visual):
        hero_visual.play_weapon_action(weapon_id)

func set_server_character_id(character_id: String) -> void:
    # The ID comes from the authenticated match welcome packet, not local UI state.
    var safe_id := character_id if character_id in ["kael_vanguard", "nyra_flux", "orion_spark"] else "kael_vanguard"
    if is_instance_valid(hero_visual):
        hero_visual.build(safe_id)

func set_server_pet_id(pet_id: String) -> void:
    # Only the authenticated match welcome packet supplies this cosmetic ID.
    if is_instance_valid(pet_visual):
        pet_visual.build(pet_id)

func set_collection_preview_active(active: bool) -> void:
    collection_preview_active = active and not network_mode_enabled
    if not collection_preview_active and is_instance_valid(hero_visual):
        hero_visual.rotation.y = 0.0

func set_selected_character(character: Dictionary) -> void:
    selected_character = character.duplicate(true)
    if is_instance_valid(hero_visual):
        hero_visual.build(str(selected_character.get("id", "kael_vanguard")))
    var passive_type := str(selected_character.get("passive_type", ""))
    var passive_value := float(selected_character.get("passive_value", 1.0))
    passive_speed_multiplier = passive_value if passive_type == "speed" else 1.0
    passive_cooldown_multiplier = clampf(passive_value, 0.75, 1.0) if passive_type == "cooldown" else 1.0
    passive_effect_multiplier = passive_value if passive_type in ["heal", "mp", "shield", "scan", "duration"] else 1.0

func activate_character_skill() -> Dictionary:
    if selected_character.is_empty():
        return {"ok": false, "message": "Choose a character first."}
    if network_mode_enabled:
        return {"ok": false, "message": "Character skills are local training prototypes; online skill authority is not connected."}
    if skill_cooldown_remaining > 0.0:
        return {"ok": false, "message": "Skill ready in %.1f s." % skill_cooldown_remaining}

    var skill_type := str(selected_character.get("skill_type", ""))
    var duration := float(selected_character.get("duration", 0.0))
    var value := float(selected_character.get("value", 0.0))
    var cooldown := float(selected_character.get("cooldown", 30.0)) * passive_cooldown_multiplier
    var message := str(selected_character.get("skill", "Skill")) + " activated!"

    match skill_type:
        "speed":
            skill_speed_multiplier = value
            skill_effect_remaining = duration
        "jump":
            skill_jump_multiplier = value
            skill_effect_remaining = duration
        "dash":
            var forward := -global_transform.basis.z
            velocity.x = forward.x * value
            velocity.z = forward.z * value
            velocity.y = 1.5
        "heal":
            authoritative_health = mini(authoritative_max_health, authoritative_health + int(value * passive_effect_multiplier))
            message += " +%d HP (training only)" % int(value * passive_effect_multiplier)
        "mp":
            authoritative_mp = minf(authoritative_max_mp, authoritative_mp + value * passive_effect_multiplier)
            message += " +%.0f MP (training only)" % (value * passive_effect_multiplier)
        "shield":
            skill_shield_points = minf(100.0, skill_shield_points + value * passive_effect_multiplier)
            skill_effect_remaining = duration
            message += " Shield +%.0f" % skill_shield_points
        "stealth":
            skill_stealth_active = true
            skill_effect_remaining = duration
        "scan":
            var revealed := 0
            for bot in get_tree().get_nodes_in_group("training_bot"):
                if not is_instance_valid(bot):
                    continue
                if global_position.distance_to(bot.global_position) <= value * passive_effect_multiplier and bot.has_method("reveal_for_scan"):
                    bot.reveal_for_scan(duration)
                    revealed += 1
            message += " Revealed %d nearby training bots" % revealed
        "team_speed":
            skill_speed_multiplier = value
            skill_effect_remaining = duration
            message += " (local player only)"
        "balanced":
            skill_speed_multiplier = value
            skill_jump_multiplier = value
            skill_effect_remaining = duration
        _:
            return {"ok": false, "message": "This skill is not configured."}

    skill_cooldown_remaining = cooldown
    return {"ok": true, "message": message, "cooldown": cooldown, "duration": duration}

func get_character_skill_status() -> Dictionary:
    return {
        "character": str(selected_character.get("name", "No character")),
        "skill": str(selected_character.get("skill", "Choose a character")),
        "cooldown": skill_cooldown_remaining,
        "duration": skill_effect_remaining,
        "shield": skill_shield_points,
        "stealth": skill_stealth_active
    }

func configure_multiplayer_backend(value: Node) -> void:
    multiplayer_backend = value

func enter_network_match(player_info: Dictionary) -> void:
    network_mode_enabled = true
    spectator_target = null
    if is_instance_valid(camera_pivot):
        camera_pivot.rotation.y = yaw
    var position_data: Dictionary = player_info.get("position", {}) if player_info.get("position", {}) is Dictionary else {}
    var server_position := Vector3(
        float(position_data.get("x", global_position.x)),
        float(position_data.get("y", global_position.y)),
        float(position_data.get("z", global_position.z))
    )
    apply_authoritative_transform(server_position, float(player_info.get("rotationY", yaw)))
    global_position = server_position
    apply_authoritative_status(
        int(player_info.get("health", 200)),
        int(player_info.get("maxHealth", 200)),
        float(player_info.get("mp", 0.0)),
        float(player_info.get("maxMp", 200.0)),
        bool(player_info.get("eliminated", false))
    )

func apply_authoritative_status(health: int, max_health: int, mp: float, max_mp: float, eliminated: bool) -> void:
    authoritative_max_health = maxi(1, max_health)
    authoritative_health = clampi(health, 0, authoritative_max_health)
    authoritative_max_mp = maxf(0.0, max_mp)
    authoritative_mp = clampf(mp, 0.0, authoritative_max_mp)
    var was_eliminated := network_eliminated
    network_eliminated = eliminated
    visible = true
    if is_instance_valid(body_collider):
        body_collider.disabled = eliminated or vehicle_mode_enabled
    if eliminated:
        velocity = Vector3.ZERO
        touch_move = Vector2.ZERO
        network_jump_pending = false
        if not was_eliminated and is_instance_valid(hero_visual):
            hero_visual.play_elimination()
    elif is_instance_valid(hero_visual):
        hero_visual.visible = not vehicle_mode_enabled

func set_spectator_target(target: Node3D) -> void:
    spectator_target = target
    if network_eliminated and is_instance_valid(target) and is_instance_valid(camera_pivot):
        camera_pivot.global_rotation.y = target.global_rotation.y

func exit_network_match() -> void:
    network_mode_enabled = false
    network_eliminated = false
    has_server_position = false
    spectator_target = null
    network_send_elapsed = 0.0
    network_jump_pending = false
    vehicle_id = ""
    vehicle_seat = ""
    vehicle_mode_enabled = false
    touch_move = Vector2.ZERO
    velocity = Vector3.ZERO
    apply_authoritative_status(200, 200, 0.0, 200.0, false)
    global_position = Vector3(0.0, 1.2, 18.0)
    if is_instance_valid(hero_visual):
        hero_visual.visible = true
    if is_instance_valid(body_collider):
        body_collider.disabled = false

func apply_authoritative_transform(server_position: Vector3, server_yaw: float) -> void:
    server_target_position = server_position
    server_target_yaw = server_yaw
    has_server_position = true
    if not network_mode_enabled:
        global_position = server_position

func _network_physics(delta: float) -> void:
    velocity = Vector3.ZERO
    if network_eliminated:
        return
    if not is_instance_valid(multiplayer_backend) or not multiplayer_backend.is_match_connected():
        return

    var keyboard_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var input_dir := keyboard_dir
    if touch_move.length() > 0.08:
        input_dir = touch_move
    if vehicle_mode_enabled:
        network_send_elapsed += delta
        if network_send_elapsed >= 0.1:
            network_send_elapsed = 0.0
            if vehicle_seat == "driver":
                multiplayer_backend.send_vehicle_input(input_dir.x, -input_dir.y)
        network_jump_pending = false
        return
    var move_basis := Basis(Vector3.UP, yaw)
    var direction := (move_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    if Input.is_action_just_pressed("jump"):
        network_jump_pending = true
    network_send_elapsed += delta
    if network_send_elapsed >= 0.05:
        network_send_elapsed = 0.0
        multiplayer_backend.send_movement_input(Vector2(direction.x, direction.z), yaw, network_jump_pending)
        network_jump_pending = false

func set_vehicle_occupancy(next_vehicle_id: String, next_seat: String) -> void:
    if vehicle_id == next_vehicle_id and vehicle_seat == next_seat:
        return
    vehicle_id = next_vehicle_id
    vehicle_seat = next_seat
    vehicle_mode_enabled = not vehicle_id.is_empty()
    network_jump_pending = false
    touch_move = Vector2.ZERO
    velocity = Vector3.ZERO
    if is_instance_valid(hero_visual):
        hero_visual.visible = not vehicle_mode_enabled and not network_eliminated
    if is_instance_valid(body_collider):
        body_collider.disabled = network_eliminated or vehicle_mode_enabled
    if is_instance_valid(camera):
        camera.position = Vector3(0, 3.2, 9.0) if vehicle_mode_enabled else Vector3(0, 2.2, camera_distance)

func set_sensitivity_multiplier(value: float) -> void:
    sensitivity_multiplier = clampf(value, 0.2, 3.0)

func set_touch_move(value: Vector2) -> void:
    touch_move = value.limit_length(1.0)

func collect_pickup(item_id: String, amount: int) -> bool:
    # Local training pickups must never mutate inventory during online matches.
    if network_mode_enabled:
        return false
    if not is_instance_valid(inventory):
        return false
    return inventory.add_item(item_id, amount) > 0

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
        _look(event.relative)
    elif event is InputEventScreenDrag and event.position.x > get_viewport().get_visible_rect().size.x * 0.42:
        _look(event.relative)

func _look(relative: Vector2) -> void:
    var applied_sensitivity := look_sensitivity * sensitivity_multiplier
    yaw -= relative.x * applied_sensitivity
    pitch = clampf(pitch - relative.y * applied_sensitivity, -0.85, 0.45)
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
