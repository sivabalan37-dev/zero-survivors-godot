extends Control
## Mobile-friendly matchmaking overlay using the shared authenticated backend client.

var backend: Node
var mode_select: OptionButton
var region_select: OptionButton
var status_label: Label
var detail_label: Label
var join_button: Button
var leave_button: Button
var refresh_button: Button
var connect_button: Button
var poll_timer: Timer
var queue_active := false
var last_match_id := ""
var matched_mode := "solo"
var matched_region := "asia"

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_ui()
    poll_timer = Timer.new()
    poll_timer.name = "QueueStatusPoll"
    poll_timer.wait_time = 5.0
    poll_timer.one_shot = false
    poll_timer.timeout.connect(_poll_status)
    add_child(poll_timer)

    if is_instance_valid(backend):
        backend.matchmaking_ticket_updated.connect(_on_ticket_updated)
        backend.request_failed.connect(_on_request_failed)
        backend.session_created.connect(_on_session_created)
        backend.match_instance_connecting.connect(_on_match_instance_connecting)
        backend.match_instance_connected.connect(_on_match_instance_connected)
        backend.match_instance_state_updated.connect(_on_match_instance_state_updated)
        backend.match_instance_disconnected.connect(_on_match_instance_disconnected)
    if is_instance_valid(backend) and backend.has_valid_session():
        status_label.text = "Game server connected. Ready to search."
        detail_label.text = "Choose Solo, Duo or Squad and your region."
    _refresh_controls()

