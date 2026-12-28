extends Control
## Mobile-friendly matchmaking overlay using the shared authenticated backend client.
## Reconnects to the same assigned match after transient socket loss.

var backend: Node
var mode_select: OptionButton
var region_select: OptionButton
var status_label: Label
var connection_stage_label: Label
var squad_status_label: Label
var squad_members_container: VBoxContainer
var squad_ready_button: Button
var squad_refresh_button: Button
var squad_create_button: Button
var squad_invite_input: LineEdit
var squad_invite_button: Button
var squad_invites_container: VBoxContainer
var squad_member_remove_input: LineEdit
var squad_remove_button: Button
var squad_leave_button: Button
var squad_is_leader := false
var squad_ready_state := false
var squad_roster_loaded := false
var squad_party_ready := false
var squad_member_count := 0
var squad_online_count := 0
var detail_label: Label
var join_button: Button
var leave_button: Button
var refresh_button: Button
var connect_button: Button
var stop_reconnect_button: Button
var poll_timer: Timer
var reconnect_timer: Timer
var squad_auto_refresh_timer: Timer
var matchmaking_countdown_timer: Timer
var queue_animation_timer: Timer
var queue_position_label: Label
var queue_time_label: Label
var queue_elapsed_timer: Timer
var queue_started_at_unix_ms := 0
var queue_recovery_pending := false
var queue_animation_frame := 0
var matchmaking_countdown_active := false
var matchmaking_countdown_remaining := 5
const MATCHMAKING_COUNTDOWN_SECONDS := 5
const SQUAD_AUTO_REFRESH_SECONDS := 10.0
var queue_active := false
var last_match_id := ""
var matched_mode := "solo"
var matched_region := "asia"
var reconnect_enabled := false
var reconnect_attempt := 0
var match_finished := false
var reconnect_deadline_unix_ms := 0
var terminal_match_id := ""
const SERVER_RECONNECT_GRACE_SECONDS := 90
const RECONNECT_DELAYS := [2.0, 4.0, 8.0, 16.0, 30.0]
const MAX_RECONNECT_ATTEMPTS := 5

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_ui()
    _load_saved_queue_preferences()
    poll_timer = Timer.new()
    poll_timer.name = "QueueStatusPoll"
    poll_timer.wait_time = 5.0
    poll_timer.one_shot = false
    poll_timer.timeout.connect(_poll_status)
    add_child(poll_timer)

    reconnect_timer = Timer.new()
    reconnect_timer.name = "MatchReconnectTimer"
    reconnect_timer.one_shot = true
    reconnect_timer.timeout.connect(_attempt_reconnect)
    add_child(reconnect_timer)

    squad_auto_refresh_timer = Timer.new()
    squad_auto_refresh_timer.name = "SquadAutoRefreshTimer"
    squad_auto_refresh_timer.wait_time = SQUAD_AUTO_REFRESH_SECONDS
    squad_auto_refresh_timer.one_shot = false
    squad_auto_refresh_timer.timeout.connect(_auto_refresh_squad)
    add_child(squad_auto_refresh_timer)

    matchmaking_countdown_timer = Timer.new()
    matchmaking_countdown_timer.name = "MatchmakingCountdownTimer"
    matchmaking_countdown_timer.wait_time = 1.0
    matchmaking_countdown_timer.one_shot = false
    matchmaking_countdown_timer.timeout.connect(_on_matchmaking_countdown_tick)
    add_child(matchmaking_countdown_timer)

    queue_animation_timer = Timer.new()
    queue_animation_timer.name = "QueueSearchAnimationTimer"
    queue_animation_timer.wait_time = 0.45
    queue_animation_timer.one_shot = false
    queue_animation_timer.timeout.connect(_animate_queue_search)
    add_child(queue_animation_timer)

    queue_elapsed_timer = Timer.new()
    queue_elapsed_timer.name = "QueueElapsedTimer"
    queue_elapsed_timer.wait_time = 1.0
    queue_elapsed_timer.one_shot = false
    queue_elapsed_timer.timeout.connect(_update_queue_elapsed_label)
    add_child(queue_elapsed_timer)

    if is_instance_valid(backend):
        backend.matchmaking_ticket_updated.connect(_on_ticket_updated)
        backend.request_failed.connect(_on_request_failed)
        backend.session_created.connect(_on_session_created)
        backend.match_instance_connecting.connect(_on_match_instance_connecting)
        backend.match_instance_connected.connect(_on_match_instance_connected)
        backend.match_instance_state_updated.connect(_on_match_instance_state_updated)
        backend.match_instance_disconnected.connect(_on_match_instance_disconnected)
        if backend.has_signal("match_results_received"):
            backend.match_results_received.connect(_on_match_results_received)
        backend.squad_overview_received.connect(_on_squad_overview_received)
        backend.squad_action_completed.connect(_on_squad_action_completed)
    if is_instance_valid(backend) and backend.has_valid_session():
        queue_recovery_pending = true
        backend.get_squad()
        squad_auto_refresh_timer.start()
        status_label.text = "Game server connected. Ready to search."
        detail_label.text = "Choose Solo, Duo or Squad and your region."
    _refresh_controls()

func _notification(what: int) -> void:
    if what == NOTIFICATION_VISIBILITY_CHANGED:
        if not is_visible_in_tree() and matchmaking_countdown_active:
            _cancel_matchmaking_countdown("Countdown stopped because the matchmaking screen was closed.")
        elif is_visible_in_tree() and is_instance_valid(backend) and backend.has_valid_session():
            # Re-check server state when the player returns to the matchmaking screen.
            queue_recovery_pending = true
    elif what == NOTIFICATION_APPLICATION_RESUMED:
        if is_instance_valid(backend) and backend.has_valid_session():
            # Mobile OSes can suspend the app while sockets and queue state change.
            queue_recovery_pending = true

