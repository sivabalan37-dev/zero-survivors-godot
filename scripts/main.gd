extends Node3D

const PLAYER_SCRIPT := preload("res://scripts/player_controller.gd")
const JOYSTICK_SCRIPT := preload("res://scripts/virtual_joystick.gd")
const VEYRA_MAP_SCRIPT := preload("res://scripts/veyra_island.gd")
const PICKUP_SCRIPT := preload("res://scripts/item_pickup.gd")
const MATCH_RULES_SCRIPT := preload("res://scripts/match_rules.gd")
const BOT_SCRIPT := preload("res://scripts/bot_agent.gd")
const ACCOUNT_PANEL_SCRIPT := preload("res://scripts/account_panel.gd")
const BACKEND_SCRIPT := preload("res://scripts/backend_client.gd")
const MATCHMAKING_PANEL_SCRIPT := preload("res://scripts/matchmaking_panel.gd")

var player: CharacterBody3D
var status_label: Label
var timer_label: Label
var storm_label: Label
var elapsed := 0.0
var match_length := 600.0
var storm_radius := 95.0
var storm_visual: MeshInstance3D
var hud_layer: CanvasLayer
var inventory_label: Label
var inventory_panel: PanelContainer
var pickup_notice: Label
var notice_time := 0.0
var match_rules
var bot_count := 4
var account_panel
var backend_client: Node
var matchmaking_panel

func _ready() -> void:
    _build_world()
    _build_match_rules()
    _build_player()
    _build_hud()
    _build_touch_controls()
    _build_pickups()
    _build_bots()
    _build_inventory_ui()
    _build_backend_client()
    _build_account_panel()
    _build_matchmaking_panel()
    player.inventory.inventory_changed.connect(_refresh_inventory)
    player.inventory.item_collected.connect(_show_pickup_notice)
    _refresh_inventory(player.inventory.get_snapshot())
    _set_status("ZERO SURVIVORS • PHASE 6")

func _process(delta: float) -> void:
    if is_instance_valid(match_rules):
        match_rules.advance(delta)
    if notice_time > 0.0:
        notice_time -= delta
        if notice_time <= 0.0 and is_instance_valid(pickup_notice):
            pickup_notice.text = ""
    var remaining := match_rules.get_time_remaining() if is_instance_valid(match_rules) else 600.0
    timer_label.text = "MATCH  %02d:%02d" % [int(remaining) / 60, int(remaining) % 60]
    if is_instance_valid(match_rules):
        storm_label.text = "%s  •  %.0f m" % [match_rules.get_phase_name(), match_rules.storm_radius]
        if is_instance_valid(storm_visual):
            var scale_factor := match_rules.storm_radius / 95.0
            storm_visual.scale = Vector3(scale_factor, 1.0, scale_factor)

func _build_match_rules() -> void:
    match_rules = MATCH_RULES_SCRIPT.new()
    match_rules.name = "MatchRules"
    add_child(match_rules)
    match_rules.phase_changed.connect(_on_storm_phase_changed)
    match_rules.match_state_changed.connect(_on_match_state_changed)

func _on_storm_phase_changed(_index: int, phase_name: String, radius: float) -> void:
    if is_instance_valid(pickup_notice):
        pickup_notice.text = "%s  •  SAFE ZONE %.0f m" % [phase_name, radius]
        notice_time = 4.0

func _on_match_state_changed(state: String) -> void:
    if state == "RESULTS":
        _set_status("MATCH COMPLETE • RESULTS")
        if is_instance_valid(pickup_notice):
            pickup_notice.text = "SIMULATION COMPLETE"
            notice_time = 8.0

func _build_bots() -> void:
    var spawn_points := [
        Vector3(18, 1.0, 8),
        Vector3(-22, 1.0, 12),
        Vector3(32, 1.0, -18),
        Vector3(-38, 1.0, -28)
    ]
    for i in range(bot_count):
        var bot = BOT_SCRIPT.new()
        bot.name = "RoamingBot_%02d" % (i + 1)
        bot.position = spawn_points[i]
        add_child(bot)

