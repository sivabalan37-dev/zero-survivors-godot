extends Control
## Friends hub with online presence and leader-only quick squad invites.
var backend: Node
var search_input: LineEdit
var search_results: VBoxContainer
var friends_list: VBoxContainer
var friends_presence_summary: Label
var incoming_list: VBoxContainer
var outgoing_list: VBoxContainer
var status_label: Label
var search_button: Button
var refresh_button: Button
var squad_is_leader := false

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_ui()
    if is_instance_valid(backend):
        backend.friends_overview_received.connect(_on_friends_received)
        backend.friend_search_received.connect(_on_search_received)
        backend.friend_action_completed.connect(_on_friend_action)
        backend.request_failed.connect(_on_request_failed)
        backend.squad_overview_received.connect(_on_squad_overview_received)
        backend.squad_action_completed.connect(_on_squad_action_completed)
        if backend.has_valid_session():
            backend.get_squad()

func _build_ui() -> void:
    var shade := ColorRect.new()
    shade.color = Color(0.006, 0.014, 0.028, 0.96)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-570, -325)
    panel.size = Vector2(1140, 650)
    add_child(panel)

    var root := VBoxContainer.new()
    root.add_theme_constant_override("separation", 9)
    panel.add_child(root)

    var header := HBoxContainer.new()
    root.add_child(header)
    var title := Label.new()
    title.text = "ZERO SURVIVORS  •  FRIENDS"
    title.add_theme_font_size_override("font_size", 24)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    refresh_button = Button.new()
    refresh_button.text = "REFRESH"
    refresh_button.pressed.connect(refresh_friends)
    header.add_child(refresh_button)
    var close := Button.new()
    close.text = "CLOSE"
    close.pressed.connect(func(): visible = false)
    header.add_child(close)

    var search_row := HBoxContainer.new()
    root.add_child(search_row)
    search_input = LineEdit.new()
    search_input.placeholder_text = "Search username (at least 3 characters)"
    search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    search_input.max_length = 20
    search_row.add_child(search_input)
    search_button = Button.new()
    search_button.text = "SEARCH PLAYERS"
    search_button.pressed.connect(_search)
    search_row.add_child(search_button)

    var columns := HBoxContainer.new()
    columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
    columns.add_theme_constant_override("separation", 14)
    root.add_child(columns)

    var left := VBoxContainer.new()
    left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    left.size_flags_vertical = Control.SIZE_EXPAND_FILL
    columns.add_child(left)
    _add_section_title(left, "SEARCH RESULTS")
    search_results = _add_scroll_list(left)

    var middle := VBoxContainer.new()
    middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
    columns.add_child(middle)
    _add_section_title(middle, "MY FRIENDS")
    friends_presence_summary = Label.new()
    friends_presence_summary.text = "PRESENCE • WAITING FOR SERVER"
    friends_presence_summary.add_theme_font_size_override("font_size", 11)
    middle.add_child(friends_presence_summary)
    friends_list = _add_scroll_list(middle)

    var right := VBoxContainer.new()
    right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    right.size_flags_vertical = Control.SIZE_EXPAND_FILL
    columns.add_child(right)
    _add_section_title(right, "INCOMING REQUESTS")
    incoming_list = _add_scroll_list(right)
    _add_section_title(right, "SENT REQUESTS")
    outgoing_list = _add_scroll_list(right)

    status_label = Label.new()
    status_label.text = "Search for players by their exact username or username prefix."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    root.add_child(status_label)

func _add_section_title(parent: VBoxContainer, value: String) -> void:
    var label := Label.new()
    label.text = value
    label.add_theme_font_size_override("font_size", 15)
    parent.add_child(label)

func _add_scroll_list(parent: VBoxContainer) -> VBoxContainer:
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(scroll)
    var list := VBoxContainer.new()
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    list.add_theme_constant_override("separation", 6)
    scroll.add_child(list)
    return list

func _clear_list(list: VBoxContainer) -> void:
    for child in list.get_children():
        child.queue_free()

func _add_empty(list: VBoxContainer, message: String) -> void:
    var label := Label.new()
    label.text = message
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    list.add_child(label)

func refresh_friends() -> void:
    if not is_instance_valid(backend):
        status_label.text = "Game server is unavailable."
        return
    refresh_button.disabled = true
    status_label.text = "Loading friends and requests…"
    backend.get_friends()

func _search() -> void:
    if not is_instance_valid(backend):
        return
    var term := search_input.text.strip_edges()
    if term.length() < 3:
        status_label.text = "Enter at least 3 characters to search."
        return
    search_button.disabled = true
    status_label.text = "Searching player usernames…"
    backend.search_friends(term)

func _on_search_received(result: Dictionary) -> void:
    search_button.disabled = false
    _clear_list(search_results)
    var players: Array = result.get("players", []) if result.get("players", []) is Array else []
    for value in players:
        if not value is Dictionary:
            continue
        var username := str(value.get("username", ""))
        var row := HBoxContainer.new()
        search_results.add_child(row)
        var name := Label.new()
        name.text = username
        name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(name)
        var add := Button.new()
        add.text = "ADD"
        add.pressed.connect(func(): backend.send_friend_request(username))
        row.add_child(add)
    if players.is_empty():
        _add_empty(search_results, "No matching players.")
    status_label.text = "Search complete."