func _process(_delta: float) -> void:
    if queue_recovery_pending and is_instance_valid(backend) and backend.has_valid_session() and not backend.is_busy():
        _restore_saved_queue_status()
    if reconnect_deadline_unix_ms > 0 and not match_finished and not last_match_id.is_empty():
        var grace_left := ceili(float(reconnect_deadline_unix_ms - _current_time_ms()) / 1000.0)
        if grace_left <= 0:
            _expire_reconnect_window("The server's 90-second reconnect window has expired.")
        elif is_instance_valid(backend) and not backend.is_match_connected() and is_instance_valid(reconnect_timer) and reconnect_timer.time_left > 0.0:
            detail_label.text = "Reconnect attempt %d of %d starts in %d seconds. Server reconnect window: %d seconds remaining." % [
                reconnect_attempt, MAX_RECONNECT_ATTEMPTS, ceili(reconnect_timer.time_left), grace_left
            ]
        elif is_instance_valid(backend) and not backend.is_match_connected() and not reconnect_enabled:
            detail_label.text = "Automatic retries paused. You can still try RECONNECT NOW for %d more seconds." % grace_left

func _build_ui() -> void:
    var shade := ColorRect.new()
    shade.color = Color(0.015, 0.025, 0.04, 0.82)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(shade)

    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    panel.offset_left = 18
    panel.offset_right = -18
    panel.offset_top = 14
    panel.offset_bottom = -14
    add_child(panel)

    var panel_root := VBoxContainer.new()
    panel_root.add_theme_constant_override("separation", 8)
    panel.add_child(panel_root)

    var header := HBoxContainer.new()
    panel_root.add_child(header)
    var title := Label.new()
    title.text = "VEYRA ISLAND • MATCHMAKING"
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.add_theme_font_size_override("font_size", 20)
    header.add_child(title)
    var close_button := Button.new()
    close_button.text = "CLOSE"
    close_button.pressed.connect(func(): visible = false)
    header.add_child(close_button)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    panel_root.add_child(scroll)

    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    scroll.add_child(column)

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

    var squad_header := Label.new()
    squad_header.text = "SQUAD READINESS"
    squad_header.add_theme_font_size_override("font_size", 14)
    column.add_child(squad_header)
    squad_status_label = Label.new()
    squad_status_label.text = "Checking squad roster…"
    squad_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(squad_status_label)
    squad_members_container = VBoxContainer.new()
    squad_members_container.add_theme_constant_override("separation", 5)
    column.add_child(squad_members_container)
    var squad_actions := HBoxContainer.new()
    column.add_child(squad_actions)
    squad_ready_button = Button.new()
    squad_ready_button.text = "SET READY"
    squad_ready_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    squad_ready_button.pressed.connect(_toggle_squad_ready)
    squad_actions.add_child(squad_ready_button)
    squad_refresh_button = Button.new()
    squad_refresh_button.text = "REFRESH SQUAD"
    squad_refresh_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    squad_refresh_button.pressed.connect(_refresh_squad)
    squad_actions.add_child(squad_refresh_button)

    squad_create_button = Button.new()
    squad_create_button.text = "CREATE SQUAD"
    squad_create_button.pressed.connect(_create_squad)
    column.add_child(squad_create_button)

    var invite_row := HBoxContainer.new()
    column.add_child(invite_row)
    squad_invite_input = LineEdit.new()
    squad_invite_input.placeholder_text = "Friend username"
    squad_invite_input.max_length = 20
    squad_invite_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    invite_row.add_child(squad_invite_input)
    squad_invite_button = Button.new()
    squad_invite_button.text = "INVITE"
    squad_invite_button.pressed.connect(_invite_squad_friend)
    invite_row.add_child(squad_invite_button)

    squad_invites_container = VBoxContainer.new()
    column.add_child(squad_invites_container)

    var member_manage_row := HBoxContainer.new()
    column.add_child(member_manage_row)
    squad_member_remove_input = LineEdit.new()
    squad_member_remove_input.placeholder_text = "Member username (leader only)"
    squad_member_remove_input.max_length = 20
    squad_member_remove_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    member_manage_row.add_child(squad_member_remove_input)
    squad_remove_button = Button.new()
    squad_remove_button.text = "REMOVE"
    squad_remove_button.visible = false
    squad_member_remove_input.visible = false
    squad_remove_button.pressed.connect(_remove_squad_member)
    member_manage_row.add_child(squad_remove_button)
    squad_leave_button = Button.new()
    squad_leave_button.text = "LEAVE SQUAD"
    squad_leave_button.visible = false
    squad_leave_button.pressed.connect(_leave_squad)
    column.add_child(squad_leave_button)

    column.add_child(HSeparator.new())
    status_label = Label.new()
    status_label.text = "Sign in from ACCOUNT to connect."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.add_theme_font_size_override("font_size", 17)
    column.add_child(status_label)
    queue_position_label = Label.new()
    queue_position_label.text = "QUEUE POSITION • —"
    queue_position_label.visible = false
    queue_position_label.add_theme_font_size_override("font_size", 13)
    column.add_child(queue_position_label)
    queue_time_label = Label.new()
    queue_time_label.text = "QUEUE TIME • 00:00"
    queue_time_label.visible = false
    queue_time_label.add_theme_font_size_override("font_size", 13)
    column.add_child(queue_time_label)

    connection_stage_label = Label.new()
    connection_stage_label.text = "CONNECTION • NOT STARTED"
    connection_stage_label.add_theme_font_size_override("font_size", 13)
    column.add_child(connection_stage_label)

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

    stop_reconnect_button = Button.new()
    stop_reconnect_button.text = "STOP AUTO-RECONNECT"
    stop_reconnect_button.visible = false
    stop_reconnect_button.pressed.connect(_stop_auto_reconnect)
    column.add_child(stop_reconnect_button)

