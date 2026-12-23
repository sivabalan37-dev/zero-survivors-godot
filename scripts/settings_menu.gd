extends PanelContainer
class_name ZeroSurvivorsSettingsMenu

signal settings_changed(values: Dictionary)

const SAVE_PATH := "user://zero_survivors_settings.cfg"
var controls: Dictionary = {}
var values := {
    "general_sensitivity": 1.0,
    "red_dot_sensitivity": 1.0,
    "scope_2x_sensitivity": 1.0,
    "scope_4x_sensitivity": 1.0,
    "sniper_sensitivity": 1.0,
    "free_look_sensitivity": 1.0,
    "graphics_preset": 1,
    "fps_limit": 60,
    "shadows": false,
    "effects": 1
}

func _ready() -> void:
    _load_values()
    name = "GameSettings"
    anchors_preset = Control.PRESET_CENTER
    custom_minimum_size = Vector2(440, 560)
    offset_left = -220
    offset_top = -280
    offset_right = 220
    offset_bottom = 280
    z_index = 40
    var outer := VBoxContainer.new()
    outer.add_theme_constant_override("separation", 8)
    add_child(outer)
    var header := HBoxContainer.new()
    outer.add_child(header)
    var title := Label.new()
    title.text = "GAME SETTINGS"
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.add_theme_font_size_override("font_size", 22)
    header.add_child(title)
    var close := Button.new()
    close.text = "CLOSE"
    close.pressed.connect(func(): visible = false)
    header.add_child(close)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    outer.add_child(scroll)
    var content := VBoxContainer.new()
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content.add_theme_constant_override("separation", 7)
    scroll.add_child(content)
    _section(content, "SENSITIVITY")
    _add_slider(content, "general_sensitivity", "General / Camera", 0.2, 3.0, 0.05)
    _add_slider(content, "red_dot_sensitivity", "Red Dot", 0.2, 3.0, 0.05)
    _add_slider(content, "scope_2x_sensitivity", "2× Scope", 0.2, 3.0, 0.05)
    _add_slider(content, "scope_4x_sensitivity", "4× Scope", 0.2, 3.0, 0.05)
    _add_slider(content, "sniper_sensitivity", "Sniper Scope", 0.2, 3.0, 0.05)
    _add_slider(content, "free_look_sensitivity", "Free Look", 0.2, 3.0, 0.05)
    _section(content, "GRAPHICS")
    _add_option(content, "graphics_preset", "Graphics Quality", ["Smooth", "Middle", "Higher", "Extreme"])
    _add_option(content, "fps_limit", "Frame Rate", ["30 FPS", "45 FPS", "60 FPS", "90 FPS", "120 FPS", "144 FPS", "165 FPS", "180 FPS", "240 FPS", "Uncapped"])
    _add_check(content, "shadows", "Dynamic shadows (higher GPU load)")
    _add_option(content, "effects", "Effects Quality", ["Low", "Medium", "High"])
    var note := Label.new()
    var refresh_hz := DisplayServer.screen_get_refresh_rate()
    var refresh_note := "Display refresh: %.0f Hz" % refresh_hz if refresh_hz > 0.0 else "Display refresh: unavailable"
    note.text = "Scope sensitivity values save now; scope-specific aiming activates when those scope controls are added. " + refresh_note + ". FPS options are caps only; the display, V-Sync, device load and thermal state determine actual frame rate. Uncapped removes the engine FPS cap."
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    note.add_theme_font_size_override("font_size", 11)
    content.add_child(note)
    var reset := Button.new()
    reset.text = "RESET ALL SETTINGS"
    reset.pressed.connect(_reset)
    outer.add_child(reset)
    visible = false
    _emit_values()

func _section(parent: VBoxContainer, text_value: String) -> void:
    var label := Label.new()
    label.text = text_value
    label.add_theme_font_size_override("font_size", 16)
    parent.add_child(label)
    var line := HSeparator.new()
    parent.add_child(line)

func _add_slider(parent: VBoxContainer, key: String, label_text: String, minimum: float, maximum: float, step: float) -> void:
    var row := VBoxContainer.new()
    parent.add_child(row)
    var label := Label.new()
    label.text = "%s  •  %.2f" % [label_text, float(values[key])]
    row.add_child(label)
    var slider := HSlider.new()
    slider.min_value = minimum
    slider.max_value = maximum
    slider.step = step
    slider.value = float(values[key])
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.value_changed.connect(func(v: float):
        values[key] = v
        label.text = "%s  •  %.2f" % [label_text, v]
        _save_values()
    )
    row.add_child(slider)
    controls[key] = slider

func _add_option(parent: VBoxContainer, key: String, label_text: String, options: Array) -> void:
    var row := HBoxContainer.new()
    parent.add_child(row)
    var label := Label.new()
    label.text = label_text
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(label)
    var picker := OptionButton.new()
    for option in options:
        picker.add_item(str(option))
    var selected := int(values[key])
    if key == "fps_limit":
        var fps_options: Array[int] = [30, 45, 60, 90, 120, 144, 165, 180, 240, 0]
        selected = fps_options.find(selected)
        if selected < 0:
            selected = 2
    picker.select(clampi(selected, 0, options.size() - 1))
    picker.item_selected.connect(func(index: int):
        if key == "fps_limit":
            values[key] = [30, 45, 60, 90, 120, 144, 165, 180, 240, 0][index]
        else:
            values[key] = index
        _save_values()
    )
    row.add_child(picker)
    controls[key] = picker

func _add_check(parent: VBoxContainer, key: String, label_text: String) -> void:
    var check := CheckBox.new()
    check.text = label_text
    check.button_pressed = bool(values[key])
    check.toggled.connect(func(enabled: bool):
        values[key] = enabled
        _save_values()
    )
    parent.add_child(check)
    controls[key] = check

func _save_values() -> void:
    var config := ConfigFile.new()
    for key in values:
        config.set_value("settings", key, values[key])
    config.save(SAVE_PATH)
    _emit_values()

func _load_values() -> void:
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) == OK:
        for key in values:
            values[key] = config.get_value("settings", key, values[key])

func _reset() -> void:
    values = {
        "general_sensitivity": 1.0,
        "red_dot_sensitivity": 1.0,
        "scope_2x_sensitivity": 1.0,
        "scope_4x_sensitivity": 1.0,
        "sniper_sensitivity": 1.0,
        "free_look_sensitivity": 1.0,
        "graphics_preset": 1,
        "fps_limit": 60,
        "shadows": false,
        "effects": 1
    }
    for key in controls:
        var control: Control = controls[key]
        if control is Range:
            control.value = float(values[key])
        elif control is OptionButton:
            var index := int(values[key])
            if key == "fps_limit":
                index = 2
            control.select(index)
        elif control is CheckBox:
            control.button_pressed = bool(values[key])
    _save_values()

func _emit_values() -> void:
    settings_changed.emit(values.duplicate(true))
