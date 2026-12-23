extends Node3D

const PLAYER_SCRIPT := preload("res://scripts/player_controller.gd")

var player: CharacterBody3D
var status_label: Label
var timer_label: Label
var elapsed := 0.0
var match_length := 600.0
var storm_radius := 95.0
var storm_visual: MeshInstance3D
var hud_layer: CanvasLayer

func _ready() -> void:
    _build_world()
    _build_player()
    _build_hud()
    _build_touch_controls()
    _set_status("TRAINING ZONE • Prototype build")

func _process(delta: float) -> void:
    elapsed += delta
    var remaining := maxf(0.0, match_length - elapsed)
    timer_label.text = "SIMULATION  %02d:%02d" % [int(remaining) / 60, int(remaining) % 60]
    if elapsed > 30.0:
        storm_radius = maxf(18.0, storm_radius - delta * 0.45)
        if storm_visual:
            storm_visual.scale = Vector3(storm_radius / 95.0, 1.0, storm_radius / 95.0)

func _build_world() -> void:
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(220, 220)
    ground.mesh = plane
    var ground_mat := StandardMaterial3D.new()
    ground_mat.albedo_color = Color(0.12, 0.22, 0.19)
    ground_mat.roughness = 1.0
    ground.material_override = ground_mat
    add_child(ground)

    var world_env := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.55, 0.67, 0.72)
    env.ambient_light_energy = 0.7
    world_env.environment = env
    add_child(world_env)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -28, 0)
    sun.light_energy = 1.15
    add_child(sun)

    for i in range(24):
        var x := randf_range(-85, 85)
        var z := randf_range(-85, 85)
        if Vector2(x, z).length() < 16:
            continue
        var block := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(randf_range(3, 8), randf_range(2, 7), randf_range(3, 8))
        block.mesh = mesh
        block.position = Vector3(x, mesh.size.y / 2.0, z)
        var mat := StandardMaterial3D.new()
        mat.albedo_color = [Color(0.23, 0.31, 0.29), Color(0.34, 0.32, 0.24), Color(0.18, 0.29, 0.34)][i % 3]
        block.material_override = mat
        add_child(block)

    var storm := MeshInstance3D.new()
    var ring := CylinderMesh.new()
    ring.top_radius = 95
    ring.bottom_radius = 95
    ring.height = 0.12
    storm.mesh = ring
    storm.position.y = 0.08
    var storm_mat := StandardMaterial3D.new()
    storm_mat.albedo_color = Color(0.18, 0.65, 0.9, 0.16)
    storm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    storm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    storm.material_override = storm_mat
    storm_visual = storm
    add_child(storm)

func _build_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.set_script(PLAYER_SCRIPT)
    player.position = Vector3(0, 1.2, 0)
    add_child(player)

func _build_hud() -> void:
    hud_layer = CanvasLayer.new()
    add_child(hud_layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(18, 16)
    panel.custom_minimum_size = Vector2(330, 76)
    hud_layer.add_child(panel)
    var column := VBoxContainer.new()
    panel.add_child(column)
    status_label = Label.new()
    status_label.text = "ZERO SURVIVORS"
    status_label.add_theme_font_size_override("font_size", 20)
    column.add_child(status_label)
    timer_label = Label.new()
    timer_label.text = "SIMULATION  10:00"
    column.add_child(timer_label)

    var hint := Label.new()
    hint.text = "MOVE: WASD / ARROWS  •  LOOK: DRAG SCREEN"
    hint.position = Vector2(18, 104)
    hint.add_theme_font_size_override("font_size", 15)
    hud_layer.add_child(hint)

func _build_touch_controls() -> void:
    var layer := hud_layer
    var directions := [
        ["UP", Vector2(92, -76), "move_forward"],
        ["DOWN", Vector2(92, 76), "move_back"],
        ["LEFT", Vector2(16, 0), "move_left"],
        ["RIGHT", Vector2(168, 0), "move_right"]
    ]
    var base := Vector2(100, 570)
    for entry in directions:
        var button := Button.new()
        button.text = entry[0]
        button.position = base + entry[1]
        button.size = Vector2(68, 58)
        button.button_down.connect(_set_action.bind(entry[2], true))
        button.button_up.connect(_set_action.bind(entry[2], false))
        layer.add_child(button)

    var jump := Button.new()
    jump.text = "JUMP"
    jump.position = Vector2(1090, 570)
    jump.size = Vector2(110, 62)
    jump.button_down.connect(_set_action.bind("jump", true))
    jump.button_up.connect(_set_action.bind("jump", false))
    layer.add_child(jump)

func _set_action(action: String, pressed: bool) -> void:
    if InputMap.has_action(action):
        if pressed:
            Input.action_press(action)
        else:
            Input.action_release(action)

func _set_status(value: String) -> void:
    status_label.text = value