func _load_saved_queue_preferences() -> void:
    var config := ConfigFile.new()
    if config.load("user://matchmaking.cfg") != OK:
        return
    var saved_mode := str(config.get_value("matchmaking", "mode", "solo"))
    var mode_index := ["solo", "duo", "squad"].find(saved_mode)
    if mode_index >= 0:
        mode_select.select(mode_index)
    var saved_region := str(config.get_value("matchmaking", "region", "asia"))
    for index in range(region_select.item_count):
        if str(region_select.get_item_metadata(index)) == saved_region:
            region_select.select(index)
            break
    matched_mode = _selected_mode()
    matched_region = _selected_region()
    terminal_match_id = str(config.get_value("matchmaking", "terminal_match_id", ""))

func _save_terminal_match_id() -> void:
    var config := ConfigFile.new()
    config.load("user://matchmaking.cfg")
    config.set_value("matchmaking", "terminal_match_id", terminal_match_id)
    config.save("user://matchmaking.cfg")

func _save_matchmaking_preferences() -> void:
    var config := ConfigFile.new()
    config.set_value("matchmaking", "mode", _selected_mode())
    config.set_value("matchmaking", "region", _selected_region())
    config.set_value("matchmaking", "terminal_match_id", terminal_match_id)
    config.save("user://matchmaking.cfg")
    matched_mode = _selected_mode()
    matched_region = _selected_region()

func _update_queue_elapsed_label() -> void:
    if queue_started_at_unix_ms <= 0 or not queue_active:
        return
    var now_ms := int(Time.get_unix_time_from_system() * 1000.0)
    var elapsed := maxi(0, int((now_ms - queue_started_at_unix_ms) / 1000))
    var minutes := int(elapsed / 60)
    var seconds := elapsed % 60
    queue_time_label.text = "QUEUE TIME • %02d:%02d" % [minutes, seconds]

func _restore_saved_queue_status() -> void:
    if not is_instance_valid(backend) or not backend.has_valid_session() or backend.is_busy():
        # Keep the pending flag set; _process retries once the shared HTTP request is idle.
        return
    queue_recovery_pending = false
    matched_mode = _selected_mode()
    matched_region = _selected_region()
    status_label.text = "RESTORING MATCHMAKING STATUS"
    detail_label.text = "Checking whether your previous queue or match assignment is still active."
    backend.get_matchmaking_status(matched_mode, matched_region)

func _animate_queue_search() -> void:
    if not queue_active or not is_visible_in_tree():
        return
    queue_animation_frame = (queue_animation_frame + 1) % 4
    status_label.text = "SEARCHING FOR PLAYERS" + ".".repeat(queue_animation_frame)

func _stop_queue_feedback() -> void:
    if is_instance_valid(queue_animation_timer):
        queue_animation_timer.stop()
    if is_instance_valid(queue_elapsed_timer):
        queue_elapsed_timer.stop()
    if is_instance_valid(queue_position_label):
        queue_position_label.visible = false
    if is_instance_valid(queue_time_label):
        queue_time_label.visible = false
    queue_started_at_unix_ms = 0

func _create_squad() -> void:
    if not is_instance_valid(backend) or not backend.has_valid_session():
        squad_status_label.text = "Sign in to create a squad."
        return
    if backend.is_busy():
        squad_status_label.text = "Server request in progress. Try again shortly."
        return
    squad_create_button.disabled = true
    squad_status_label.text = "Creating your squad…"
    backend.create_squad()

func _invite_squad_friend() -> void:
    var username := squad_invite_input.text.strip_edges()
    if username.length() < 2 or username.length() > 20:
        squad_status_label.text = "Enter a valid username (2–20 letters, numbers or underscores)."
        return
    if not is_instance_valid(backend) or not backend.has_valid_session():
        squad_status_label.text = "Sign in to invite a friend."
        return
    if backend.is_busy():
        squad_status_label.text = "Server request in progress. Try again shortly."
        return
    squad_invite_button.disabled = true
    squad_status_label.text = "Sending squad invitation…"
    backend.invite_squad_friend(username)

func _respond_to_squad_invite(invite_id: String, accept: bool) -> void:
    if not is_instance_valid(backend) or not backend.has_valid_session() or backend.is_busy():
        return
    backend.respond_squad_invite(invite_id, accept)
    squad_status_label.text = "Updating invitation…"

func _auto_refresh_squad() -> void:
    if not is_visible_in_tree() or matchmaking_countdown_active:
        return
    if not is_instance_valid(backend) or not backend.has_valid_session() or backend.is_busy():
        return
    backend.get_squad()

func _refresh_squad() -> void:
    if not is_instance_valid(backend) or not backend.has_valid_session():
        squad_status_label.text = "Sign in to view your squad."
        return
    if backend.is_busy():
        squad_status_label.text = "Server request in progress. Refresh shortly."
        return
    squad_status_label.text = "Refreshing squad roster…"
    backend.get_squad()

func _remove_squad_member() -> void:
    var username := squad_member_remove_input.text.strip_edges()
    if username.length() < 2 or username.length() > 20:
        squad_status_label.text = "Enter the member's username (2–20 characters)."
        return
    if not squad_is_leader:
        squad_status_label.text = "Only the squad leader can remove members."
        return
    if not is_instance_valid(backend) or not backend.has_valid_session() or backend.is_busy():
        squad_status_label.text = "Sign in and wait for the current request to finish."
        return
    squad_remove_button.disabled = true
    squad_status_label.text = "Removing squad member…"
    backend.remove_squad_member(username)