func _build_world() -> void:
    var island = VEYRA_MAP_SCRIPT.new()
    island.name = "VeyraIsland"
    add_child(island)

func _build_pickups() -> void:
    _spawn_pickup("light_ammo", 30, Vector3(4,0.2,18))
    _spawn_pickup("energy_cell", 24, Vector3(-4,0.2,18))
    _spawn_pickup("field_kit", 1, Vector3(8,0.2,25))
    _spawn_pickup("armor_plate", 1, Vector3(-8,0.2,25))
    _spawn_pickup("barrier_pod", 1, Vector3(0,0.2,31))
    _spawn_pickup("viper_rifle", 1, Vector3(12,0.2,30))
    _spawn_pickup("light_ammo", 45, Vector3(-18,0.2,-10))
    _spawn_pickup("field_kit", 1, Vector3(26,0.2,35))
    _spawn_pickup("armor_plate", 1, Vector3(-35,0.2,-20))

func _spawn_pickup(item_id: String, amount: int, at: Vector3) -> void:
    var pickup = PICKUP_SCRIPT.new()
    pickup.name = "Pickup_" + item_id
    pickup.item_id = item_id
    pickup.amount = amount
    pickup.position = at
    add_child(pickup)

func _build_backend_client() -> void:
    backend_client = BACKEND_SCRIPT.new()
    backend_client.name = "GameBackend"
    add_child(backend_client)

func _build_account_panel() -> void:
    account_panel = ACCOUNT_PANEL_SCRIPT.new()
    account_panel.backend = backend_client
    account_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    account_panel.name = "AccountPanel"
    account_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    hud_layer.add_child(account_panel)
    var account_toggle := Button.new()
    account_toggle.text = "ACCOUNT"
    account_toggle.anchor_left = 1.0
    account_toggle.anchor_right = 1.0
    account_toggle.anchor_top = 0.0
    account_toggle.anchor_bottom = 0.0
    account_toggle.offset_left = -190
    account_toggle.offset_right = -105
    account_toggle.offset_top = 18
    account_toggle.offset_bottom = 68
    account_toggle.pressed.connect(func(): account_panel.visible = not account_panel.visible)
    hud_layer.add_child(account_toggle)

func _build_matchmaking_panel() -> void:
    matchmaking_panel = MATCHMAKING_PANEL_SCRIPT.new()
    matchmaking_panel.name = "MatchmakingPanel"
    matchmaking_panel.backend = backend_client
    matchmaking_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    matchmaking_panel.visible = false
    hud_layer.add_child(matchmaking_panel)

    var match_toggle := Button.new()
    match_toggle.text = "MATCH"
    match_toggle.anchor_left = 0.5
    match_toggle.anchor_right = 0.5
    match_toggle.anchor_top = 0.0
    match_toggle.anchor_bottom = 0.0
    match_toggle.offset_left = -78
    match_toggle.offset_right = 78
    match_toggle.offset_top = 18
    match_toggle.offset_bottom = 68
    match_toggle.pressed.connect(func(): matchmaking_panel.visible = not matchmaking_panel.visible)
    hud_layer.add_child(match_toggle)

func _build_inventory_ui() -> void:
    inventory_panel = PanelContainer.new()
    inventory_panel.anchor_left = 1.0
    inventory_panel.anchor_right = 1.0
    inventory_panel.anchor_top = 0.0
    inventory_panel.anchor_bottom = 0.0
    inventory_panel.offset_left = -250
    inventory_panel.offset_right = -18
    inventory_panel.offset_top = 94
    inventory_panel.offset_bottom = 280
    inventory_panel.visible = false
    hud_layer.add_child(inventory_panel)

    var box := VBoxContainer.new()
    inventory_panel.add_child(box)
    var title := Label.new()
    title.text = "FIELD INVENTORY"
    title.add_theme_font_size_override("font_size", 18)
    box.add_child(title)
    inventory_label = Label.new()
    inventory_label.text = "Inventory empty"
    box.add_child(inventory_label)

    var toggle := Button.new()
    toggle.text = "BAG"
    toggle.anchor_left = 1.0
    toggle.anchor_right = 1.0
    toggle.anchor_top = 0.0
    toggle.anchor_bottom = 0.0
    toggle.offset_left = -92
    toggle.offset_right = -18
    toggle.offset_top = 18
    toggle.offset_bottom = 68
    toggle.pressed.connect(_toggle_inventory)
    hud_layer.add_child(toggle)

    pickup_notice = Label.new()
    pickup_notice.anchor_left = 0.5
    pickup_notice.anchor_right = 0.5
    pickup_notice.anchor_top = 0.0
    pickup_notice.anchor_bottom = 0.0
    pickup_notice.offset_left = -150
    pickup_notice.offset_right = 150
    pickup_notice.offset_top = 92
    pickup_notice.offset_bottom = 122
    pickup_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    pickup_notice.add_theme_font_size_override("font_size", 17)
    hud_layer.add_child(pickup_notice)

