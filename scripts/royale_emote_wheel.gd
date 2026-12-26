extends Control
## Animated, touch-friendly four-slot Royale emote selector.
signal slot_selected(slot: int)

const SLOT_NAMES := {
    "royale_lucky_wave": "LUCKY WAVE",
    "royale_diamond_salute": "DIAMOND SALUTE"
}

var backdrop: ColorRect
var wheel_panel: PanelContainer
var center_label: Label
var slot_buttons: Array[Button] = []
var slot_emotes: Dictionary = {}

func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    z_index = 100
    _build_wheel()
    visible = false

func _build_wheel() -> void:
    backdrop = ColorRect.new()
    backdrop.color = Color(0.015, 0.025, 0.045, 0.0)
    backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
    backdrop.gui_input.connect(_on_backdrop_input)
    add_child(backdrop)

    wheel_panel = PanelContainer.new()
    wheel_panel.anchor_left = 0.5
    wheel_panel.anchor_top = 0.5
    wheel_panel.anchor_right = 0.5
    wheel_panel.anchor_bottom = 0.5
    wheel_panel.offset_left = -170
    wheel_panel.offset_top = -160
    wheel_panel.offset_right = 170
    wheel_panel.offset_bottom = 160
    wheel_panel.pivot_offset = Vector2(170, 160)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color("#0B1727")
    panel_style.border_color = Color("#4E91C9")
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(22)
    panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
    panel_style.shadow_size = 18
    wheel_panel.add_theme_stylebox_override("panel", panel_style)
    add_child(wheel_panel)

    var canvas := Control.new()
    canvas.custom_minimum_size = Vector2(330, 300)
    wheel_panel.add_child(canvas)

    var heading := Label.new()
    heading.text = "EMOTE WHEEL"
    heading.position = Vector2(12, 8)
    heading.size = Vector2(210, 30)
    heading.add_theme_font_size_override("font_size", 17)
    heading.add_theme_color_override("font_color", Color("#C9E5FF"))
    canvas.add_child(heading)

    var close_button := Button.new()
    close_button.text = "CLOSE"
    close_button.position = Vector2(250, 7)
    close_button.size = Vector2(68, 30)
    close_button.add_theme_font_size_override("font_size", 10)
    close_button.pressed.connect(close_wheel)
    canvas.add_child(close_button)

    var slot_positions := [
        Vector2(110, 48),
        Vector2(218, 126),
        Vector2(110, 204),
        Vector2(2, 126)
    ]
    for index in range(4):
        var slot_number := index + 1
        var slot_button := Button.new()
        slot_button.position = slot_positions[index]
        slot_button.size = Vector2(110, 68)
        slot_button.custom_minimum_size = Vector2(110, 68)
        slot_button.text = "SLOT %d\nEMPTY" % slot_number
        slot_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
        slot_button.add_theme_font_size_override("font_size", 11)
        slot_button.disabled = true
        slot_button.pressed.connect(_on_slot_pressed.bind(slot_number))
        var normal := StyleBoxFlat.new()
        normal.bg_color = Color("#142A40")
        normal.border_color = Color("#47769B")
        normal.set_border_width_all(1)
        normal.set_corner_radius_all(14)
        var hover := normal.duplicate() as StyleBoxFlat
        hover.bg_color = Color("#204668")
        hover.border_color = Color("#8EC7FF")
        var pressed := normal.duplicate() as StyleBoxFlat
        pressed.bg_color = Color("#28567A")
        slot_button.add_theme_stylebox_override("normal", normal)
        slot_button.add_theme_stylebox_override("hover", hover)
        slot_button.add_theme_stylebox_override("pressed", pressed)
        canvas.add_child(slot_button)
        slot_buttons.append(slot_button)

    center_label = Label.new()
    center_label.text = "ZERO\nSURVIVORS"
    center_label.position = Vector2(126, 128)
    center_label.size = Vector2(78, 58)
    center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    center_label.add_theme_font_size_override("font_size", 10)
    center_label.add_theme_color_override("font_color", Color("#8EC7FF"))
    canvas.add_child(center_label)

func set_loadout(slots: Array) -> void:
    slot_emotes.clear()
    for entry in slots:
        if not entry is Dictionary:
            continue
        var slot_number := int(entry.get("slot", 0))
        var emote_id := str(entry.get("emoteId", ""))
        if slot_number >= 1 and slot_number <= 4 and emote_id in SLOT_NAMES:
            slot_emotes[slot_number] = emote_id

    for index in range(slot_buttons.size()):
        var slot_number := index + 1
        var slot_button := slot_buttons[index]
        var emote_id := str(slot_emotes.get(slot_number, ""))
        var emote_name := str(SLOT_NAMES.get(emote_id, "EMPTY"))
        slot_button.text = "SLOT %d\n%s" % [slot_number, emote_name]
        slot_button.disabled = emote_id.is_empty()
        slot_button.modulate = Color.WHITE if not emote_id.is_empty() else Color(0.58, 0.65, 0.74, 0.72)

func open_wheel() -> void:
    set_loadout_from_current()
    visible = true
    backdrop.color = Color(0.015, 0.025, 0.045, 0.0)
    wheel_panel.scale = Vector2(0.84, 0.84)
    wheel_panel.modulate.a = 0.0
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(backdrop, "color:a", 0.78, 0.16)
    tween.tween_property(wheel_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tween.tween_property(wheel_panel, "modulate:a", 1.0, 0.16)
    for index in range(slot_buttons.size()):
        var slot_button := slot_buttons[index]
        slot_button.scale = Vector2(0.78, 0.78)
        tween.tween_property(slot_button, "scale", Vector2.ONE, 0.18).set_delay(0.025 * index).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func set_loadout_from_current() -> void:
    for index in range(slot_buttons.size()):
        var slot_number := index + 1
        var emote_id := str(slot_emotes.get(slot_number, ""))
        slot_buttons[index].text = "SLOT %d\n%s" % [slot_number, str(SLOT_NAMES.get(emote_id, "EMPTY"))]
        slot_buttons[index].disabled = emote_id.is_empty()

func close_wheel() -> void:
    if not visible:
        return
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(backdrop, "color:a", 0.0, 0.12)
    tween.tween_property(wheel_panel, "scale", Vector2(0.9, 0.9), 0.12)
    tween.tween_property(wheel_panel, "modulate:a", 0.0, 0.12)
    tween.chain().tween_callback(func(): visible = false)

func _on_slot_pressed(slot_number: int) -> void:
    if not slot_emotes.has(slot_number):
        return
    slot_selected.emit(slot_number)
    close_wheel()

func _on_backdrop_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed:
        close_wheel()
    elif event is InputEventScreenTouch and event.pressed:
        close_wheel()