func _leave_squad() -> void:
    if not is_instance_valid(backend) or not backend.has_valid_session() or backend.is_busy():
        squad_status_label.text = "Sign in and wait for the current request to finish."
        return
    squad_leave_button.disabled = true
    squad_status_label.text = "Leaving squad…"
    backend.leave_squad()

func _toggle_squad_ready() -> void:
    if not is_instance_valid(backend) or not backend.has_valid_session():
        squad_status_label.text = "Sign in to change squad readiness."
        return
    if backend.is_busy():
        return
    backend.set_squad_ready(not squad_ready_state)
    squad_ready_button.disabled = true
    squad_status_label.text = "Updating your ready status…"

func _on_squad_action_completed(_result: Dictionary) -> void:
    if is_instance_valid(backend) and backend.has_valid_session():
        backend.get_squad()

func _on_squad_overview_received(result: Dictionary) -> void:
    squad_roster_loaded = true
    squad_party_ready = false
    for child in squad_members_container.get_children():
        child.queue_free()
    squad_member_count = 0
    squad_online_count = 0
    squad_create_button.disabled = false
    squad_invite_button.disabled = false
    squad_remove_button.disabled = false
    squad_leave_button.disabled = false
    for child in squad_invites_container.get_children():
        child.queue_free()
    var invites: Array = result.get("incomingInvites", []) if result.get("incomingInvites", []) is Array else []
    for invite_value in invites:
        if not invite_value is Dictionary:
            continue
        var invite: Dictionary = invite_value
        var invite_id := str(invite.get("inviteId", ""))
        if invite_id.is_empty():
            continue
        var invite_row := HBoxContainer.new()
        var invite_label := Label.new()
        invite_label.text = "%s invited you" % str(invite.get("username", "A player"))
        invite_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        invite_row.add_child(invite_label)
        var accept_button := Button.new()
        accept_button.text = "ACCEPT"
        accept_button.pressed.connect(func(): _respond_to_squad_invite(invite_id, true))
        invite_row.add_child(accept_button)
        var decline_button := Button.new()
        decline_button.text = "DECLINE"
        decline_button.pressed.connect(func(): _respond_to_squad_invite(invite_id, false))
        invite_row.add_child(decline_button)
        squad_invites_container.add_child(invite_row)
    var squad: Dictionary = result.get("squad", {}) if result.get("squad", {}) is Dictionary else {}
    if squad.is_empty():
        squad_is_leader = false
        squad_remove_button.visible = false
        squad_member_remove_input.visible = false
        squad_leave_button.visible = false
        squad_ready_state = false
        squad_member_count = 0
        squad_online_count = 0
        squad_status_label.text = "SQUAD SUMMARY • 0 MEMBERS\nSolo matchmaking is available. Join a squad for Duo or Squad."
        squad_ready_button.text = "SQUAD NOT JOINED"
        squad_ready_button.disabled = true
        squad_refresh_button.disabled = false
        squad_create_button.visible = true
        squad_invite_input.editable = false
        squad_invite_button.disabled = true
        _refresh_controls()
        if queue_recovery_pending:
            _restore_saved_queue_status()
        return
    squad_is_leader = bool(squad.get("isLeader", false))
    squad_member_remove_input.visible = squad_is_leader
    squad_remove_button.visible = squad_is_leader
    squad_leave_button.visible = true
    var members: Array = squad.get("members", []) if squad.get("members", []) is Array else []
    var ready_count := 0
    var online_count := 0
    var self_found := false
    var lines: Array[String] = []
    for member_value in members:
        if not member_value is Dictionary:
            continue
        var member: Dictionary = member_value
        var is_ready := bool(member.get("ready", false))
        var is_online := bool(member.get("online", false))
        if is_ready:
            ready_count += 1
        if is_online:
            online_count += 1
        if bool(member.get("isSelf", false)):
            squad_ready_state = is_ready
            self_found = true
        var markers := "READY" if is_ready else "NOT READY"
        markers += " • ONLINE" if is_online else " • OFFLINE"
        if bool(member.get("isLeader", false)):
            markers += " • LEADER"
        lines.append("%s — %s" % [str(member.get("username", "Player")), markers])
        var member_card := PanelContainer.new()
        var member_row := HBoxContainer.new()
        member_card.add_child(member_row)
        var member_name := Label.new()
        member_name.text = str(member.get("username", "Player"))
        member_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        member_row.add_child(member_name)
        var connection_badge := Label.new()
        connection_badge.text = "ONLINE" if is_online else "OFFLINE"
        connection_badge.add_theme_color_override("font_color", Color(0.35, 0.85, 0.55) if is_online else Color(0.65, 0.68, 0.72))
        member_row.add_child(connection_badge)
        var ready_badge := Label.new()
        ready_badge.text = "READY" if is_ready else "NOT READY"
        ready_badge.add_theme_color_override("font_color", Color(0.35, 0.85, 0.55) if is_ready else Color(0.95, 0.7, 0.3))
        member_row.add_child(ready_badge)
        if bool(member.get("isLeader", false)):
            var leader_badge := Label.new()
            leader_badge.text = "LEADER"
            leader_badge.add_theme_font_size_override("font_size", 10)
            member_row.add_child(leader_badge)
        squad_members_container.add_child(member_card)
    squad_member_count = members.size()
    squad_online_count = online_count
    squad_party_ready = not members.is_empty() and ready_count == members.size() and online_count == members.size() and self_found
    squad_status_label.text = "SQUAD SUMMARY • %d/%d READY • %d/%d ONLINE\n%s" % [ready_count, members.size(), online_count, members.size(), "\n".join(lines)]
    squad_ready_button.text = "SET NOT READY" if squad_ready_state else "SET READY"
    squad_ready_button.disabled = not self_found or members.is_empty()
    squad_refresh_button.disabled = false
    squad_create_button.visible = false
    squad_invite_input.editable = squad_is_leader
    squad_invite_button.disabled = not squad_is_leader
    if squad_party_ready:
        squad_status_label.text += "\nALL MEMBERS READY • ONLINE • ELIGIBLE"
    else:
        squad_status_label.text += "\nWAITING • EVERY MEMBER MUST BE READY AND ONLINE"
    _refresh_controls()
    if queue_recovery_pending:
        _restore_saved_queue_status()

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

