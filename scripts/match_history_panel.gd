extends Control
## Landscape match history. All rows are loaded from the authenticated server.
var backend: Node
var history_list: VBoxContainer
var status_label: Label
var refresh_button: Button

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_ui()
    if is_instance_valid(backend):
        backend.match_history_received.connect(_on_history_received)
        backend.request_failed.connect(_on_request_failed)

func _build_ui() -> void:
    var shade := ColorRect.new()
    shade.color = Color(0.008, 0.018, 0.032, 0.94)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-520, -310)
    panel.size = Vector2(1040, 620)
    add_child(panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    panel.add_child(column)

    var header := HBoxContainer.new()
    column.add_child(header)
    var title := Label.new()
    title.text = "ZERO SURVIVORS  •  MATCH HISTORY"
    title.add_theme_font_size_override("font_size", 24)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)

    refresh_button = Button.new()
    refresh_button.text = "REFRESH"
    refresh_button.pressed.connect(refresh_history)
    header.add_child(refresh_button)

    var close := Button.new()
    close.text = "CLOSE"
    close.pressed.connect(func(): visible = false)
    header.add_child(close)

    var note := Label.new()
    note.text = "Your latest 25 completed matches • server-verified results only"
    column.add_child(note)

    var headings := HBoxContainer.new()
    headings.add_theme_constant_override("separation", 12)
    for heading_text in ["RESULT / DATE", "PLACE", "KILLS", "DAMAGE", "SURVIVAL"]:
        var heading := Label.new()
        heading.text = heading_text
        heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        heading.add_theme_font_size_override("font_size", 12)
        headings.add_child(heading)
    column.add_child(headings)
    column.add_child(HSeparator.new())

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(scroll)
    history_list = VBoxContainer.new()
    history_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    history_list.add_theme_constant_override("separation", 7)
    scroll.add_child(history_list)

    status_label = Label.new()
    status_label.text = "Sign in, then refresh to load your match history."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(status_label)

func refresh_history() -> void:
    if not is_instance_valid(backend):
        status_label.text = "Game server is unavailable."
        return
    refresh_button.disabled = true
    status_label.text = "Loading verified match history…"
    backend.get_match_history()

func _on_history_received(result: Dictionary) -> void:
    refresh_button.disabled = false
    for child in history_list.get_children():
        child.queue_free()
    var matches: Array = result.get("matches", []) if result.get("matches", []) is Array else []
    for value in matches:
        if not value is Dictionary:
            continue
        var match: Dictionary = value
        var row := PanelContainer.new()
        history_list.add_child(row)
        var line := HBoxContainer.new()
        line.add_theme_constant_override("separation", 12)
        row.add_child(line)

        var result_label := Label.new()
        var date_value := int(match.get("completedAt", 0))
        var date_text := "DATE UNKNOWN"
        if date_value > 0:
            var date_parts := Time.get_datetime_dict_from_unix_time(int(date_value / 1000))
            date_text = "%04d-%02d-%02d  %02d:%02d" % [
                int(date_parts.get("year", 0)),
                int(date_parts.get("month", 0)),
                int(date_parts.get("day", 0)),
                int(date_parts.get("hour", 0)),
                int(date_parts.get("minute", 0))
            ]
        result_label.text = ("VICTORY" if bool(match.get("winner", false)) else "MATCH COMPLETE") + "\n" + date_text
        result_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        result_label.add_theme_font_size_override("font_size", 12)
        line.add_child(result_label)

        _add_value(line, "#%d" % int(match.get("placement", 0)))
        _add_value(line, str(int(match.get("kills", 0))))
        _add_value(line, "%.0f" % float(match.get("damageDealt", 0.0)))
        var seconds := int(match.get("survivalSeconds", 0))
        _add_value(line, "%d:%02d" % [seconds / 60, seconds % 60])

    if matches.is_empty():
        var empty := Label.new()
        empty.text = "No completed online matches found yet."
        history_list.add_child(empty)
    status_label.text = str(result.get("message", "Match history synced."))

func _add_value(parent: HBoxContainer, value: String) -> void:
    var label := Label.new()
    label.text = value
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 14)
    parent.add_child(label)

func _on_request_failed(action: String, message: String) -> void:
    if action == "match_history":
        refresh_button.disabled = false
        status_label.text = message
