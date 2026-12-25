extends Control
## Landscape mission board. Progress is displayed only from the authenticated server.
var backend: Node
var mission_list: VBoxContainer
var status_label: Label
var refresh_button: Button

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_ui()
    if is_instance_valid(backend):
        backend.missions_received.connect(_on_missions_received)
        backend.mission_claim_completed.connect(_on_mission_claim_completed)
        backend.request_failed.connect(_on_request_failed)

func _build_ui() -> void:
    var shade := ColorRect.new()
    shade.color = Color(0.008, 0.018, 0.032, 0.92)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-500, -300)
    panel.size = Vector2(1000, 600)
    add_child(panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    panel.add_child(column)

    var header := HBoxContainer.new()
    column.add_child(header)
    var title := Label.new()
    title.text = "ZERO SURVIVORS  •  MISSION BOARD"
    title.add_theme_font_size_override("font_size", 25)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)

    refresh_button = Button.new()
    refresh_button.text = "REFRESH"
    refresh_button.pressed.connect(refresh_missions)
    header.add_child(refresh_button)

    var close := Button.new()
    close.text = "CLOSE"
    close.pressed.connect(func(): visible = false)
    header.add_child(close)

    var note := Label.new()
    note.text = "Complete missions to earn Gold Coins. Progress and rewards are verified by the game server."
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(note)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(scroll)
    mission_list = VBoxContainer.new()
    mission_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(mission_list)

    status_label = Label.new()
    status_label.text = "Sign in, then refresh to load missions."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(status_label)

func refresh_missions() -> void:
    if not is_instance_valid(backend):
        status_label.text = "Game server is unavailable."
        return
    refresh_button.disabled = true
    status_label.text = "Loading missions from the secure game server…"
    backend.get_missions()

func _on_missions_received(result: Dictionary) -> void:
    refresh_button.disabled = false
    for child in mission_list.get_children():
        child.queue_free()
    var missions: Array = result.get("missions", []) if result.get("missions", []) is Array else []
    for value in missions:
        if not value is Dictionary:
            continue
        var mission: Dictionary = value
        var row := PanelContainer.new()
        mission_list.add_child(row)
        var line := HBoxContainer.new()
        line.add_theme_constant_override("separation", 14)
        row.add_child(line)
        var details := VBoxContainer.new()
        details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        line.add_child(details)
        var heading := Label.new()
        heading.text = "%s  •  %s" % [
            str(mission.get("title", "Mission")),
            str(mission.get("category", "daily")).to_upper()
        ]
        heading.add_theme_font_size_override("font_size", 18)
        details.add_child(heading)
        var description := Label.new()
        description.text = str(mission.get("description", ""))
        description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        details.add_child(description)
        var target := Label.new()
        target.text = "PROGRESS  %s / %s" % [
            str(mission.get("progress", 0)),
            str(mission.get("target", 0))
        ]
        details.add_child(target)
        var reward := Label.new()
        reward.text = "+%s GOLD COINS" % str(mission.get("rewardGoldCoins", 0))
        reward.add_theme_font_size_override("font_size", 17)
        line.add_child(reward)
        var claim := Button.new()
        claim.text = "CLAIMED" if bool(mission.get("claimed", false)) else ("CLAIM" if bool(mission.get("claimable", false)) else "LOCKED")
        claim.disabled = not bool(mission.get("claimable", false))
        claim.pressed.connect(_claim_mission.bind(str(mission.get("id", ""))))
        line.add_child(claim)
    if missions.is_empty():
        var empty := Label.new()
        empty.text = "No missions are currently available."
        mission_list.add_child(empty)
    var enabled := bool(result.get("progressEnabled", false))
    status_label.text = str(result.get("progressMessage", "Missions synced.")) if not enabled else "Missions synced. Progress is server verified."

func _claim_mission(mission_id: String) -> void:
    if mission_id.is_empty() or not is_instance_valid(backend):
        return
    status_label.text = "Claiming verified reward…"
    for child in mission_list.get_children():
        for button in child.find_children("*", "Button", true, false):
            button.disabled = true
    backend.claim_mission_reward(mission_id)

func _on_mission_claim_completed(result: Dictionary) -> void:
    var amount := int(result.get("rewardGoldCoins", 0))
    status_label.text = "Reward credited: +%d Gold Coins." % amount

func _on_request_failed(action: String, message: String) -> void:
    if action == "missions" or action == "mission_claim":
        refresh_button.disabled = false
        status_label.text = message
        if action == "mission_claim":
            refresh_missions()