func _party_readiness_message() -> String:
    var mode := _selected_mode()
    if mode == "solo":
        return ""
    if not squad_roster_loaded:
        return "Refresh the squad roster before starting Duo or Squad matchmaking."
    if squad_member_count == 0:
        return "Create or join a squad before choosing Duo or Squad."
    var capacity := 2 if mode == "duo" else 4
    if squad_member_count > capacity:
        return "This mode supports up to %d squad members." % capacity
    if squad_online_count != squad_member_count:
        return "Every squad member must be online. Refresh the roster and check connections."
    if not squad_party_ready:
        return "Every squad member, including you, must set READY before the leader starts matchmaking."
    if not squad_is_leader:
        return "Only the squad leader can start party matchmaking."
    return ""

func _selected_mode() -> String:
    return mode_select.get_item_text(mode_select.selected).to_lower()

func _selected_region() -> String:
    return str(region_select.get_item_metadata(region_select.selected))

func _join_queue() -> void:
    if matchmaking_countdown_active:
        _cancel_matchmaking_countdown("Matchmaking countdown cancelled.")
        return
    var readiness_message := _party_readiness_message()
    if not readiness_message.is_empty():
        status_label.text = "SQUAD NOT READY"
        detail_label.text = readiness_message
        _refresh_controls()
        return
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
    matchmaking_countdown_active = true
    matchmaking_countdown_remaining = MATCHMAKING_COUNTDOWN_SECONDS
    status_label.text = "MATCHMAKING STARTING SOON"
    detail_label.text = "Starting in %d seconds. Press CANCEL COUNTDOWN to stop." % matchmaking_countdown_remaining
    join_button.text = "CANCEL COUNTDOWN"
    matchmaking_countdown_timer.start()
    _refresh_controls()

func _on_matchmaking_countdown_tick() -> void:
    if not matchmaking_countdown_active:
        matchmaking_countdown_timer.stop()
        return
    matchmaking_countdown_remaining -= 1
    if matchmaking_countdown_remaining > 0:
        detail_label.text = "Starting in %d seconds. Press CANCEL COUNTDOWN to stop." % matchmaking_countdown_remaining
        return
    matchmaking_countdown_timer.stop()
    matchmaking_countdown_active = false
    var readiness_message := _party_readiness_message()
    if not readiness_message.is_empty():
        status_label.text = "SQUAD NO LONGER READY"
        detail_label.text = readiness_message
        _refresh_controls()
        return
    if not is_instance_valid(backend) or not backend.is_configured() or not backend.has_valid_session():
        status_label.text = "SIGN-IN REQUIRED"
        detail_label.text = "Sign in again before starting matchmaking."
        _refresh_controls()
        return
    if backend.is_busy():
        status_label.text = "SERVER REQUEST IN PROGRESS"
        detail_label.text = "The countdown ended while another request was active. Press FIND MATCH to try again."
        _refresh_controls()
        return
    _save_matchmaking_preferences()
    _stop_auto_reconnect()
    last_match_id = ""
    match_finished = false
    status_label.text = "Connecting to the matchmaking queue…"
    detail_label.text = "Mode: %s • Region: %s • Ready party members will stay together." % [mode_select.get_item_text(mode_select.selected), region_select.get_item_text(region_select.selected)]
    backend.join_matchmaking(_selected_mode(), _selected_region())
    _refresh_controls()

func _cancel_matchmaking_countdown(message: String) -> void:
    matchmaking_countdown_active = false
    if is_instance_valid(matchmaking_countdown_timer):
        matchmaking_countdown_timer.stop()
    status_label.text = "MATCHMAKING NOT STARTED"
    detail_label.text = message
    _refresh_controls()

func _connect_to_match() -> void:
    if last_match_id.is_empty() or not is_instance_valid(backend):
        return
    if reconnect_deadline_unix_ms > 0 and _current_time_ms() >= reconnect_deadline_unix_ms:
        _expire_reconnect_window("The server's reconnect window has expired.")
        return
    if backend.is_busy() or backend.is_match_connected() or backend.is_match_connecting():
        return
    reconnect_enabled = true
    reconnect_attempt = 0
    match_finished = false
    _request_same_match_connection()

func _set_connection_stage(stage: String) -> void:
    if is_instance_valid(connection_stage_label):
        connection_stage_label.text = "CONNECTION • " + stage

