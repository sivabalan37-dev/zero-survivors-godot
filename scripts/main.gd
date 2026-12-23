extends Node3D

const PLAYER_SCRIPT := preload("res://scripts/player_controller.gd")
const JOYSTICK_SCRIPT := preload("res://scripts/virtual_joystick.gd")
const VEYRA_MAP_SCRIPT := preload("res://scripts/veyra_island.gd")

var player: CharacterBody3D
var status_label: Label
var timer_label: Label
var storm_label: Label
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
    _set_status("VEYRA ISLAND • PHASE 3")

func _process(delta: float) -> void:
    elapsed += delta
    var remaining := maxf(0.0, match_length - elapsed)
    timer_label.text = "SIMULATION  %02d:%02d" % [int(remaining) / 60, int(remaining) % 60]
    if elapsed > 30.0:
        storm_radius = maxf(18.0, storm_radius - delta * 0.45)
        if is_instance_valid(storm_visual):
            var scale_factor := storm_radius / 95.0
            storm_visual.scale = Vector3(scale_factor, 1.0, scale_factor)
        storm_label.text = "NULL STORM  •  CONTRACTING"
    else:
        storm_label.text = "NULL STORM  •  STABLE"

func _build_world() -> void:
    var island = VEYRA_MAP_SCRIPT.new()
    island.name = "VeyraIsland"
    add_child(island)

func _build_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.set_script(PLAYER_SCRIPT)
    player.position = Vector3(0, 1.2, 20)
    add_child(player)

func _build_hud() -> void:
    hud_layer = CanvasLayer.new()
    add_child(hud_layer)

    var panel := PanelContainer.new()
    panel.anchor_left = 0.02
    panel.anchor_top = 0.02
    panel.offset_right = 290
    panel.offset_bottom = 82
    hud_layer.add_child(panel)

    var column := VBoxContainer.new()
    panel.add_child(column)
    status_label = Label.new()
    status_label.text = "ZERO SURVIVORS"
    status_label.add_theme_font_size_override("font_size", 19)
    column.add_child(status_label)

    timer_label = Label.new()
    timer_label.text = "SIMULATION  10:00"
    column.add_child(timer_label)

    storm_label = Label.new()
    storm_label.text = "NULL STORM  •  STABLE"
    storm_label.add_theme_font_size_override("font_size", 14)
    column.add_child(storm_label)

    var hint := Label.new()
    hint.text = "RIGHT SIDE: DRAG TO LOOK"
    hint.anchor_left = 0.5
    hint.anchor_right = 0.5
    hint.anchor_top = 1.0
    hint.anchor_bottom = 1.0
    hint.offset_left = -105
    hint.offset_top = -36
    hint.offset_right = 105
    hint.offset_bottom = -12
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.add_theme_font_size_override("font_size", 13)
    hud_layer.add_child(hint)

func _build_touch_controls() -> void:
    var joystick = JOYSTICK_SCRIPT.new()
    joystick.name = "VirtualJoystick"
    joystick.anchor_left = 0.0
    joystick.anchor_top = 1.0
    joystick.anchor_right = 0.0
    joystick.anchor_bottom = 1.0
    joystick.offset_left = 22
    joystick.offset_top = -190
    joystick.offset_right = 190
    joystick.offset_bottom = -22
    hud_layer.add_child(joystick)
    joystick.vector_changed.connect(player.set_touch_move)

    var jump := Button.new()
    jump.text = "JUMP"
    jump.anchor_left = 1.0
    jump.anchor_top = 1.0
    jump.anchor_right = 1.0
    jump.anchor_bottom = 1.0
    jump.offset_left = -132
    jump.offset_top = -104
    jump.offset_right = -24
    jump.offset_bottom = -28
    jump.add_theme_font_size_override("font_size", 18)
    jump.button_down.connect(_set_action.bind("jump", true))
    jump.button_up.connect(_set_action.bind("jump", false))
    hud_layer.add_child(jump)

func _set_action(action: String, pressed: bool) -> void:
    if not InputMap.has_action(action):
        return
    if pressed:
        Input.action_press(action)
    else:
        Input.action_release(action)

func _set_status(value: String) -> void:
    status_label.text = value
