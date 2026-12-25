extends Control
## Team roster and opt-in LiveKit voice controls.
## Joining voice is player initiated; microphone remains muted until separately enabled.

var backend: Node
var panel: PanelContainer
var roster_box: VBoxContainer
var roster_summary: Label
var join_voice_button: Button
var microphone_button: Button
var leave_voice_button: Button
var voice_status: Label
var voice_singleton: Object
var active_match_id := ""
var active_mode := "solo"
var active_region := "asia"
var voice_request_pending := false
var voice_connected := false
var microphone_enabled := false
var muted := true
var poll_accumulator := 0.0

func _ready() -> void:
    _build_ui()
    if is_instance_valid(backend):
        if backend.has_signal("voice_join_grant_received"):
            backend.voice_join_grant_received.connect(_on_voice_join_grant)
        if backend.has_signal("request_failed"):
            backend.request_failed.connect(_on_backend_request_failed)
    _refresh_voice_controls()

func _process(delta: float) -> void:
    poll_accumulator += delta
    if poll_accumulator < 0.25:
        return
    poll_accumulator = 0.0
    _poll_voice_state()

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
    panel.offset_left = -310
    panel.offset_right = -14
    panel.offset_top = 130
    panel.offset_bottom = 492
    panel.z_index = 29
    panel.visible = false
    add_child(panel)

    var layout := VBoxContainer.new()
    panel.add_child(layout)
    var title := Label.new()
    title.text = "TEAM STATUS"
    title.add_theme_font_size_override("font_size", 16)
    layout.add_child(title)
    roster_summary = Label.new()
    roster_summary.text = "SQUAD • WAITING FOR PLAYERS"
    roster_summary.add_theme_font_size_override("font_size", 11)
    roster_summary.modulate = Color(0.55, 0.88, 0.82)
    layout.add_child(roster_summary)

    roster_box = VBoxContainer.new()
    roster_box.add_theme_constant_override("separation", 7)
    layout.add_child(roster_box)

    layout.add_child(HSeparator.new())
    var voice_title := Label.new()
    voice_title.text = "OPTIONAL TEAM VOICE"
    voice_title.add_theme_font_size_override("font_size", 14)
    layout.add_child(voice_title)

    voice_status = Label.new()
    voice_status.text = "Voice is optional. Your microphone starts muted."
    voice_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    layout.add_child(voice_status)

    join_voice_button = Button.new()
    join_voice_button.text = "JOIN TEAM VOICE (MUTED)"
    join_voice_button.pressed.connect(_join_team_voice)
    layout.add_child(join_voice_button)

    microphone_button = Button.new()
    microphone_button.text = "ENABLE MICROPHONE"
    microphone_button.disabled = true
    microphone_button.pressed.connect(_toggle_microphone)
    layout.add_child(microphone_button)

    leave_voice_button = Button.new()
    leave_voice_button.text = "LEAVE VOICE"
    leave_voice_button.disabled = true
    leave_voice_button.pressed.connect(_leave_team_voice)
    layout.add_child(leave_voice_button)

func _toggle_panel() -> void:
    panel.visible = not panel.visible

func configure_voice(backend_ref: Node, match_details: Dictionary, mode: String, region: String) -> void:
    if voice_connected or voice_request_pending:
        _leave_team_voice()
    backend = backend_ref
    active_match_id = str(match_details.get("matchId", ""))
    active_mode = mode
    active_region = region
    voice_request_pending = false
    voice_connected = false
    microphone_enabled = false
    muted = true
    voice_singleton = null
    _refresh_voice_controls()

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
        roster_summary.text = "SQUAD • WAITING FOR PLAYERS"
        var empty := Label.new()
        empty.text = "Your teammates will appear here."
        empty.modulate = Color(0.68, 0.73, 0.80)
        roster_box.add_child(empty)
        return

    var active_count := 0
    for entry in team_entries:
        if bool(entry.get("connected", false)) and not bool(entry.get("eliminated", false)):
            active_count += 1
    roster_summary.text = "SQUAD • %d / %d ACTIVE" % [active_count, team_entries.size()]

    for entry in team_entries:
        var row := PanelContainer.new()
        var row_style := StyleBoxFlat.new()
        row_style.bg_color = Color(0.055, 0.085, 0.13, 0.92)
        row_style.border_color = Color(0.20, 0.31, 0.40, 0.72)
        row_style.set_border_width_all(1)
        row_style.set_corner_radius_all(9)
        row_style.content_margin_left = 9
        row_style.content_margin_right = 9
        row_style.content_margin_top = 6
        row_style.content_margin_bottom = 6
        row.add_theme_stylebox_override("panel", row_style)
        roster_box.add_child(row)

        var row_layout := VBoxContainer.new()
        row_layout.add_theme_constant_override("separation", 3)
        row.add_child(row_layout)

        var top_line := HBoxContainer.new()
        row_layout.add_child(top_line)
        var name_label := Label.new()
        var is_local := str(entry.get("playerRef", "")) == local_player_ref
        var player_name := str(entry.get("playerRef", "TEAMMATE"))
        name_label.text = ("YOU  •  " if is_local else "TEAMMATE  •  ") + player_name.left(18)
        name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        name_label.add_theme_font_size_override("font_size", 12)
        top_line.add_child(name_label)

        var state := Label.new()
        if bool(entry.get("eliminated", false)):
            state.text = "OUT"
            state.modulate = Color(0.95, 0.48, 0.48)
        elif not bool(entry.get("connected", false)):
            state.text = "OFFLINE"
            state.modulate = Color(0.95, 0.68, 0.38)
        else:
            state.text = "ACTIVE"
            state.modulate = Color(0.42, 0.91, 0.72)
        state.add_theme_font_size_override("font_size", 10)
        top_line.add_child(state)

        var detail := Label.new()
        if bool(entry.get("eliminated", false)):
            detail.text = "Unavailable • eliminated"
        elif not bool(entry.get("connected", false)):
            detail.text = "Connection lost"
        else:
            detail.text = "Health  %d" % int(entry.get("health", 0))
        detail.modulate = Color(0.68, 0.75, 0.83)
        detail.add_theme_font_size_override("font_size", 10)
        row_layout.add_child(detail)