func _request_same_match_connection() -> void:
    if not reconnect_enabled or match_finished or last_match_id.is_empty():
        return
    if reconnect_deadline_unix_ms > 0 and _current_time_ms() >= reconnect_deadline_unix_ms:
        _expire_reconnect_window("The server's reconnect window has expired.")
        return
    if not is_instance_valid(backend):
        return
    if backend.is_match_connected():
        reconnect_timer.stop()
        _set_connection_stage("3/3 • MATCH INSTANCE ACTIVE")
        status_label.text = "CONNECTED TO MATCH INSTANCE"
        _refresh_controls()
        return
    if backend.is_match_connecting():
        _refresh_controls()
        return
    if not backend.has_valid_session():
        _stop_auto_reconnect()
        status_label.text = "SIGN-IN REQUIRED"
        detail_label.text = "Your game session expired. Sign in again before reconnecting."
        return
    _set_connection_stage("1/3 • REQUESTING ASSIGNMENT")
    status_label.text = "REQUESTING SECURE MATCH CONNECTION"
    detail_label.text = "Checking your saved match assignment and requesting a secure connection."
    backend.request_match_connection(last_match_id, matched_mode, matched_region)
    _refresh_controls()

func _schedule_reconnect() -> void:
    if not reconnect_enabled or match_finished or last_match_id.is_empty():
        return
    if reconnect_deadline_unix_ms > 0:
        var grace_left := float(reconnect_deadline_unix_ms - _current_time_ms()) / 1000.0
        if grace_left <= 0.0:
            _expire_reconnect_window("The server's reconnect window has expired.")
            return
    if reconnect_attempt >= MAX_RECONNECT_ATTEMPTS:
        reconnect_enabled = false
        status_label.text = "AUTO-RECONNECT PAUSED"
        detail_label.text = "Five attempts were unsuccessful. You can manually try CONNECT TO MATCH."
        _refresh_controls()
        return
    var delay_seconds: float = RECONNECT_DELAYS[reconnect_attempt]
    if reconnect_deadline_unix_ms > 0:
        delay_seconds = minf(delay_seconds, maxf(1.0, float(reconnect_deadline_unix_ms - _current_time_ms()) / 1000.0))
    reconnect_attempt += 1
    status_label.text = "CONNECTION INTERRUPTED • RETRYING"
    detail_label.text = "Reconnect attempt %d of %d in %.0f seconds. Your match assignment is being kept." % [reconnect_attempt, MAX_RECONNECT_ATTEMPTS, delay_seconds]
    reconnect_timer.start(delay_seconds)
    _refresh_controls()

func _attempt_reconnect() -> void:
    if not reconnect_enabled or match_finished or last_match_id.is_empty():
        return
    if reconnect_deadline_unix_ms > 0 and _current_time_ms() >= reconnect_deadline_unix_ms:
        _expire_reconnect_window("The server's reconnect window has expired.")
        return
    if not is_instance_valid(backend) or not backend.has_valid_session():
        _stop_auto_reconnect()
        status_label.text = "SIGN-IN REQUIRED"
        detail_label.text = "Sign in again to reconnect to this match."
        return
    if backend.is_busy() or backend.is_match_connected() or backend.is_match_connecting():
        reconnect_timer.start(1.0)
        return
    _request_same_match_connection()

func _stop_auto_reconnect() -> void:
    reconnect_enabled = false
    reconnect_attempt = 0
    if is_instance_valid(reconnect_timer):
        reconnect_timer.stop()
    if is_instance_valid(stop_reconnect_button):
        stop_reconnect_button.visible = false
    _refresh_controls()

func _leave_queue() -> void:
    if not queue_active or not is_instance_valid(backend) or backend.is_busy():
        return
    status_label.text = "Leaving the queue…"
    _stop_queue_feedback()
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
            if not queue_active or queue_started_at_unix_ms <= 0:
                queue_started_at_unix_ms = int(ticket.get("queuedAt", Time.get_unix_time_from_system() * 1000.0))
            queue_active = true
            queue_time_label.visible = true
            _update_queue_elapsed_label()
            if queue_elapsed_timer.is_stopped():
                queue_elapsed_timer.start()
            var position := maxi(0, int(ticket.get("position", 0)))
            queue_position_label.text = "QUEUE POSITION • %d" % position
            queue_position_label.visible = true
            status_label.text = "SEARCHING FOR PLAYERS"
            if queue_animation_timer.is_stopped():
                queue_animation_timer.start()
            detail_label.text = "Mode: %s • Region: %s • Your party stays together." % [mode_select.get_item_text(mode_select.selected), region_select.get_item_text(region_select.selected)]
            if poll_timer.is_stopped():
                poll_timer.start()
        "matched":
            queue_active = false
            poll_timer.stop()
            _stop_queue_feedback()
            var assigned_match_id := str(ticket.get("matchId", ""))
            if not assigned_match_id.is_empty() and assigned_match_id == terminal_match_id:
                last_match_id = ""
                reconnect_enabled = false
                reconnect_timer.stop()
                reconnect_deadline_unix_ms = 0
                match_finished = true
                status_label.text = "LOBBY • READY"
                detail_label.text = "Your previous match has ended. Choose a mode and region when you are ready for another match."
                _refresh_controls()
                return
            terminal_match_id = ""
            _save_terminal_match_id()
            last_match_id = assigned_match_id
            reconnect_deadline_unix_ms = 0
            matched_mode = str(ticket.get("mode", _selected_mode()))
            matched_region = str(ticket.get("region", _selected_region()))
            match_finished = false
            reconnect_enabled = not last_match_id.is_empty()
            reconnect_attempt = 0
            status_label.text = "MATCH ASSIGNED • CONNECTING"
            var instance: Dictionary = ticket.get("instance", {}) if ticket.get("instance", {}) is Dictionary else {}
            var spawn: Dictionary = ticket.get("spawn", {}) if ticket.get("spawn", {}) is Dictionary else {}
            var position: Dictionary = spawn.get("position", {}) if spawn.get("position", {}) is Dictionary else {}
            var team_index := int(ticket.get("teamIndex", 0))
            var spawn_x := float(position.get("x", 0.0))
            var spawn_z := float(position.get("z", 0.0))
            if not instance.is_empty() and not spawn.is_empty():
                detail_label.text = "VEYRA ISLAND • TEAM %d • SPAWN %.1f, %.1f • OPENING SECURE MATCH CONNECTION…" % [team_index, spawn_x, spawn_z]
            else:
                detail_label.text = "Assignment %s received. Opening secure match connection…" % last_match_id
            if not last_match_id.begins_with("zs_"):
                reconnect_enabled = false
                status_label.text = "INVALID MATCH ASSIGNMENT"
                detail_label.text = "The matchmaking service returned an invalid match ID. Refresh status before trying again."
            else:
                _request_same_match_connection()
        "cancelled":
            queue_active = false
            poll_timer.stop()
            _stop_queue_feedback()
            status_label.text = "QUEUE CANCELLED"
            detail_label.text = "You have left matchmaking."
        "match_expired", "expired":
            queue_active = false
            poll_timer.stop()
            _stop_queue_feedback()
            reconnect_enabled = false
            reconnect_timer.stop()
            last_match_id = ""
            status_label.text = "MATCH ASSIGNMENT EXPIRED"
            detail_label.text = "The server confirms this match assignment is no longer available. Find a new match to continue."
        _:
            _stop_queue_feedback()
            # An unknown or incomplete status is not proof that an assigned match
            # has ended. Preserve the match ID so a transient/older server response
            # cannot erase a valid reconnect option.
            queue_active = false
            poll_timer.stop()
            if not last_match_id.is_empty():
                status_label.text = "MATCH ASSIGNMENT UNCONFIRMED"
                detail_label.text = "The server returned an unrecognized status. Your saved match assignment is preserved; refresh status or try reconnecting."
                _set_connection_stage("ASSIGNMENT CHECK INCOMPLETE")
            else:
                status_label.text = "NOT IN QUEUE"
                detail_label.text = "Choose a mode and region, then find a match."
    _refresh_controls()

