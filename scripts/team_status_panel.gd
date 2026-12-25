extends Control
## Team roster status and a permission-safe voice UI foundation.
## Voice transport is intentionally inactive until a trusted voice service is integrated.
var panel: PanelContainer
var roster_box: VBoxContainer
var mic_button: Button
var mute_button: Button
var voice_status: Label
var muted := true
var microphone_permission_requested := false

func _ready() -> void:
    _build_ui()

func _build_ui() -> void:
    var toggle := Button.new()
    toggle.text = "TEAM / VOICE"
    toggle.anchor_left = 1.0
    toggle.anchor_right = 1.0
    toggle.anchor_top = 0.0
    toggle.anchor_bottom = 0.0
    toggle.offset_left = -154
    toggle.offset_right = -14
    toggle.offset_top = 76
    toggle.offset_bottom = 122
    toggle.z_index = 30
    toggle.pressed.connect(_toggle_panel)
    add_child(toggle)

    panel = PanelContainer.new()
    panel.anchor_left = 1.0
    panel.anchor_right = 1.0
    panel.anchor_top = 0.0
    panel.anchor_bottom = 0.0
    panel.offset_left = -300
    panel.offset_right = -14
    panel.offset_top = 130
    panel.offset_bottom = 390
    panel.z_index = 29
    panel.visible = false
    add_child(panel)

    var layout := VBoxContainer.new()
    panel.add_child(layout)
    var title := Label.new()
    title.text = "TEAM STATUS"
    title.add_theme_font_size_override("font_size", 16)
    layout.add_child(title)
    roster_box = VBoxContainer.new()
    layout.add_child(roster_box)

    var divider := HSeparator.new()
    layout.add_child(divider)
    var voice_title := Label.new()
    voice_title.text = "VOICE CONTROLS"
    voice_title.add_theme_font_size_override("font_size", 14)
    layout.add_child(voice_title)
    voice_status = Label.new()
    voice_status.text = "Voice service not connected • Mic is off"
    voice_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    layout.add_child(voice_status)

    mic_button = Button.new()
    mic_button.text = "REQUEST MICROPHONE PERMISSION"
    mic_button.pressed.connect(_request_microphone_permission)
    layout.add_child(mic_button)
    mute_button = Button.new()
    mute_button.text = "MIC MUTED"
    mute_button.disabled = false
    mute_button.pressed.connect(_toggle_mute)
    layout.add_child(mute_button)

func _toggle_panel() -> void:
    panel.visible = not panel.visible

func update_roster(roster: Array, local_player_ref: String) -> void:
    if not is_instance_valid(roster_box):
        return
    for child in roster_box.get_children():
        child.queue_free()
    var team_entries: Array[Dictionary] = []
    var local_team := -1
    for entry in roster:
        if not entry is Dictionary:
            continue
        if str(entry.get("playerRef", "")) == local_player_ref:
            local_team = int(entry.get("teamIndex", -1))
            break
    for entry in roster:
        if not entry is Dictionary or int(entry.get("teamIndex", -2)) != local_team or local_team < 1:
            continue
        team_entries.append(entry)
    team_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        return int(a.get("teamPosition", 0)) < int(b.get("teamPosition", 0))
    )
    if team_entries.is_empty():
        var empty := Label.new()
        empty.text = "Waiting for team roster..."
        roster_box.add_child(empty)
        return
    for entry in team_entries:
        var row := HBoxContainer.new()
        var name_label := Label.new()
        var is_local := str(entry.get("playerRef", "")) == local_player_ref
        name_label.text = ("YOU • " if is_local else "") + str(entry.get("playerRef", "TEAMMATE"))
        name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(name_label)
        var state := Label.new()
        if bool(entry.get("eliminated", false)):
            state.text = "ELIMINATED"
        elif not bool(entry.get("connected", false)):
            state.text = "DISCONNECTED"
        else:
            state.text = "HP %d" % int(entry.get("health", 0))
        row.add_child(state)
        roster_box.add_child(row)

func _request_microphone_permission() -> void:
    if OS.get_name() != "Android":
        voice_status.text = "Microphone permission can be requested on Android."
        return
    microphone_permission_requested = true
    var granted := OS.request_permissions()
    if granted:
        voice_status.text = "Android permissions granted. Voice transport is not connected."
        mic_button.text = "PERMISSION GRANTED"
        mic_button.disabled = true
    else:
        voice_status.text = "Permission not granted yet. Check Android app permissions."
        mic_button.text = "RETRY MICROPHONE PERMISSION"

func _toggle_mute() -> void:
    muted = not muted
    mute_button.text = "MIC MUTED" if muted else "MIC UNMUTED"
    voice_status.text = "Voice service not connected. Mute preference saved for this session."

