extends Control
## Four-player squad lobby; all membership and ready changes are server-authoritative.
const EMOTE_PREVIEW_SCRIPT := preload("res://scripts/emote_preview_stage.gd")
var backend: Node
var members_list: VBoxContainer
var invites_list: VBoxContainer
var invite_input: LineEdit
var invite_button: Button
var ready_button: Button
var create_button: Button
var leave_button: Button
var start_match_button: Button
var status_label: Label
var emote_preview_stage: Control
var leader_mode := false
var self_ready := false
var squad_exists := false
const AUTO_SYNC_INTERVAL := 30.0
var auto_sync_remaining := AUTO_SYNC_INTERVAL
var panel_was_visible := false

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    set_process(true)
    _build_ui()
    if is_instance_valid(backend):
        backend.squad_overview_received.connect(_on_squad_received)
        backend.squad_action_completed.connect(_on_squad_action)
        backend.matchmaking_ticket_updated.connect(_on_matchmaking_ticket_updated)
        backend.request_failed.connect(_on_request_failed)
        if backend.has_signal("squad_live_event_received"):
            backend.squad_live_event_received.connect(_on_squad_live_event)
        if backend.has_signal("squad_invite_received"):
            backend.squad_invite_received.connect(_on_squad_invite_received)
        if backend.has_signal("squad_live_connection_changed"):
            backend.squad_live_connection_changed.connect(_on_squad_live_connection_changed)

func _build_ui() -> void:
    var shade := ColorRect.new()
    shade.color = Color(0.006, 0.014, 0.028, 0.96)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-560, -320)
    panel.size = Vector2(1120, 640)
    add_child(panel)

    var root := VBoxContainer.new()
    root.add_theme_constant_override("separation", 10)
    panel.add_child(root)

    var header := HBoxContainer.new()
    root.add_child(header)
    var title := Label.new()
    title.text = "ZERO SURVIVORS  •  SQUAD HUB"
    title.add_theme_font_size_override("font_size", 23)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    var close := Button.new()
    close.text = "CLOSE"
    close.pressed.connect(func(): visible = false)
    header.add_child(close)

    var summary := Label.new()
    summary.text = "Build a team of up to four players. Member loadouts and invitations auto-sync while this panel is open."
    summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    root.add_child(summary)
    root.add_child(HSeparator.new())

    var columns := HBoxContainer.new()
    columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
    columns.add_theme_constant_override("separation", 20)
    root.add_child(columns)

    var left := VBoxContainer.new()
    left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    left.size_flags_vertical = Control.SIZE_EXPAND_FILL
    columns.add_child(left)
    var member_title := Label.new()
    member_title.text = "SQUAD MEMBERS  •  4 MAX"
    member_title.add_theme_font_size_override("font_size", 17)
    left.add_child(member_title)
    members_list = VBoxContainer.new()
    members_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    members_list.add_theme_constant_override("separation", 9)
    left.add_child(members_list)
    emote_preview_stage = EMOTE_PREVIEW_SCRIPT.new()
    left.add_child(emote_preview_stage)

    var controls := HBoxContainer.new()
    left.add_child(controls)
    create_button = Button.new()
    create_button.text = "CREATE SQUAD"
    create_button.pressed.connect(func(): backend.create_squad())
    controls.add_child(create_button)
    ready_button = Button.new()
    ready_button.text = "READY UP"
    ready_button.pressed.connect(_toggle_ready)
    controls.add_child(ready_button)
    start_match_button = Button.new()
    start_match_button.text = "FIND SQUAD MATCH"
    start_match_button.pressed.connect(_start_squad_match)
    controls.add_child(start_match_button)
    leave_button = Button.new()
    leave_button.text = "LEAVE"
    leave_button.pressed.connect(func(): backend.leave_squad())
    controls.add_child(leave_button)

    var right := VBoxContainer.new()
    right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    right.size_flags_vertical = Control.SIZE_EXPAND_FILL
    columns.add_child(right)
    var invite_title := Label.new()
    invite_title.text = "INVITE A FRIEND"
    invite_title.add_theme_font_size_override("font_size", 17)
    right.add_child(invite_title)
    var invite_row := HBoxContainer.new()
    right.add_child(invite_row)
    invite_input = LineEdit.new()
    invite_input.placeholder_text = "Friend username"
    invite_input.max_length = 20
    invite_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    invite_row.add_child(invite_input)
    invite_button = Button.new()
    invite_button.text = "INVITE"
    invite_button.pressed.connect(func(): backend.invite_squad_friend(invite_input.text.strip_edges()))
    invite_row.add_child(invite_button)

    var incoming_title := Label.new()
    incoming_title.text = "SQUAD INVITATIONS"
    incoming_title.add_theme_font_size_override("font_size", 17)
    right.add_child(incoming_title)
    invites_list = VBoxContainer.new()
    invites_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    invites_list.add_theme_constant_override("separation", 8)
    right.add_child(invites_list)

    status_label = Label.new()
    status_label.text = "Sign in to create a squad or accept an invitation."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    root.add_child(status_label)

    var note := Label.new()
    note.text = "Squad matchmaking launch will be enabled after party-aware matchmaking is connected."
    note.add_theme_font_size_override("font_size", 12)
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    root.add_child(note)