func _is_session_expired_message(message: String) -> bool:
    var normalized := message.to_lower()
    return normalized.contains("session expired") or normalized.contains("sign in again") or normalized.contains("unauthorized") or normalized.contains("invalid session")

func _show_sign_in_required() -> void:
    _stop_auto_reconnect()
    status_label.text = "SIGN-IN REQUIRED"
    detail_label.text = "Your game session has expired. Open ACCOUNT and sign in again. Then return here and choose RECONNECT NOW to try your assigned match again."
    _refresh_controls()

func _on_request_failed(action: String, message: String) -> void:
    if action == "match_connect":
        var upper_message := message.to_upper()
        if upper_message.contains("RECONNECT_EXPIRED") or upper_message.contains("RECONNECT_LIMIT_REACHED") or upper_message.contains("MATCH_CLOSED"):
            _expire_reconnect_window("The server rejected this reconnect because the match is closed or its reconnect allowance has ended.")
            return
    if action == "squad" or action == "squad_action":
        squad_status_label.text = _friendly_squad_message(message)
        squad_ready_button.disabled = false
        squad_create_button.disabled = false
        squad_invite_button.disabled = false
        squad_remove_button.disabled = false
        squad_leave_button.disabled = false
        if action == "squad" and queue_recovery_pending:
            _restore_saved_queue_status()
        return
    if action != "matchmaking" and action != "match_connect":
        return
    if _is_session_expired_message(message) or (is_instance_valid(backend) and not backend.has_valid_session()):
        _show_sign_in_required()
        return
    if action == "match_connect" and reconnect_enabled and not match_finished:
        _set_connection_stage("CONNECTION FAILED • RETRY SCHEDULED")
        status_label.text = "RECONNECT ATTEMPT FAILED"
        detail_label.text = message
        _schedule_reconnect()
        return
    if action == "matchmaking":
        queue_active = false
        poll_timer.stop()
        _stop_queue_feedback()
    status_label.text = "MATCHMAKING ERROR" if action == "matchmaking" else "MATCH CONNECTION ERROR"
    detail_label.text = _friendly_matchmaking_message(message) if action == "matchmaking" else message
    _refresh_controls()

func _friendly_squad_message(message: String) -> String:
    var normalized := message.to_lower()
    if normalized.contains("leader_only") or normalized.contains("only the squad leader"):
        return "Only the squad leader can invite or remove squad members."
    if normalized.contains("member_not_found") or normalized.contains("not in your squad"):
        return "That username is not a member of your current squad. Refresh the roster and check the spelling."
    if normalized.contains("squad_full") or normalized.contains("four players"):
        return "Your squad is full. Remove a member before inviting another player."
    if normalized.contains("already_in_squad") or normalized.contains("leave your current squad"):
        return "You are already in a squad. Leave it before accepting another invitation."
    if normalized.contains("session expired") or normalized.contains("unauthorized"):
        return "Your sign-in session expired. Open ACCOUNT and sign in again."
    return message

func _friendly_matchmaking_message(message: String) -> String:
    var normalized := message.to_lower()
    if normalized.contains("every squad member") or normalized.contains("squad_not_ready"):
        return "Your squad is not ready yet. Ask every member to set READY, then refresh the squad roster and try again."
    if normalized.contains("only your squad leader") or normalized.contains("squad_leader_required"):
        return "Only the squad leader can start party matchmaking. Ask your leader to press FIND MATCH."
    if normalized.contains("too many players") or normalized.contains("party_too_large"):
        return "Your squad is larger than this mode allows. Adjust the squad size before searching."
    if normalized.contains("already in another squad") or normalized.contains("already_in_squad"):
        return "A squad member is already in another squad. That player must leave it before joining this party."
    if normalized.contains("squad") and (normalized.contains("full") or normalized.contains("squad_full")):
        return "Your squad is full. Remove or leave a member before inviting another player."
    if normalized.contains("session expired") or normalized.contains("unauthorized"):
        return "Your sign-in session expired. Open ACCOUNT, sign in again, and retry matchmaking."
    return message

