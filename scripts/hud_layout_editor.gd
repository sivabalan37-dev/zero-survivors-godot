extends Node
class_name ZeroSurvivorsHudLayoutEditor

const SAVE_PATH := "user://zero_survivors_hud.cfg"

var layer: CanvasLayer
var targets: Array[Control] = []
var edit_button: Button
var reset_button: Button
var editing := false
var dragged: Control
var drag_offset := Vector2.ZERO

func setup(hud_layer: CanvasLayer, controls: Array[Control]) -> void:
    layer = hud_layer
    targets = controls.filter(func(c): return is_instance_valid(c))
    _load_layout()
    edit_button = Button.new()
    edit_button.name = "EditHudButton"
    edit_button.text = "EDIT HUD"
    edit_button.position = Vector2(420, 12)
    edit_button.size = Vector2(104, 40)
    edit_button.z_index = 100
    edit_button.pressed.connect(_toggle_edit)
    layer.add_child(edit_button)

    reset_button = Button.new()
    reset_button.name = "ResetHudButton"
    reset_button.text = "RESET HUD"
    reset_button.position = Vector2(420, 56)
    reset_button.size = Vector2(104, 36)
    reset_button.z_index = 100
    reset_button.visible = false
    reset_button.pressed.connect(_reset_layout)
    layer.add_child(reset_button)

func _toggle_edit() -> void:
    editing = not editing
    dragged = null
    edit_button.text = "SAVE HUD" if editing else "EDIT HUD"
    reset_button.visible = editing
    for control in targets:
        if is_instance_valid(control):
            control.modulate = Color(0.72, 0.9, 1.0, 1.0) if editing else Color.WHITE
    if not editing:
        _save_layout()

func _input(event: InputEvent) -> void:
    if not editing:
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            _begin_drag(event.position)
        else:
            dragged = null
    elif event is InputEventScreenDrag:
        _move_drag(event.position)
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            _begin_drag(event.position)
        else:
            dragged = null
    elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        _move_drag(event.position)

func _begin_drag(point: Vector2) -> void:
    for i in range(targets.size() - 1, -1, -1):
        var control := targets[i]
        if is_instance_valid(control) and control.visible and control.get_global_rect().has_point(point):
            dragged = control
            drag_offset = point - control.global_position
            get_viewport().set_input_as_handled()
            return

func _move_drag(point: Vector2) -> void:
    if not is_instance_valid(dragged):
        return
    var viewport_size := get_viewport().get_visible_rect().size
    var new_pos := point - drag_offset
    new_pos.x = clampf(new_pos.x, 0.0, maxf(0.0, viewport_size.x - dragged.size.x))
    new_pos.y = clampf(new_pos.y, 0.0, maxf(0.0, viewport_size.y - dragged.size.y))
    dragged.anchor_left = 0.0
    dragged.anchor_top = 0.0
    dragged.anchor_right = 0.0
    dragged.anchor_bottom = 0.0
    dragged.position = new_pos
    get_viewport().set_input_as_handled()

func _save_layout() -> void:
    var config := ConfigFile.new()
    var viewport_size := get_viewport().get_visible_rect().size
    for control in targets:
        if is_instance_valid(control):
            config.set_value("hud", control.name, {
                "x": control.position.x / maxf(viewport_size.x, 1.0),
                "y": control.position.y / maxf(viewport_size.y, 1.0)
            })
    config.save(SAVE_PATH)

func _load_layout() -> void:
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) != OK:
        return
    var viewport_size := get_viewport().get_visible_rect().size
    for control in targets:
        if not is_instance_valid(control):
            continue
        var saved: Dictionary = config.get_value("hud", control.name, {})
        if saved.is_empty():
            continue
        control.anchor_left = 0.0
        control.anchor_top = 0.0
        control.anchor_right = 0.0
        control.anchor_bottom = 0.0
        control.position = Vector2(
            clampf(float(saved.get("x", 0.0)) * viewport_size.x, 0.0, maxf(0.0, viewport_size.x - control.size.x)),
            clampf(float(saved.get("y", 0.0)) * viewport_size.y, 0.0, maxf(0.0, viewport_size.y - control.size.y))
        )

func _reset_layout() -> void:
    var config := ConfigFile.new()
    config.load(SAVE_PATH)
    config.clear()
    config.save(SAVE_PATH)
    get_tree().reload_current_scene()