func refresh_squad() -> void:
    auto_sync_remaining = AUTO_SYNC_INTERVAL
    if is_instance_valid(backend) and backend.has_method("has_valid_session") and backend.has_valid_session():
        backend.get_squad()

func _process(delta: float) -> void:
    if not visible:
        if panel_was_visible and is_instance_valid(backend) and backend.has_method("close_squad_live"):
            backend.close_squad_live()
        panel_was_visible = false
        return
    if not panel_was_visible:
        panel_was_visible = true
    if not is_instance_valid(backend):
        return
    if not backend.has_method("has_valid_session") or not backend.has_valid_session():
        return
    # The backend client uses one shared HTTPRequest. Wait for it to become idle
    # before polling, so automatic sync never competes with an invite/ready action.
    if not backend.has_method("is_busy") or backend.is_busy():
        return
    auto_sync_remaining -= delta
    if auto_sync_remaining <= 0.0:
        auto_sync_remaining = AUTO_SYNC_INTERVAL
        backend.get_squad()

func _start_squad_match() -> void:
    if not squad_exists or not leader_mode or not is_instance_valid(backend):
        return
    # The Worker independently verifies leader identity, party capacity and every
    # member's READY state; this UI gate is only an early usability check.
    backend.join_matchmaking("squad", "asia")
    status_label.text = "REQUESTING SQUAD MATCH • SERVER CHECKING READINESS…"

func _on_matchmaking_ticket_updated(ticket: Dictionary) -> void:
    var ticket_status := str(ticket.get("status", "unknown")).to_upper()
    if ticket_status == "QUEUED":
        status_label.text = "SQUAD QUEUED • POSITION %s" % str(ticket.get("position", "…"))
    elif ticket_status == "MATCHED":
        status_label.text = "MATCH RESERVED • CONNECTING WHEN THE MATCH RUNTIME IS AVAILABLE."
    else:
        status_label.text = "SQUAD MATCH • %s" % ticket_status

func _toggle_ready() -> void:
    if squad_exists and is_instance_valid(backend):
        backend.set_squad_ready(not self_ready)

func _clear(list: VBoxContainer) -> void:
    for child in list.get_children():
        child.queue_free()