func _join_team_voice() -> void:
    if not Engine.has_singleton("ZeroSurvivorsLiveKit"):
        voice_status.text = "Android voice plugin is not built or installed yet."
        _refresh_voice_controls()
        return
    if not is_instance_valid(backend) or not backend.has_valid_session():
        voice_status.text = "Sign in before joining team voice."
        return
    if active_mode not in ["duo", "squad"] or active_match_id.is_empty():
        voice_status.text = "Team voice is available only in an active Duo or Squad match."
        return
    if voice_request_pending or voice_connected or backend.is_busy():
        return
    voice_request_pending = true
    voice_status.text = "Checking your active team assignment..."
    _refresh_voice_controls()
    backend.request_team_voice_join(active_match_id, active_mode, active_region)

func _on_voice_join_grant(grant: Dictionary) -> void:
    if not voice_request_pending:
        return
    voice_request_pending = false
    if str(grant.get("provider", "")) != "livekit":
        voice_status.text = "The voice provider returned an unsupported response."
        _refresh_voice_controls()
        return
    var server_url := str(grant.get("serverUrl", ""))
    var token := str(grant.get("token", ""))
    if not server_url.begins_with("wss://") or token.is_empty():
        voice_status.text = "The secure voice connection grant was invalid."
        _refresh_voice_controls()
        return
    if not Engine.has_singleton("ZeroSurvivorsLiveKit"):
        voice_status.text = "Android voice plugin is not installed."
        _refresh_voice_controls()
        return
    voice_singleton = Engine.get_singleton("ZeroSurvivorsLiveKit")
    var accepted := bool(voice_singleton.connectToRoom(server_url, token))
    if not accepted:
        voice_status.text = "Voice connection could not start. Try again."
    else:
        voice_status.text = "Connecting to team voice. Microphone stays OFF."
    _refresh_voice_controls()

func _on_backend_request_failed(action: String, message: String) -> void:
    if action != "voice_join":
        return
    voice_request_pending = false
    voice_status.text = message
    _refresh_voice_controls()

func _poll_voice_state() -> void:
    if voice_singleton == null:
        return
    var state := str(voice_singleton.getState())
    microphone_enabled = bool(voice_singleton.isMicrophoneEnabled())
    voice_connected = state == "connected_muted" or state == "connected_unmuted"
    muted = not microphone_enabled
    match state:
        "connected_muted":
            voice_status.text = "Connected to your team • MICROPHONE OFF"
        "connected_unmuted":
            voice_status.text = "Connected to your team • MICROPHONE ON"
        "connecting":
            voice_status.text = "Connecting securely... microphone remains OFF."
        "disconnecting":
            voice_status.text = "Leaving team voice..."
        "disconnected":
            if not voice_request_pending:
                voice_status.text = "Not connected. Voice is optional."
            voice_singleton = null
        _:
            if state.begins_with("error:"):
                voice_status.text = "Voice connection error. Microphone remains OFF."
                voice_singleton.disconnectFromRoom()
    _refresh_voice_controls()

func _toggle_microphone() -> void:
    if not voice_connected or voice_singleton == null:
        return
    if microphone_enabled:
        voice_singleton.setMicrophoneEnabled(false)
        voice_status.text = "Microphone turning OFF..."
        return
    if OS.get_name() != "Android":
        voice_status.text = "Microphone permission is available in the Android app."
        return
    var permission_granted := OS.request_permissions()
    if not permission_granted:
        voice_status.text = "Microphone permission was not granted. Voice remains muted."
        return
    if bool(voice_singleton.setMicrophoneEnabled(true)):
        voice_status.text = "Enabling microphone..."
    else:
        voice_status.text = "Microphone could not be enabled. Voice remains muted."

func _leave_team_voice() -> void:
    voice_request_pending = false
    if voice_singleton != null:
        voice_singleton.disconnectFromRoom()
    voice_connected = false
    microphone_enabled = false
    muted = true
    voice_status.text = "Leaving voice. Microphone is OFF."
    _refresh_voice_controls()

func end_match_voice() -> void:
    _leave_team_voice()
    active_match_id = ""
    active_mode = "solo"
    active_region = "asia"
    voice_status.text = "Match ended. Team voice disconnected."
    _refresh_voice_controls()

func _refresh_voice_controls() -> void:
    if not is_instance_valid(join_voice_button):
        return
    var plugin_available := Engine.has_singleton("ZeroSurvivorsLiveKit")
    var valid_team_match := not active_match_id.is_empty() and active_mode in ["duo", "squad"]
    join_voice_button.disabled = not plugin_available or not valid_team_match or voice_request_pending or voice_connected
    join_voice_button.text = "CONNECTING..." if voice_request_pending else "JOIN TEAM VOICE (MUTED)"
    microphone_button.disabled = not voice_connected
    microphone_button.text = "MUTE MICROPHONE" if microphone_enabled else "ENABLE MICROPHONE"
    leave_voice_button.disabled = not voice_connected and not voice_request_pending