func _on_friends_received(result: Dictionary) -> void:
    refresh_button.disabled = false
    _clear_list(friends_list)
    _clear_list(incoming_list)
    _clear_list(outgoing_list)
    var friends: Array = result.get("friends", []) if result.get("friends", []) is Array else []
    var incoming: Array = result.get("incomingRequests", []) if result.get("incomingRequests", []) is Array else []
    var outgoing: Array = result.get("outgoingRequests", []) if result.get("outgoingRequests", []) is Array else []
    var online_count := 0
    for friend in friends:
        if friend is Dictionary and bool(friend.get("online", false)):
            online_count += 1
    friends_presence_summary.text = "● %d ONLINE NOW    ○ %d OFFLINE" % [online_count, friends.size() - online_count]
    friends_presence_summary.add_theme_color_override("font_color", Color("#8FE3B0"))

    friends.sort_custom(func(a: Variant, b: Variant) -> bool:
        if not a is Dictionary:
            return false
        if not b is Dictionary:
            return true
        var a_online := bool(a.get("online", false))
        var b_online := bool(b.get("online", false))
        if a_online != b_online:
            return a_online
        return str(a.get("username", "")).to_lower() < str(b.get("username", "")).to_lower()
    )

    for value in friends:
        if not value is Dictionary:
            continue
        var row := HBoxContainer.new()
        friends_list.add_child(row)
        var name := Label.new()
        name.text = str(value.get("username", "PLAYER"))
        name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(name)
        var presence := Label.new()
        var is_online := bool(value.get("online", false))
        presence.text = "● ONLINE NOW" if is_online else "○ OFFLINE"
        presence.add_theme_font_size_override("font_size", 11)
        presence.add_theme_color_override("font_color", Color("#72D69A") if is_online else Color("#8995A3"))
        presence.tooltip_text = "Online according to the latest server presence update." if is_online else "Not currently connected according to server presence."
        row.add_child(presence)
        if squad_is_leader:
            var invite := Button.new()
            invite.text = "INVITE TO SQUAD"
            invite.pressed.connect(func(): _invite_friend_to_squad(str(value.get("username", "")), invite))
            row.add_child(invite)
    if friends.is_empty():
        _add_empty(friends_list, "No friends yet. Search and add players.")

    for value in incoming:
        if not value is Dictionary:
            continue
        var request_id := str(value.get("requestId", ""))
        var username := str(value.get("username", "PLAYER"))
        var row := VBoxContainer.new()
        incoming_list.add_child(row)
        var name := Label.new()
        name.text = username
        row.add_child(name)
        var actions := HBoxContainer.new()
        row.add_child(actions)
        var accept := Button.new()
        accept.text = "ACCEPT"
        accept.pressed.connect(func(): backend.respond_friend_request(request_id, true))
        actions.add_child(accept)
        var decline := Button.new()
        decline.text = "DECLINE"
        decline.pressed.connect(func(): backend.respond_friend_request(request_id, false))
        actions.add_child(decline)
    if incoming.is_empty():
        _add_empty(incoming_list, "No incoming requests.")

    for value in outgoing:
        if not value is Dictionary:
            continue
        var row := Label.new()
        row.text = str(value.get("username", "PLAYER")) + " • PENDING"
        outgoing_list.add_child(row)
    if outgoing.is_empty():
        _add_empty(outgoing_list, "No sent requests.")

    status_label.text = "Friends synced • online status updates from server presence."

func _invite_friend_to_squad(username: String, button: Button) -> void:
    if not squad_is_leader:
        status_label.text = "Only the squad leader can invite friends."
        return
    if not is_instance_valid(backend) or not backend.has_valid_session() or backend.is_busy():
        status_label.text = "Sign in and wait for the current server request to finish."
        return
    button.disabled = true
    status_label.text = "Sending squad invitation to %s…" % username
    backend.invite_squad_friend(username)

func _on_squad_overview_received(result: Dictionary) -> void:
    var squad: Dictionary = result.get("squad", {}) if result.get("squad", {}) is Dictionary else {}
    squad_is_leader = not squad.is_empty() and bool(squad.get("isLeader", false))
    if is_instance_valid(friends_list):
        refresh_friends()

func _on_squad_action_completed(result: Dictionary) -> void:
    if bool(result.get("sent", false)):
        status_label.text = "Squad invitation sent. Your friend can accept it from their squad panel."

func _on_friend_action(result: Dictionary) -> void:
    status_label.text = "Friend request updated."
    refresh_button.disabled = false

func _on_request_failed(action: String, message: String) -> void:
    if action == "friends":
        refresh_button.disabled = false
    elif action == "friend_search":
        search_button.disabled = false
    elif action == "friend_action":
        refresh_button.disabled = false
    else:
        return
    status_label.text = message