func _on_squad_received(result: Dictionary) -> void:
    _clear(members_list)
    _clear(invites_list)
    var squad: Dictionary = result.get("squad", {}) if result.get("squad", {}) is Dictionary else {}
    var invites: Array = result.get("incomingInvites", []) if result.get("incomingInvites", []) is Array else []
    squad_exists = not squad.is_empty()
    leader_mode = bool(squad.get("isLeader", false))
    self_ready = false

    if squad_exists:
        var members: Array = squad.get("members", []) if squad.get("members", []) is Array else []
        for member in members:
            if not member is Dictionary:
                continue
            var username := str(member.get("username", "PLAYER"))
            var is_self := bool(member.get("isSelf", false))
            var member_card := VBoxContainer.new()
            member_card.add_theme_constant_override("separation", 3)
            members_list.add_child(member_card)
            var row := HBoxContainer.new()
            member_card.add_child(row)
            var label := Label.new()
            var role := " • LEADER" if bool(member.get("isLeader", false)) else ""
            label.text = "%s%s" % [username, role]
            label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            row.add_child(label)

            var status_column := VBoxContainer.new()
            status_column.add_theme_constant_override("separation", 2)
            row.add_child(status_column)
            var is_online := bool(member.get("online", false))
            var connection := Label.new()
            connection.text = "● ONLINE" if is_online else "○ OFFLINE"
            connection.add_theme_font_size_override("font_size", 11)
            connection.add_theme_color_override("font_color", Color("#72D69A") if is_online else Color("#8995A3"))
            connection.tooltip_text = "Connection status from the latest squad server update."
            status_column.add_child(connection)

            var is_ready := bool(member.get("ready", false))
            var ready_status := Label.new()
            ready_status.text = "✓ READY" if is_ready else "— NOT READY"
            ready_status.add_theme_font_size_override("font_size", 11)
            ready_status.add_theme_color_override("font_color", Color("#72D69A") if is_ready else Color("#E2B86B"))
            status_column.add_child(ready_status)
            if is_self:
                self_ready = bool(member.get("ready", false))
            elif leader_mode:
                var kick := Button.new()
                kick.text = "REMOVE"
                kick.pressed.connect(func(): backend.remove_squad_member(username))
                row.add_child(kick)

            var character_id := str(member.get("characterId", "kael_vanguard"))
            var equipped_emotes: Array = member.get("equippedEmotes", []) if member.get("equippedEmotes", []) is Array else []
            var emote_row := HFlowContainer.new()
            emote_row.add_theme_constant_override("h_separation", 5)
            emote_row.add_theme_constant_override("v_separation", 3)
            member_card.add_child(emote_row)
            var valid_emotes := 0
            for entry in equipped_emotes:
                if not entry is Dictionary:
                    continue
                var slot := int(entry.get("slot", 0))
                var emote_id := str(entry.get("emoteId", ""))
                if slot < 1 or slot > 4 or emote_id not in ["royale_lucky_wave", "royale_diamond_salute"]:
                    continue
                var emote_button := Button.new()
                var emote_name := "WAVE" if emote_id == "royale_lucky_wave" else "SALUTE"
                emote_button.text = "SLOT %d  •  %s" % [slot, emote_name]
                emote_button.custom_minimum_size.x = 126
                emote_button.pressed.connect(_preview_squad_member.bind(username, character_id, emote_id))
                emote_row.add_child(emote_button)
                valid_emotes += 1
            if valid_emotes == 0:
                var no_emote := Label.new()
                no_emote.text = "NO ROYALE EMOTE EQUIPPED"
                no_emote.add_theme_font_size_override("font_size", 10)
                no_emote.add_theme_color_override("font_color", Color("#8995A3"))
                emote_row.add_child(no_emote)
        if members.is_empty():
            _add_empty(members_list, "Your squad is empty.")
    else:
        _add_empty(members_list, "Create a squad or accept an invitation.")

    for invite in invites:
        if not invite is Dictionary:
            continue
        var invite_id := str(invite.get("inviteId", ""))
        var from_name := str(invite.get("username", "PLAYER"))
        var row := VBoxContainer.new()
        invites_list.add_child(row)
        var label := Label.new()
        label.text = from_name + " invited you"
        row.add_child(label)
        var actions := HBoxContainer.new()
        row.add_child(actions)
        var accept := Button.new()
        accept.text = "ACCEPT"
        accept.pressed.connect(func(): backend.respond_squad_invite(invite_id, true))
        actions.add_child(accept)
        var decline := Button.new()
        decline.text = "DECLINE"
        decline.pressed.connect(func(): backend.respond_squad_invite(invite_id, false))
        actions.add_child(decline)
    if invites.is_empty():
        _add_empty(invites_list, "No pending invitations.")

    create_button.disabled = squad_exists
    ready_button.disabled = not squad_exists
    start_match_button.disabled = not squad_exists or not leader_mode
    ready_button.text = "NOT READY" if self_ready else "READY UP"
    leave_button.disabled = not squad_exists
    invite_button.disabled = not leader_mode
    invite_input.editable = leader_mode
    var member_count := squad.get("members", []).size() if squad_exists else 0
    if backend.is_squad_live_connected():
        status_label.text = "Squad synced • %d/4 members. • LIVE" % member_count
    else:
        status_label.text = "Squad synced • %d/4 members. • RECONNECTING" % member_count

func _preview_squad_member(username: String, character_id: String, emote_id: String) -> void:
    if is_instance_valid(emote_preview_stage):
        var shown: bool = emote_preview_stage.call("show_emote", character_id, emote_id, username)
        if shown:
            status_label.text = "Previewing %s's server-saved emote on this device." % username

func _add_empty(parent: VBoxContainer, message: String) -> void:
    var label := Label.new()
    label.text = message
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    parent.add_child(label)

func _on_squad_invite_received(event: Dictionary) -> void:
    var sender := str(event.get("fromUsername", "A player"))
    status_label.text = "NEW SQUAD INVITATION • %s" % sender
    refresh_squad()

func _on_squad_live_event(event: Dictionary) -> void:
    var reason := str(event.get("reason", "update")).to_upper()
    status_label.text = "SQUAD UPDATE • %s • REFRESHING" % reason
    # BackendClient serializes the authoritative GET behind any active request.

func _on_squad_live_connection_changed(connected: bool) -> void:
    if connected:
        status_label.text = "SQUAD LIVE • REAL-TIME UPDATES CONNECTED"
    elif squad_exists:
        status_label.text = "SQUAD • RECONNECTING LIVE UPDATES"

func _on_squad_action(_result: Dictionary) -> void:
    status_label.text = "Squad updated • syncing latest member loadouts…"
    # BackendClient automatically fetches the fresh squad response after actions.
    # Reset the poll interval here instead of starting a duplicate request.
    auto_sync_remaining = AUTO_SYNC_INTERVAL

func _on_request_failed(action: String, message: String) -> void:
    if action == "squad" or action == "squad_action" or action == "matchmaking":
        status_label.text = message