func _build_ui() -> void:
    var shade := ColorRect.new()
    shade.color = Color(0.015, 0.025, 0.04, 0.82)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(shade)

    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.offset_left = -230
    panel.offset_right = 230
    panel.offset_top = -220
    panel.offset_bottom = 220
    add_child(panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    panel.add_child(column)

    var header := HBoxContainer.new()
    column.add_child(header)
    var title := Label.new()
    title.text = "VEYRA ISLAND • MATCHMAKING"
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.add_theme_font_size_override("font_size", 20)
    header.add_child(title)
    var close_button := Button.new()
    close_button.text = "CLOSE"
    close_button.pressed.connect(func(): visible = false)
    header.add_child(close_button)

    var intro := Label.new()
    intro.text = "Find a match and prepare for the Null Storm."
    intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(intro)

    column.add_child(HSeparator.new())
    mode_select = OptionButton.new()
    mode_select.add_item("Solo")
    mode_select.add_item("Duo")
    mode_select.add_item("Squad")
    _add_field(column, "GAME MODE", mode_select)

    region_select = OptionButton.new()
    region_select.add_item("Asia")
    region_select.set_item_metadata(0, "asia")
    region_select.add_item("Europe")
    region_select.set_item_metadata(1, "europe")
    region_select.add_item("North America")
    region_select.set_item_metadata(2, "north-america")
    _add_field(column, "REGION", region_select)

    var team_note := Label.new()
    team_note.text = "Ready squad members queue together. Duo supports up to 2 players; Squad supports up to 4. All party members must be READY."
    team_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    team_note.add_theme_font_size_override("font_size", 12)
    column.add_child(team_note)

    column.add_child(HSeparator.new())
    status_label = Label.new()
    status_label.text = "Sign in from ACCOUNT to connect."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.add_theme_font_size_override("font_size", 17)
    column.add_child(status_label)

    detail_label = Label.new()
    detail_label.text = "Target group: 50 players. Server runtime is not deployed yet."
    detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(detail_label)

    var actions := HBoxContainer.new()
    column.add_child(actions)
    join_button = Button.new()
    join_button.text = "FIND MATCH"
    join_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    join_button.custom_minimum_size = Vector2(0, 48)
    join_button.pressed.connect(_join_queue)
    actions.add_child(join_button)

    leave_button = Button.new()
    leave_button.text = "CANCEL"
    leave_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    leave_button.custom_minimum_size = Vector2(0, 48)
    leave_button.disabled = true
    leave_button.pressed.connect(_leave_queue)
    actions.add_child(leave_button)

    refresh_button = Button.new()
    refresh_button.text = "REFRESH STATUS"
    refresh_button.pressed.connect(_poll_status)
    column.add_child(refresh_button)

    connect_button = Button.new()
    connect_button.text = "CONNECT TO MATCH"
    connect_button.custom_minimum_size = Vector2(0, 48)
    connect_button.disabled = true
    connect_button.pressed.connect(_connect_to_match)
    column.add_child(connect_button)

func _add_field(parent: VBoxContainer, caption: String, selector: OptionButton) -> void:
    var row := HBoxContainer.new()
    parent.add_child(row)
    var label := Label.new()
    label.text = caption
    label.custom_minimum_size = Vector2(125, 0)
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(label)
    selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(selector)

func _selected_mode() -> String:
    return mode_select.get_item_text(mode_select.selected).to_lower()

func _selected_region() -> String:
    return str(region_select.get_item_metadata(region_select.selected))

func _join_queue() -> void:
    if not is_instance_valid(backend) or not backend.is_configured():
        status_label.text = "Game server is not configured."
        detail_label.text = "Check the HTTPS API URL in Project Settings."
        return
    if not backend.has_valid_session():
        status_label.text = "Sign in first."
        detail_label.text = "Open ACCOUNT, sign in to your ZERO SURVIVORS account, then return here."
        return
    if backend.is_busy():
        status_label.text = "Another server request is running."
        return
    last_match_id = ""
    status_label.text = "Connecting to the matchmaking queue…"
    detail_label.text = "Mode: %s • Region: %s • Ready party members will stay together." % [mode_select.get_item_text(mode_select.selected), region_select.get_item_text(region_select.selected)]
    backend.join_matchmaking(_selected_mode(), _selected_region())
    _refresh_controls()

func _connect_to_match() -> void:
    if last_match_id.is_empty() or not is_instance_valid(backend):
        return
    if backend.is_busy() or backend.is_match_connected():
        return
    status_label.text = "REQUESTING SECURE MATCH CONNECTION"
    detail_label.text = "Verifying your player assignment and preparing the one-time connection grant."
    backend.request_match_connection(last_match_id, matched_mode, matched_region)
    _refresh_controls()

func _leave_queue() -> void:
    if not queue_active or not is_instance_valid(backend) or backend.is_busy():
        return
    status_label.text = "Leaving the queue…"
    backend.leave_matchmaking(_selected_mode(), _selected_region())
    _refresh_controls()

func _poll_status() -> void:
    if not queue_active or not is_instance_valid(backend) or backend.is_busy():
        return
    backend.get_matchmaking_status(_selected_mode(), _selected_region())
    _refresh_controls()

func _on_ticket_updated(ticket: Dictionary) -> void:
    var state := str(ticket.get("status", ""))
    match state:
        "queued":
            queue_active = true
            var position := int(ticket.get("position", 0))
            status_label.text = "SEARCHING FOR PLAYERS"
            detail_label.text = "Queue position: %d • Mode: %s • Region: %s • Party stays together." % [position, mode_select.get_item_text(mode_select.selected), region_select.get_item_text(region_select.selected)]
            if poll_timer.is_stopped():
                poll_timer.start()
        "matched":
            queue_active = false
            poll_timer.stop()
            last_match_id = str(ticket.get("matchId", ""))
            matched_mode = _selected_mode()
            matched_region = _selected_region()
            status_label.text = "MATCH ASSIGNMENT RESERVED"
            var instance: Dictionary = ticket.get("instance", {}) if ticket.get("instance", {}) is Dictionary else {}
            var spawn: Dictionary = ticket.get("spawn", {}) if ticket.get("spawn", {}) is Dictionary else {}
            var position: Dictionary = spawn.get("position", {}) if spawn.get("position", {}) is Dictionary else {}
            var team_index := int(ticket.get("teamIndex", 0))
            var spawn_x := float(position.get("x", 0.0))
            var spawn_z := float(position.get("z", 0.0))
            if not instance.is_empty() and not spawn.is_empty():
                detail_label.text = "Map: VEYRA ISLAND • Team: %d • Spawn: %.1f, %.1f • Connect to test movement." % [team_index, spawn_x, spawn_z]
            else:
                detail_label.text = "Group ID: %s. Spawn handoff is unavailable on this server version." % last_match_id
        "cancelled":
            queue_active = false
            poll_timer.stop()
            status_label.text = "QUEUE CANCELLED"
            detail_label.text = "You have left matchmaking."
        _:
            queue_active = false
            poll_timer.stop()
            status_label.text = "NOT IN QUEUE"
            detail_label.text = "Choose a mode and region, then find a match."
    _refresh_controls()

func _on_request_failed(action: String, message: String) -> void:
    if action != "matchmaking" and action != "match_connect":
        return
    status_label.text = "MATCHMAKING ERROR" if action == "matchmaking" else "MATCH CONNECTION ERROR"
    detail_label.text = message
    _refresh_controls()

func _on_match_instance_connecting() -> void:
    status_label.text = "CONNECTING TO MATCH INSTANCE"
    detail_label.text = "Secure one-time connection grant accepted. Opening the live room."
    _refresh_controls()

func _on_match_instance_connected(details: Dictionary) -> void:
    status_label.text = "CONNECTED TO MATCH INSTANCE"
    var player: Dictionary = details.get("player", {}) if details.get("player", {}) is Dictionary else {}
    detail_label.text = "Player: %s • Network movement test connected." % str(player.get("playerRef", "Survivor"))
    _refresh_controls()

func _on_match_instance_state_updated(state: Dictionary) -> void:
    var players: Array = state.get("players", []) if state.get("players", []) is Array else []
    var online_count := 0
    for player in players:
        if player is Dictionary and bool(player.get("connected", false)):
            online_count += 1
    status_label.text = "MATCH INSTANCE ACTIVE"
    detail_label.text = "Players in instance: %d • Connected: %d" % [players.size(), online_count]

func _on_match_instance_disconnected(code: int, reason: String) -> void:
    status_label.text = "MATCH CONNECTION CLOSED"
    detail_label.text = "Connection code: %d • %s" % [code, reason]
    _refresh_controls()

func _on_session_created(_token: String, _expires_at: int) -> void:
    status_label.text = "Game server connected. Ready to search."
    detail_label.text = "Choose Solo, Duo or Squad and your region."
    _refresh_controls()

func _refresh_controls() -> void:
    var ready_to_search := is_instance_valid(backend) and backend.is_configured() and backend.has_valid_session()
    var request_busy := is_instance_valid(backend) and backend.is_busy()
    var has_match := not last_match_id.is_empty()
    var connected := is_instance_valid(backend) and backend.is_match_connected()
    var connecting := is_instance_valid(backend) and backend.is_match_connecting()
    mode_select.disabled = queue_active or request_busy or has_match
    region_select.disabled = queue_active or request_busy or has_match
    join_button.disabled = not ready_to_search or queue_active or request_busy or has_match
    leave_button.disabled = not queue_active or request_busy
    refresh_button.disabled = not queue_active or request_busy
    connect_button.disabled = not has_match or request_busy or connected or connecting