func _toggle_inventory() -> void:
    inventory_panel.visible = not inventory_panel.visible

func _refresh_inventory(_snapshot: Dictionary) -> void:
    if not is_instance_valid(inventory_label):
        return
    inventory_label.text = "\\n".join(player.inventory.get_display_lines())

func _show_pickup_notice(display_name: String, amount: int) -> void:
    pickup_notice.text = "COLLECTED  %s  x%d" % [display_name, amount]
    notice_time = 2.5

func _build_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.set_script(PLAYER_SCRIPT)
    player.position = Vector3(0, 1.2, 20)
    add_child(player)

func _build_hud() -> void:
    hud_layer = CanvasLayer.new()
    add_child(hud_layer)

    var panel := PanelContainer.new()
    panel.anchor_left = 0.02
    panel.anchor_top = 0.02
    panel.offset_right = 290
    panel.offset_bottom = 82
    hud_layer.add_child(panel)

    var column := VBoxContainer.new()
    panel.add_child(column)
    status_label = Label.new()
    status_label.text = "ZERO SURVIVORS"
    status_label.add_theme_font_size_override("font_size", 19)
    column.add_child(status_label)

    timer_label = Label.new()
    timer_label.text = "SIMULATION  10:00"
    column.add_child(timer_label)

    storm_label = Label.new()
    storm_label.text = "NULL STORM  •  STABLE"
    storm_label.add_theme_font_size_override("font_size", 14)
    column.add_child(storm_label)

    var hint := Label.new()
    hint.text = "RIGHT SIDE: DRAG TO LOOK"
    hint.anchor_left = 0.5
    hint.anchor_right = 0.5
    hint.anchor_top = 1.0
    hint.anchor_bottom = 1.0
    hint.offset_left = -105
    hint.offset_top = -36
    hint.offset_right = 105
    hint.offset_bottom = -12
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.add_theme_font_size_override("font_size", 13)
    hud_layer.add_child(hint)

func _build_touch_controls() -> void:
    var joystick = JOYSTICK_SCRIPT.new()
    joystick.name = "VirtualJoystick"
    joystick.anchor_left = 0.0
    joystick.anchor_top = 1.0
    joystick.anchor_right = 0.0
    joystick.anchor_bottom = 1.0
    joystick.offset_left = 22
    joystick.offset_top = -190
    joystick.offset_right = 190
    joystick.offset_bottom = -22
    hud_layer.add_child(joystick)
    joystick.vector_changed.connect(player.set_touch_move)

    var jump := Button.new()
    jump.text = "JUMP"
    jump.anchor_left = 1.0
    jump.anchor_top = 1.0
    jump.anchor_right = 1.0
    jump.anchor_bottom = 1.0
    jump.offset_left = -132
    jump.offset_top = -104
    jump.offset_right = -24
    jump.offset_bottom = -28
    jump.add_theme_font_size_override("font_size", 18)
    jump.button_down.connect(_set_action.bind("jump", true))
    jump.button_up.connect(_set_action.bind("jump", false))
    hud_layer.add_child(jump)

func _set_action(action: String, pressed: bool) -> void:
    if not InputMap.has_action(action):
        return
    if pressed:
        Input.action_press(action)
    else:
        Input.action_release(action)

func _set_status(value: String) -> void:
    status_label.text = value
