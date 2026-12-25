extends Control
## Lightweight, team-only text chat. Messages are delivered by the match server.
var backend: Node
var toggle_button: Button
var panel: PanelContainer
var message_list: VBoxContainer
var message_input: LineEdit
var status_label: Label
var recent_messages: Array[Dictionary] = []

func _ready() -> void:
    _build_ui()

func _build_ui() -> void:
    toggle_button = Button.new()
    toggle_button.text = "TEAM CHAT"
    toggle_button.anchor_left = 0.0
    toggle_button.anchor_right = 0.0
    toggle_button.anchor_top = 1.0
    toggle_button.anchor_bottom = 1.0
    toggle_button.offset_left = 14
    toggle_button.offset_right = 142
    toggle_button.offset_top = -62
    toggle_button.offset_bottom = -14
    toggle_button.z_index = 30
    toggle_button.pressed.connect(_toggle_panel)
    add_child(toggle_button)

    panel = PanelContainer.new()
    panel.anchor_left = 0.0
    panel.anchor_right = 0.0
    panel.anchor_top = 1.0
    panel.anchor_bottom = 1.0
    panel.offset_left = 14
    panel.offset_right = 360
    panel.offset_top = -330
    panel.offset_bottom = -72
    panel.z_index = 29
    panel.visible = false
    add_child(panel)

    var layout := VBoxContainer.new()
    panel.add_child(layout)
    var title := Label.new()
    title.text = "SQUAD TEAM CHAT"
    title.add_theme_font_size_override("font_size", 16)
    layout.add_child(title)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    layout.add_child(scroll)
    message_list = VBoxContainer.new()
    message_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(message_list)

    var entry := HBoxContainer.new()
    layout.add_child(entry)
    message_input = LineEdit.new()
    message_input.placeholder_text = "Message teammates (120 chars)"
    message_input.max_length = 120
    message_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    message_input.text_submitted.connect(_send_message)
    entry.add_child(message_input)
    var send := Button.new()
    send.text = "SEND"
    send.pressed.connect(func(): _send_message(message_input.text))
    entry.add_child(send)
    status_label = Label.new()
    status_label.text = "Only your current team receives these messages."
    status_label.add_theme_font_size_override("font_size", 11)
    layout.add_child(status_label)

func _toggle_panel() -> void:
    panel.visible = not panel.visible
    if panel.visible:
        message_input.grab_focus()

func _send_message(value: String) -> void:
    if not is_instance_valid(backend):
        status_label.text = "Match connection unavailable."
        return
    if backend.send_team_chat_message(value):
        message_input.clear()
        status_label.text = "Message sent to your team."
    else:
        status_label.text = "Connect to a live match; messages are limited to 120 characters."

func add_message(message: Dictionary) -> void:
    var sender := str(message.get("playerRef", "TEAMMATE"))
    var body := str(message.get("text", ""))
    if body.is_empty():
        return
    recent_messages.append({"sender": sender, "text": body})
    while recent_messages.size() > 12:
        recent_messages.pop_front()
    for child in message_list.get_children():
        child.queue_free()
    for item in recent_messages:
        var label := Label.new()
        label.text = "%s: %s" % [str(item.sender), str(item.text)]
        label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        message_list.add_child(label)