func _on_match_instance_connecting() -> void:
    _set_connection_stage("2/3 • OPENING SECURE SOCKET")
    status_label.text = "CONNECTING TO MATCH INSTANCE"
    detail_label.text = "Secure connection grant accepted. Reopening your live match."
    _refresh_controls()

func _on_match_instance_connected(details: Dictionary) -> void:
    _set_connection_stage("3/3 • MATCH STATE RECEIVED")
    reconnect_timer.stop()
    reconnect_attempt = 0
    reconnect_deadline_unix_ms = 0
    reconnect_enabled = true
    status_label.text = "CONNECTED TO MATCH INSTANCE"
    var player: Dictionary = details.get("player", {}) if details.get("player", {}) is Dictionary else {}
    detail_label.text = "Player: %s • Match state restored by server." % str(player.get("playerRef", "Survivor"))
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
    _set_connection_stage("DISCONNECTED")
    status_label.text = "MATCH CONNECTION CLOSED"
    detail_label.text = "Connection code: %d • %s" % [code, reason]
    if code != 1000 and reconnect_enabled and not match_finished:
        reconnect_deadline_unix_ms = _current_time_ms() + SERVER_RECONNECT_GRACE_SECONDS * 1000
        _schedule_reconnect()
    else:
        _refresh_controls()

func _on_match_results_received(_results: Dictionary) -> void:
    _set_connection_stage("MATCH COMPLETE")
    match_finished = true
    reconnect_deadline_unix_ms = 0
    terminal_match_id = last_match_id
    _save_terminal_match_id()
    _stop_auto_reconnect()
    if is_instance_valid(backend):
        backend.close_match_instance()
    status_label.text = "MATCH COMPLETE"
    detail_label.text = "Results received. Reconnect is disabled for this match."

func _current_time_ms() -> int:
    if is_instance_valid(backend) and backend.has_method("get_server_time_ms"):
        return int(backend.get_server_time_ms())
    return int(Time.get_unix_time_from_system() * 1000.0)

func _expire_reconnect_window(message: String) -> void:
    terminal_match_id = last_match_id
    _save_terminal_match_id()
    reconnect_deadline_unix_ms = 0
    _stop_auto_reconnect()
    match_finished = true
    last_match_id = ""
    if is_instance_valid(backend):
        backend.close_match_instance()
    _set_connection_stage("MATCH CLOSED")
    status_label.text = "RECONNECT WINDOW CLOSED"
    detail_label.text = message + " Return to the lobby to find another match."
    _refresh_controls()

func return_to_lobby() -> void:
    if not last_match_id.is_empty():
        terminal_match_id = last_match_id
        _save_terminal_match_id()
    reconnect_deadline_unix_ms = 0
    _stop_auto_reconnect()
    queue_active = false
    queue_recovery_pending = false
    matchmaking_countdown_active = false
    if is_instance_valid(poll_timer):
        poll_timer.stop()
    if is_instance_valid(matchmaking_countdown_timer):
        matchmaking_countdown_timer.stop()
    _stop_queue_feedback()
    last_match_id = ""
    match_finished = false
    if is_instance_valid(backend):
        backend.close_match_instance()
    status_label.text = "LOBBY • READY"
    detail_label.text = "Your match is closed. Choose a mode and region when you are ready for another match."
    _set_connection_stage("LOBBY")
    _refresh_controls()

func _on_session_created(_token: String, _expires_at: int) -> void:
    if is_instance_valid(backend):
        queue_recovery_pending = true
        backend.get_squad()
        if is_instance_valid(squad_auto_refresh_timer):
            squad_auto_refresh_timer.start()
    status_label.text = "RESTORING MATCHMAKING STATUS"
    detail_label.text = "Checking whether your previous queue or match assignment is still active."
    _refresh_controls()

func _refresh_controls() -> void:
    var readiness_message := _party_readiness_message()
    var ready_to_search: bool = is_instance_valid(backend) and backend.is_configured() and backend.has_valid_session()
    var request_busy: bool = is_instance_valid(backend) and backend.is_busy()
    var has_match := not last_match_id.is_empty()
    var connected: bool = is_instance_valid(backend) and backend.is_match_connected()
    var connecting: bool = is_instance_valid(backend) and backend.is_match_connecting()
    mode_select.disabled = queue_active or request_busy or has_match
    region_select.disabled = queue_active or request_busy or has_match
    join_button.disabled = not matchmaking_countdown_active and (not ready_to_search or queue_active or request_busy or has_match or not readiness_message.is_empty())
    join_button.text = "CANCEL COUNTDOWN" if matchmaking_countdown_active else "FIND MATCH"
    join_button.tooltip_text = "Cancel the 5-second countdown" if matchmaking_countdown_active else (readiness_message if not readiness_message.is_empty() else "Find a match")
    leave_button.disabled = not queue_active or request_busy
    refresh_button.disabled = not queue_active or request_busy
    connect_button.disabled = not has_match or request_busy or connected or connecting or reconnect_timer.time_left > 0.0
    connect_button.text = "RECONNECT NOW" if has_match and not connected else "CONNECT TO MATCH"
    stop_reconnect_button.visible = reconnect_enabled and not match_finished
    stop_reconnect_button.disabled = not reconnect_enabled
