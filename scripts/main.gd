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
const CHARACTER_ROSTER_SCRIPT := preload("res://scripts/character_roster.gd")
const HERO_PORTRAIT_SCRIPT := preload("res://scripts/hero_portrait.gd")
const HERO_VISUAL_SCRIPT := preload("res://scripts/hero_visual.gd")
const PET_VISUAL_SCRIPT := preload("res://scripts/pet_companion_visual.gd")
const ONLINE_LOOT_SCRIPT := preload("res://scripts/online_loot_pickup.gd")
const COMBAT_FEEDBACK_SCRIPT := preload("res://scripts/combat_feedback.gd")
const MINIMAP_SCRIPT := preload("res://scripts/veyra_minimap.gd")
const AIRDROP_VISUAL_SCRIPT := preload("res://scripts/airdrop_flyover.gd")
const VEHICLE_VISUAL_SCRIPT := preload("res://scripts/vehicle_visual.gd")
const SETTINGS_MENU_SCRIPT := preload("res://scripts/settings_menu.gd")
const HUD_EDITOR_SCRIPT := preload("res://scripts/hud_layout_editor.gd")
const WEAPON_CATALOG_PANEL_SCRIPT := preload("res://scripts/weapon_catalog_panel.gd")
const CURRENCY_SHOP_PANEL_SCRIPT := preload("res://scripts/currency_shop_panel.gd")
const COLLECTION_PANEL_SCRIPT := preload("res://scripts/collection_panel.gd")
const ROYALE_EMOTE_PANEL_SCRIPT := preload("res://scripts/royale_emote_panel.gd")
const ROYALE_EMOTE_WHEEL_SCRIPT := preload("res://scripts/royale_emote_wheel.gd")
const MISSIONS_PANEL_SCRIPT := preload("res://scripts/missions_panel.gd")
const MATCH_HISTORY_PANEL_SCRIPT := preload("res://scripts/match_history_panel.gd")
const PLAYER_PROFILE_PANEL_SCRIPT := preload("res://scripts/player_profile_panel.gd")
const FRIENDS_PANEL_SCRIPT := preload("res://scripts/friends_panel.gd")
const SQUAD_PANEL_SCRIPT := preload("res://scripts/squad_panel.gd")
const TEAM_CHAT_PANEL_SCRIPT := preload("res://scripts/team_chat_panel.gd")
const TEAM_STATUS_PANEL_SCRIPT := preload("res://scripts/team_status_panel.gd")

var player: CharacterBody3D
var status_label: Label
var timer_label: Label
var jump_button: Button
var storm_label: Label
var health_bar: ProgressBar
var health_text: Label
var shield_text: Label
var spectator_button: Button
var spectator_info_label: Label
var spectator_target_ref := ""
var latest_match_roster: Array = []
var results_panel: PanelContainer
var results_title: Label
var results_subtitle: Label
var results_personal_summary: Label
var results_list: VBoxContainer
var mp_bar: ProgressBar
var mp_text: Label
var elapsed := 0.0
var match_length := 600.0
var storm_radius := 95.0
var storm_visual: MeshInstance3D
var minimap
var storm_warning: Label
var ping_compass: Label
var ping_category_button: Button
var ping_category_index := 0
var active_squad_ping: Dictionary = {}
var player_outside_storm := false
var server_storm_state: Dictionary = {}
var server_storm_received_at_ms := 0
var storm_warning_audio: AudioStreamPlayer
var poor_ping_streak := 0
var stable_ping_streak := 0
var network_quality_warning := false
var last_storm_warning_sound_ms := 0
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
var remote_players: Dictionary = {}
var elimination_crates: Dictionary = {}
var local_player_ref := ""
var local_team_index := -1
var teammate_positions: Dictionary = {}
var character_select: OptionButton
var character_skill_label: Label
var character_skill_button: Button
var character_skill_status: Label
var mastery_progress_label: Label
var mastery_progress_bar: ProgressBar
var mastery_levelup_notice: Label
var last_mastery_level := 0
var last_mastery_tier := ""
var last_mastery_character_id := ""
var mastery_levelup_notice_time := 0.0
var character_notice_time := 0.0
var character_roster: Array = []
var hero_portrait: ZeroSurvivorsHeroPortrait
var online_loot_nodes: Dictionary = {}
var known_airdrop_ids: Dictionary = {}
var received_first_loot_state := false
var airdrop_visuals: Dictionary = {}
var active_airdrop_states: Array = []
var landed_airdrop_markers: Array = []
var server_inventory: Dictionary = {}
var equip_gadget_button: Button
var deploy_energy_wall_button: Button
var energy_wall_visuals: Dictionary = {}
var energy_wall_preview: MeshInstance3D
var use_field_kit_button: Button
var use_energy_cell_button: Button
var equip_pulse_carbine_button: Button
var equip_nova_repeater_button: Button
var combat_fire_button: Button
var combat_reload_button: Button
var combat_sequence := 0
var combat_feedback: Node3D
var vehicle_visuals: Dictionary = {}
var vehicle_states: Array = []
var nearest_vehicle_id := ""
var vehicle_interact_button: Button
var vehicle_repair_button: Button
var vehicle_status_label: Label
var vehicle_lights_button: Button
var vehicle_horn_button: Button
var vehicle_lights_enabled := false
var vehicle_ui_refresh_remaining := 0.0
var day_night_environment: WorldEnvironment
var day_night_sun: DirectionalLight3D
var settings_menu: Control
var settings_button: Button
var virtual_joystick: Control
var hud_layout_editor: Node
var weapon_catalog_panel: Control
var currency_shop_panel: Control
var collection_panel: Control
var royale_emote_panel: Control
var emote_button: Button
var emote_wheel: Control
var selected_royale_emote_slot := 1
var equipped_royale_emote_slots: Array = []
var equipped_royale_emote_id := ""
var emote_action_pending := false
var missions_panel: Control
var match_history_panel: Control
var player_profile_panel: Control
var friends_panel: Control
var squad_panel: Control
var team_chat_panel: Control
var team_status_panel: Control
var lobby_hub: Control
var lobby_backdrop: Control
var lobby_wallet_label: Button
var lobby_account_status_label: Label
var lobby_identity_label: Label
var lobby_level_label: Label
var last_known_player_level: int = 0
var level_up_overlay: PanelContainer
var lobby_xp_bar: ProgressBar
var lobby_avatar_label: Button
var lobby_mastery_badge_label: Label
var lobby_account_status_elapsed := 0.0
var lobby_profile_name_label: Label
var lobby_profile_title_label: Label
var lobby_profile_stats_label: Label
var lobby_profile_cosmetics_label: Label
var lobby_profile_win_rate_label: Label
var lobby_profile_win_rate_bar: ProgressBar
var lobby_missions_label: Label
var lobby_missions_list: VBoxContainer
var lobby_mission_reset_label: Label
var lobby_status_label
var lobby_social_status_label: Label
var lobby_notification_button: Button
var lobby_notification_panel: PanelContainer
var lobby_notification_summary: Label
var lobby_friend_request_count := 0
var lobby_squad_invite_count := 0
var lobby_friend_invite_previews: Array[String] = []
var lobby_squad_invite_previews: Array[String] = []
var lobby_notification_refreshing := false
var lobby_notification_refresh_button: Button
var lobby_invite_toast: PanelContainer
var lobby_invite_toast_label: Label
var lobby_new_squad_invite := false
var lobby_nav_buttons: Dictionary = {}
var lobby_hero_title: Label
var lobby_hero_role: Label
var lobby_hero_portrait: Control
var lobby_hero_preview_viewport: SubViewport
var lobby_hero_preview: Node3D
var lobby_pet_preview: Node3D
var survivor_count_label: Label
var match_mode_hud_label: Label
var network_status_label: Label
var teammate_hud_box: VBoxContainer

func _ready() -> void:
    _build_world()
    _build_day_night_lighting()
    _build_match_rules()
    _build_player()
    combat_feedback = COMBAT_FEEDBACK_SCRIPT.new()
    combat_feedback.name = "CombatFeedback"
    add_child(combat_feedback)
    _build_hud()
    _build_weapon_catalog_panel()
    _build_settings_ui()
    _build_character_ui()
    _build_touch_controls()
    _build_hud_layout_editor()
    _build_pickups()
    _build_bots()
    _build_inventory_ui()
    _build_backend_client()
    _build_team_chat_panel()
    _build_team_status_panel()
    _build_account_panel()
    _build_player_profile_panel()
    _build_friends_panel()
    _build_squad_panel()
    _build_matchmaking_panel()
    _build_currency_shop_panel()
    _build_collection_panel()
    _build_royale_emote_panel()
    _build_missions_panel()
    _build_match_history_panel()
    _build_lobby_hub()
    if backend_client.has_signal("currency_wallet_received"):
        backend_client.currency_wallet_received.connect(_on_lobby_wallet_received)
    if backend_client.has_signal("player_profile_received"):
        backend_client.player_profile_received.connect(_on_lobby_profile_received)
    if backend_client.has_signal("missions_received"):
        backend_client.missions_received.connect(_on_lobby_missions_received)
    if backend_client.has_signal("friends_overview_received"):
        backend_client.friends_overview_received.connect(_on_lobby_friends_updated)
    if backend_client.has_signal("squad_overview_received"):
        backend_client.squad_overview_received.connect(_on_lobby_squad_updated)
    if backend_client.has_signal("squad_invite_received"):
        backend_client.squad_invite_received.connect(_on_lobby_squad_invite_received)
    player.inventory.inventory_changed.connect(_refresh_inventory)
    player.inventory.item_collected.connect(_show_pickup_notice)
    _refresh_inventory(player.inventory.get_snapshot())
    _set_status("ZERO SURVIVORS • PHASE 6")

func _process(delta: float) -> void:
    var online_match: bool = is_instance_valid(player) and player.network_mode_enabled
    if is_instance_valid(lobby_hub):
        lobby_hub.visible = not online_match
    if is_instance_valid(emote_button):
        emote_button.visible = online_match
        var has_saved_emotes := _has_equipped_royale_emote_slots()
        emote_button.disabled = not online_match or not has_saved_emotes or emote_action_pending
        emote_button.text = "EMOTES  •  %d" % equipped_royale_emote_slots.size() if has_saved_emotes else "EMOTE LOCKED"
    lobby_account_status_elapsed -= delta
    if lobby_account_status_elapsed <= 0.0 and is_instance_valid(lobby_account_status_label):
        lobby_account_status_elapsed = 2.0
        _refresh_lobby_account_status()
    if mastery_levelup_notice_time > 0.0:
        mastery_levelup_notice_time = maxf(0.0, mastery_levelup_notice_time - delta)
        if mastery_levelup_notice_time <= 0.0 and is_instance_valid(mastery_levelup_notice):
            mastery_levelup_notice.visible = false
    if is_instance_valid(lobby_backdrop) and lobby_hub.visible:
        lobby_backdrop.queue_redraw()
    if lobby_hub.visible and is_instance_valid(lobby_hero_preview):
        lobby_hero_preview.rotate_y(delta * 0.38)
        lobby_hero_preview.call("animate", delta, 0.0)
    if is_instance_valid(lobby_mission_reset_label) and lobby_hub.visible:
        var seconds_today := int(Time.get_unix_time_from_system()) % 86400
        var until_reset := 86400 - seconds_today
        lobby_mission_reset_label.text = "DAILY RESET  •  %02dH %02dM" % [until_reset / 3600, (until_reset % 3600) / 60]
    if is_instance_valid(match_rules) and not online_match:
        match_rules.advance(delta)
    if is_instance_valid(ping_compass) and is_instance_valid(player):
        var heading_degrees := fposmod(rad_to_deg(player.rotation.y), 360.0)
        var cardinal_points := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        var cardinal_index := int(round(heading_degrees / 45.0)) % cardinal_points.size()
        var compass_text := "COMPASS  %s  •  %03d°" % [cardinal_points[cardinal_index], roundi(heading_degrees)]
        if not active_squad_ping.is_empty():
            var expires := int(active_squad_ping.get("expiresAt", 0))
            if expires <= int(Time.get_unix_time_from_system() * 1000.0):
                active_squad_ping.clear()
            else:
                var dx := float(active_squad_ping.get("x", 0.0)) - player.global_position.x
                var dz := float(active_squad_ping.get("z", 0.0)) - player.global_position.z
                var angle := wrapf(rad_to_deg(atan2(dx, dz)) - rad_to_deg(player.rotation.y), -180.0, 180.0)
                var direction := "AHEAD" if absf(angle) < 45.0 else ("RIGHT" if angle < 135.0 and angle > 0.0 else ("BEHIND" if absf(angle) >= 135.0 else "LEFT"))
                compass_text += "     •     PING %s  %.0f m" % [direction, Vector2(dx,dz).length()]
        ping_compass.text = compass_text
    if character_notice_time > 0.0:
        character_notice_time -= delta
        if character_notice_time <= 0.0 and is_instance_valid(character_skill_status):
            character_skill_status.text = ""
    if is_instance_valid(character_skill_status) and is_instance_valid(player):
        var skill_state: Dictionary = player.get_character_skill_status()
        if float(skill_state.get("cooldown", 0.0)) > 0.0:
            character_skill_button.text = "SKILL  %.0fs" % float(skill_state.get("cooldown", 0.0))
        else:
            character_skill_button.text = "USE SKILL"
    if notice_time > 0.0:
        notice_time -= delta
        if notice_time <= 0.0 and is_instance_valid(pickup_notice):
            pickup_notice.text = ""
    if online_match:
        if not server_storm_state.is_empty():
            var server_now_ms := int(Time.get_unix_time_from_system() * 1000.0)
            var received_server_ms := int(server_storm_state.get("serverTime", server_now_ms))
            var elapsed_since_update := maxi(0, server_now_ms - received_server_ms)
            var remaining_ms := maxi(0, int(server_storm_state.get("remainingMs", 600000)) - elapsed_since_update)
            _update_day_night(600.0 - float(remaining_ms) / 1000.0)
            timer_label.text = "MATCH  %02d:%02d" % [remaining_ms / 60000, (remaining_ms / 1000) % 60]
            timer_label.add_theme_color_override("font_color", Color("#FF9B83") if remaining_ms <= 60000 else Color("#FFFFFF"))
            storm_label.text = "SAFE ZONE  •  %s  •  %.0f m" % [
                str(server_storm_state.get("phaseName", "SIGNAL")),
                float(server_storm_state.get("radius", 95.0))
            ]
            if is_instance_valid(storm_visual):
                var server_radius := float(server_storm_state.get("radius", 95.0))
                storm_visual.scale = Vector3(server_radius / 95.0, 1.0, server_radius / 95.0)
                var server_center: Dictionary = server_storm_state.get("center", {"x":0.0,"z":0.0})
                storm_visual.position = Vector3(float(server_center.get("x",0.0)), 0.28, float(server_center.get("z",0.0)))
        else:
            timer_label.text = "LIVE • WAITING FOR SERVER CLOCK"
            storm_label.text = "NULL STORM • WAITING FOR SERVER"
    else:
        var remaining: float = match_rules.get_time_remaining() if is_instance_valid(match_rules) else 600.0
        _update_day_night(600.0 - remaining)
        timer_label.text = "MATCH  %02d:%02d" % [int(remaining) / 60, int(remaining) % 60]
        if is_instance_valid(match_rules):
            storm_label.text = "%s  •  %.0f m" % [match_rules.get_phase_name(), match_rules.storm_radius]
            if is_instance_valid(storm_visual):
                var scale_factor: float = match_rules.storm_radius / 95.0
                storm_visual.scale = Vector3(scale_factor, 1.0, scale_factor)

    var active_storm := false
    var current_storm_radius := 95.0
    var current_storm_center := Vector2.ZERO
    if online_match and not server_storm_state.is_empty():
        active_storm = true
        current_storm_radius = float(server_storm_state.get("radius", 95.0))
        var center_data: Dictionary = server_storm_state.get("center", {"x":0.0,"z":0.0})
        current_storm_center = Vector2(float(center_data.get("x",0.0)), float(center_data.get("z",0.0)))
    elif not online_match and is_instance_valid(match_rules):
        active_storm = true
        current_storm_radius = match_rules.storm_radius
    if active_storm and is_instance_valid(player):
        var player_xz := Vector2(player.global_position.x, player.global_position.z)
        var distance_from_center := player_xz.distance_to(current_storm_center)
        var outside_now := distance_from_center > current_storm_radius
        if is_instance_valid(storm_warning):
            storm_warning.visible = outside_now
            if outside_now:
                var outside_distance := distance_from_center - current_storm_radius
                storm_warning.text = "⚠ OUTSIDE SAFE ZONE  •  %dm BEYOND EDGE" % roundi(outside_distance)
                storm_warning.modulate.a = 0.68 + 0.32 * absf(sin(Time.get_ticks_msec() / 230.0))
            else:
                storm_warning.text = "SAFE ZONE • YOU ARE INSIDE"
        if outside_now and not player_outside_storm:
            pickup_notice.text = "WARNING • NULL STORM DAMAGE ACTIVE"
            notice_time = 3.5
            _play_storm_warning_sound()
        player_outside_storm = outside_now
        if is_instance_valid(minimap):
            minimap.call("set_map_state", player.global_position, player.rotation.y, current_storm_radius, true, current_storm_center)
            minimap.call("set_teammates", teammate_positions.values())
        if is_instance_valid(storm_visual):
            storm_visual.scale = Vector3(current_storm_radius / 95.0, 1.0, current_storm_radius / 95.0)
    else:
        player_outside_storm = false
        if is_instance_valid(storm_warning):
            storm_warning.visible = false
        if is_instance_valid(minimap) and is_instance_valid(player):
            minimap.call("set_map_state", player.global_position, player.rotation.y, 95.0, false)

    _update_energy_wall_warning()
    _update_energy_wall_preview()

    vehicle_ui_refresh_remaining -= delta
    if vehicle_ui_refresh_remaining <= 0.0:
        vehicle_ui_refresh_remaining = 0.15
        _update_vehicle_interaction_ui()

    for remote in remote_players.values():
        if is_instance_valid(remote):
            var target: Vector3 = remote.get_meta("target_position", remote.position)
            var previous_position: Vector3 = remote.get_meta("previous_render_position", remote.position)
            var render_speed := Vector2(remote.position.x - previous_position.x, remote.position.z - previous_position.z).length() / maxf(delta, 0.001)
            remote.position = remote.position.lerp(target, 1.0 - exp(-16.0 * delta))
            remote.set_meta("previous_render_position", remote.position)
            var visual: ZeroSurvivorsHeroVisual = remote.get_meta("hero_visual")
            if is_instance_valid(visual):
                visual.animate(delta, render_speed)
    if is_instance_valid(spectator_info_label) and spectator_info_label.visible:
        _refresh_spectator_hud()

func _build_day_night_lighting() -> void:
    day_night_environment = WorldEnvironment.new()
    day_night_environment.name = "MatchDayNightEnvironment"
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color("#16375d")
    sky_material.sky_horizon_color = Color("#b9c5cf")
    sky_material.ground_bottom_color = Color("#17231d")
    sky_material.ground_horizon_color = Color("#87938b")
    sky.sky_material = sky_material
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("#d9e5ef")
    environment.ambient_light_energy = 0.8
    day_night_environment.environment = environment
    add_child(day_night_environment)

    day_night_sun = DirectionalLight3D.new()
    day_night_sun.name = "MatchSun"
    day_night_sun.rotation = Vector3(deg_to_rad(-42.0), deg_to_rad(-25.0), 0.0)
    day_night_sun.light_energy = 1.1
    day_night_sun.shadow_enabled = false
    add_child(day_night_sun)

func _update_day_night(match_elapsed: float) -> void:
    var cycle := fposmod(match_elapsed, 600.0) / 600.0
    var daylight := 0.16 + 0.84 * (0.5 + 0.5 * cos(TAU * cycle))
    if is_instance_valid(day_night_sun):
        day_night_sun.light_energy = 0.12 + daylight * 1.15
        day_night_sun.rotation.x = lerpf(deg_to_rad(-8.0), deg_to_rad(-168.0), cycle)
    if is_instance_valid(day_night_environment) and is_instance_valid(day_night_environment.environment):
        day_night_environment.environment.ambient_light_energy = 0.22 + daylight * 0.62
        day_night_environment.environment.ambient_light_color = Color("#7186ad").lerp(Color("#d9e5ef"), daylight)

func _build_match_rules() -> void:
    match_rules = MATCH_RULES_SCRIPT.new()
    match_rules.name = "MatchRules"
    add_child(match_rules)
    match_rules.phase_changed.connect(_on_storm_phase_changed)
    match_rules.match_state_changed.connect(_on_match_state_changed)

func _make_storm_warning_tone() -> AudioStreamWAV:
    var sample_rate := 22050
    var duration := 0.42
    var samples := PackedByteArray()
    var count := int(sample_rate * duration)
    samples.resize(count * 2)
    for i in range(count):
        var t := float(i) / float(sample_rate)
        var envelope := 1.0 - (float(i) / float(count))
        var frequency := 880.0 if t < 0.18 else 660.0
        var value := int(sin(TAU * frequency * t) * envelope * 10500.0)
        samples[i * 2] = value & 0xff
        samples[i * 2 + 1] = (value >> 8) & 0xff
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = samples
    return stream

func _play_storm_warning_sound() -> void:
    var now_ms := Time.get_ticks_msec()
    if now_ms - last_storm_warning_sound_ms < 2500:
        return
    last_storm_warning_sound_ms = now_ms
    if is_instance_valid(storm_warning_audio):
        storm_warning_audio.play()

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
        bot.add_to_group("local_training_only")
        add_child(bot)

func _build_world() -> void:
    var island = VEYRA_MAP_SCRIPT.new()
    island.name = "VeyraIsland"
    add_child(island)

    var storm_mesh := TorusMesh.new()
    storm_mesh.inner_radius = 94.2
    storm_mesh.outer_radius = 95.0
    storm_mesh.rings = 128
    storm_mesh.ring_segments = 8
    storm_visual = MeshInstance3D.new()
    storm_visual.name = "NullStormSafeZoneBoundary"
    storm_visual.mesh = storm_mesh
    storm_visual.position = Vector3(0, 0.28, 0)
    var storm_material := StandardMaterial3D.new()
    storm_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    storm_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    storm_material.albedo_color = Color(0.08, 0.78, 1.0, 0.78)
    storm_material.emission_enabled = true
    storm_material.emission = Color(0.02, 0.48, 0.85)
    storm_material.emission_energy_multiplier = 1.8
    storm_visual.material_override = storm_material
    add_child(storm_visual)

func _build_pickups() -> void:
    _spawn_pickup("light_ammo", 30, Vector3(4,0.2,18))
    _spawn_pickup("energy_cell", 24, Vector3(-4,0.2,18))
    _spawn_pickup("field_kit", 1, Vector3(8,0.2,25))
    _spawn_pickup("armor_plate", 1, Vector3(-8,0.2,25))
    _spawn_pickup("barrier_pod", 1, Vector3(0,0.2,31))
    _spawn_pickup("pulse_carbine", 1, Vector3(12,0.2,30))
    _spawn_pickup("pulse_cell", 36, Vector3(-18,0.2,-10))
    _spawn_pickup("nova_repeater", 1, Vector3(34,0.2,-26))
    _spawn_pickup("nova_charge", 18, Vector3(38,0.2,-30))
    _spawn_pickup("field_kit", 1, Vector3(26,0.2,35))
    _spawn_pickup("armor_plate", 1, Vector3(-35,0.2,-20))

func _spawn_pickup(item_id: String, amount: int, at: Vector3) -> void:
    var pickup = PICKUP_SCRIPT.new()
    pickup.name = "Pickup_" + item_id
    pickup.item_id = item_id
    pickup.amount = amount
    pickup.position = at
    pickup.add_to_group("local_training_only")
    add_child(pickup)

func _build_backend_client() -> void:
    backend_client = BACKEND_SCRIPT.new()
    backend_client.name = "GameBackend"
    add_child(backend_client)
    backend_client.add_to_group("game_backend")
    player.configure_multiplayer_backend(backend_client)
    backend_client.match_instance_connecting.connect(_on_match_instance_connecting)
    backend_client.match_ping_updated.connect(_on_match_ping_updated)
    backend_client.match_instance_connected.connect(_on_match_instance_connected)
    backend_client.match_instance_state_updated.connect(_on_match_instance_state_updated)
    backend_client.match_results_received.connect(_on_match_results_received)
    backend_client.storm_state_received.connect(_on_storm_state_received)
    backend_client.airdrop_state_updated.connect(_on_airdrop_state_updated)
    backend_client.vehicle_state_updated.connect(_on_vehicle_state_updated)
    backend_client.building_state_updated.connect(_on_building_state_updated)
    backend_client.energy_wall_state_updated.connect(_on_energy_wall_state_updated)
    backend_client.vehicle_action_updated.connect(_on_vehicle_action_updated)
    backend_client.vehicle_impact_received.connect(_on_vehicle_impact_received)
    backend_client.vehicle_horn_received.connect(_on_vehicle_horn_received)
    backend_client.squad_ping_received.connect(_on_squad_ping_received)
    backend_client.team_chat_received.connect(_on_team_chat_received)
    backend_client.emote_played_received.connect(_on_royale_emote_played)
    backend_client.emote_action_failed_received.connect(_on_royale_emote_failed)
    backend_client.collection_received.connect(_on_royale_collection_received)
    backend_client.match_instance_disconnected.connect(_on_match_instance_disconnected)
    backend_client.character_action_updated.connect(_on_character_action_updated)
    backend_client.match_scan_results.connect(_on_match_scan_results)
    backend_client.loot_state_updated.connect(_on_loot_state_updated)
    backend_client.inventory_updated.connect(_on_server_inventory_updated)
    backend_client.loot_claim_updated.connect(_on_loot_claim_updated)
    backend_client.item_use_updated.connect(_on_item_use_updated)
    backend_client.combat_action_updated.connect(_on_combat_action_updated)
    backend_client.combat_event_received.connect(_on_combat_event_received)
    backend_client.request_failed.connect(_on_backend_request_failed)
    backend_client.collection_purchase_completed.connect(_on_lobby_currency_changed)
    backend_client.currency_spend_completed.connect(_on_lobby_currency_changed)

func _build_team_chat_panel() -> void:
    team_chat_panel = TEAM_CHAT_PANEL_SCRIPT.new()
    team_chat_panel.name = "TeamChatPanel"
    team_chat_panel.backend = backend_client
    hud_layer.add_child(team_chat_panel)

func _build_team_status_panel() -> void:
    team_status_panel = TEAM_STATUS_PANEL_SCRIPT.new()
    team_status_panel.name = "TeamStatusAndVoicePanel"
    team_status_panel.backend = backend_client
    hud_layer.add_child(team_status_panel)

func _on_team_chat_received(message: Dictionary) -> void:
    if is_instance_valid(team_chat_panel):
        team_chat_panel.call("add_message", message)
func _on_royale_collection_received(collection: Dictionary) -> void:
    var royale: Dictionary = collection.get("royaleEmotes", {}) if collection.get("royaleEmotes", {}) is Dictionary else {}
    equipped_royale_emote_id = str(royale.get("equippedEmoteId", ""))
    equipped_royale_emote_slots = royale.get("equippedSlots", []) if royale.get("equippedSlots", []) is Array else []
    if equipped_royale_emote_id.is_empty() and not equipped_royale_emote_slots.is_empty():
        equipped_royale_emote_id = str(equipped_royale_emote_slots[0].get("emoteId", ""))
    if is_instance_valid(backend_client):
        backend_client.equipped_royale_emote_id = equipped_royale_emote_id
    if is_instance_valid(emote_wheel):
        emote_wheel.call("set_loadout", equipped_royale_emote_slots)
    if is_instance_valid(emote_button):
        emote_button.disabled = not _has_equipped_royale_emote_slots() or not is_instance_valid(player) or not player.network_mode_enabled
        emote_button.text = "EMOTES  •  %d" % equipped_royale_emote_slots.size() if _has_equipped_royale_emote_slots() else "EMOTE LOCKED"

func _has_equipped_royale_emote_slots() -> bool:
    for slot_data in equipped_royale_emote_slots:
        if slot_data is Dictionary and str(slot_data.get("emoteId", "")) in ["royale_lucky_wave", "royale_diamond_salute"]:
            return true
    return false

func _is_royale_emote_slot_equipped(slot: int) -> bool:
    for slot_data in equipped_royale_emote_slots:
        if slot_data is Dictionary and int(slot_data.get("slot", 0)) == slot:
            return str(slot_data.get("emoteId", "")) in ["royale_lucky_wave", "royale_diamond_salute"]
    return false

func _open_royale_emote_wheel() -> void:
    if not _has_equipped_royale_emote_slots():
        _set_status("EQUIP AN UNLOCKED EMOTE IN THE LOBBY FIRST.")
        return
    if is_instance_valid(emote_wheel):
        emote_wheel.call("set_loadout", equipped_royale_emote_slots)
        emote_wheel.call("open_wheel")

func _play_royale_emote_slot(slot: int) -> void:
    selected_royale_emote_slot = slot
    if not _is_royale_emote_slot_equipped(slot):
        _set_status("THAT EMOTE SLOT IS EMPTY. EQUIP ONE IN THE LOBBY.")
        return
    if not is_instance_valid(backend_client) or not backend_client.play_equipped_royale_emote(slot):
        _set_status("EMOTE COULD NOT BE SENT • CHECK YOUR CONNECTION.")
        return
    emote_action_pending = true
    if is_instance_valid(emote_button):
        emote_button.disabled = true

func _on_royale_emote_failed(details: Dictionary) -> void:
    emote_action_pending = false
    var code := str(details.get("code", "EMOTE_ACTION_REJECTED"))
    _set_status("EMOTE NOT PLAYED • %s" % code)
    if is_instance_valid(emote_button):
        emote_button.disabled = not _has_equipped_royale_emote_slots()

func _on_royale_emote_played(details: Dictionary) -> void:
    var player_ref := str(details.get("playerRef", ""))
    var emote_id := str(details.get("emoteId", ""))
    if player_ref.is_empty() or emote_id not in ["royale_lucky_wave", "royale_diamond_salute"]:
        return
    if player_ref == local_player_ref:
        emote_action_pending = false
        player.play_royale_emote(emote_id)
        if is_instance_valid(emote_button):
            emote_button.disabled = false
        return
    var remote: Node3D = remote_players.get(player_ref)
    if is_instance_valid(remote):
        var remote_visual: Node3D = remote.get_meta("hero_visual")
        if is_instance_valid(remote_visual):
            remote_visual.call("play_emote", emote_id)

func _on_match_ping_updated(ping_ms: int, quality: String) -> void:
    if not is_instance_valid(network_status_label) or not backend_client.is_match_connected():
        return
    if ping_ms < 0:
        if quality == "timeout":
            network_status_label.text = "NO RESPONSE • CHECKING"
            network_status_label.add_theme_color_override("font_color", Color("#FFB36B"))
        else:
            network_status_label.text = "ONLINE • PING --"
            network_status_label.add_theme_color_override("font_color", Color("#F4C66A"))
        return

    if quality == "poor":
        poor_ping_streak += 1
        stable_ping_streak = 0
        if poor_ping_streak >= 3:
            network_quality_warning = true
    else:
        poor_ping_streak = 0
        stable_ping_streak += 1
        if stable_ping_streak >= 2:
            network_quality_warning = false

    if network_quality_warning:
        network_status_label.text = "UNSTABLE • %d ms" % ping_ms
        network_status_label.add_theme_color_override("font_color", Color("#FF7777"))
        return

    network_status_label.text = "ONLINE • %d ms" % ping_ms
    var ping_color := Color("#65D6A5") if quality == "good" else Color("#F4C66A")
    network_status_label.add_theme_color_override("font_color", ping_color)

func _on_match_instance_connecting() -> void:
    if is_instance_valid(network_status_label):
        network_status_label.visible = true
        network_status_label.text = "CONNECTING"
        network_status_label.add_theme_color_override("font_color", Color("#F4C66A"))

func _on_match_instance_connected(details: Dictionary) -> void:
    if is_instance_valid(backend_client) and backend_client.has_valid_session():
        backend_client.get_collection()
    poor_ping_streak = 0
    stable_ping_streak = 0
    network_quality_warning = false
    if is_instance_valid(network_status_label):
        network_status_label.visible = true
        network_status_label.text = "ONLINE • PING --"
        network_status_label.add_theme_color_override("font_color", Color("#65D6A5"))
    var local_info: Dictionary = details.get("player", {}) if details.get("player", {}) is Dictionary else {}
    if is_instance_valid(team_status_panel) and is_instance_valid(matchmaking_panel):
        team_status_panel.call("configure_voice", backend_client, details, matchmaking_panel.matched_mode, matchmaking_panel.matched_region)
    local_player_ref = str(local_info.get("playerRef", ""))
    local_team_index = int(local_info.get("teamIndex", -1))
    if is_instance_valid(match_mode_hud_label) and is_instance_valid(matchmaking_panel):
        match_mode_hud_label.text = str(matchmaking_panel.matched_mode).to_upper()
    var initial_roster: Array = details.get("players", []) if details.get("players", []) is Array else []
    latest_match_roster = initial_roster.duplicate(true)
    _refresh_survivor_count(latest_match_roster)
    _on_airdrop_state_updated(details.get("airdrops", []) if details.get("airdrops", []) is Array else [])
    _on_vehicle_state_updated(details.get("vehicles", []) if details.get("vehicles", []) is Array else [])
    _on_energy_wall_state_updated(details.get("energyWalls", []) if details.get("energyWalls", []) is Array else [])
    var initial_storm: Dictionary = details.get("storm", {}) if details.get("storm", {}) is Dictionary else {}
    if not initial_storm.is_empty():
        _on_storm_state_received(initial_storm)
    if not local_player_ref.is_empty():
        player.set_server_character_id(str(local_info.get("characterId", "kael_vanguard")))
        player.set_server_pet_id(str(local_info.get("petId", "")))
        player.enter_network_match(local_info)
        player.set_vehicle_occupancy(str(local_info.get("vehicleId", "")), str(local_info.get("vehicleSeat", "")))
        jump_button.disabled = player.vehicle_mode_enabled
        combat_fire_button.disabled = false
        combat_reload_button.disabled = false
        character_select.disabled = false
        character_skill_button.disabled = false
        var chosen: Dictionary = character_roster[character_select.selected] if character_select.selected >= 0 and character_select.selected < character_roster.size() else character_roster[0]
        backend_client.select_online_character(str(chosen.get("id", "kael_vanguard")))
        character_skill_status.text = "ONLINE • Server validating hero selection."
        for training_node in get_tree().get_nodes_in_group("local_training_only"):
            training_node.queue_free()
        _on_server_inventory_updated(details.get("inventory", {}))
        _on_loot_state_updated({"drops": details.get("loot", []), "crates": details.get("crates", [])})
        # The welcome packet is a fresh authoritative snapshot. Apply its roster
        # immediately so a reconnect restores local vitals, position, teammate HUD,
        # remote-player visibility, and spectator state without waiting for the
        # next periodic state broadcast.
        if not initial_roster.is_empty():
            _on_match_instance_state_updated({"players": initial_roster})
        _set_status("NETWORK MATCH • SERVER STATE RESTORED")

func _update_teammate_hud(roster: Array) -> void:
    if not is_instance_valid(teammate_hud_box):
        return
    for child in teammate_hud_box.get_children():
        child.queue_free()
    var squad: Array[Dictionary] = []
    if local_team_index < 1:
        teammate_hud_box.visible = false
        return
    for entry in roster:
        if entry is Dictionary and int(entry.get("teamIndex", -2)) == local_team_index:
            squad.append(entry)
    squad.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        return int(a.get("teamPosition", 0)) < int(b.get("teamPosition", 0))
    )
    teammate_hud_box.visible = not squad.is_empty()
    for entry in squad:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 5)
        teammate_hud_box.add_child(row)
        var slot := Label.new()
        slot.text = str(int(entry.get("teamPosition", 0)) + 1)
        slot.custom_minimum_size = Vector2(16, 0)
        slot.add_theme_color_override("font_color", Color("#8EC7FF"))
        slot.add_theme_font_size_override("font_size", 11)
        row.add_child(slot)
        var name_label := Label.new()
        var player_ref := str(entry.get("playerRef", "TEAMMATE"))
        name_label.text = ("YOU" if player_ref == local_player_ref else player_ref).left(12)
        name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        name_label.add_theme_font_size_override("font_size", 10)
        row.add_child(name_label)
        var state := Label.new()
        if bool(entry.get("eliminated", false)):
            state.text = "OUT"
            state.add_theme_color_override("font_color", Color("#F08A8A"))
        elif not bool(entry.get("connected", false)):
            state.text = "OFF"
            state.add_theme_color_override("font_color", Color("#E9B36A"))
        else:
            state.text = "%d HP" % int(entry.get("health", 0))
            state.add_theme_color_override("font_color", Color("#79E3BC"))
        state.add_theme_font_size_override("font_size", 10)
        row.add_child(state)

func _on_match_instance_state_updated(packet: Dictionary) -> void:
    if str(packet.get("type", "")) == "player_update":
        var updated_player: Dictionary = packet.get("player", {}) if packet.get("player", {}) is Dictionary else {}
        if not updated_player.is_empty():
            _cache_match_player_update(updated_player)
            _apply_remote_player_entry(updated_player)
        return

    var roster: Array = packet.get("players", []) if packet.get("players", []) is Array else []
    latest_match_roster = roster.duplicate(true)
    _refresh_survivor_count(latest_match_roster)
    if is_instance_valid(team_status_panel):
        team_status_panel.call("update_roster", roster, local_player_ref)
    _update_teammate_hud(roster)
    var seen := {}
    for entry in roster:
        if not entry is Dictionary:
            continue
        var player_ref := str(entry.get("playerRef", ""))
        if player_ref.is_empty():
            continue
        seen[player_ref] = true
        _apply_remote_player_entry(entry)

    for player_ref in remote_players.keys():
        if not seen.has(player_ref) and is_instance_valid(remote_players[player_ref]):
            remote_players[player_ref].visible = false
    if is_instance_valid(player) and player.network_eliminated and spectator_target_ref.is_empty():
        _cycle_spectator_target()


func _refresh_survivor_count(roster: Array) -> void:
    if not is_instance_valid(survivor_count_label):
        return
    var alive_count := 0
    for entry in roster:
        if entry is Dictionary and not bool(entry.get("eliminated", false)):
            # A player remains a survivor during the server's disconnect grace.
            alive_count += 1
    survivor_count_label.text = "%d / 50" % alive_count

func _cache_match_player_update(updated_player: Dictionary) -> void:
    var player_ref := str(updated_player.get("playerRef", ""))
    if player_ref.is_empty():
        return
    for index in range(latest_match_roster.size()):
        var entry = latest_match_roster[index]
        if entry is Dictionary and str(entry.get("playerRef", "")) == player_ref:
            latest_match_roster[index] = updated_player.duplicate(true)
            _refresh_survivor_count(latest_match_roster)
            return
    latest_match_roster.append(updated_player.duplicate(true))
    _refresh_survivor_count(latest_match_roster)

func _update_mastery_progress_hud(entry: Dictionary) -> void:
    if not is_instance_valid(mastery_progress_label):
        return
    var level := clampi(int(entry.get("masteryLevel", 1)), 1, 100)
    var total_xp := maxi(0, int(entry.get("masteryXp", 0)))
    var character_id := str(entry.get("characterId", ""))
    if not last_mastery_character_id.is_empty() and character_id != last_mastery_character_id:
        last_mastery_level = 0
        last_mastery_tier = ""
    var tier := "NOVICE"
    if level >= 15:
        tier = "ELITE"
    elif level >= 10:
        tier = "EXPERT"
    elif level >= 5:
        tier = "SKILLED"
    if last_mastery_level > 0 and is_instance_valid(mastery_levelup_notice):
        if not last_mastery_tier.is_empty() and tier != last_mastery_tier:
            mastery_levelup_notice.text = "TIER PROMOTED  •  %s" % tier
            mastery_levelup_notice.modulate = Color("#FFD166")
            mastery_levelup_notice.add_theme_font_size_override("font_size", 19)
        elif level > last_mastery_level:
            mastery_levelup_notice.text = "MASTERY LEVEL UP  •  LEVEL %d" % level
            mastery_levelup_notice.modulate = Color.WHITE
            mastery_levelup_notice.add_theme_font_size_override("font_size", 16)
        else:
            mastery_levelup_notice.text = ""
        if not mastery_levelup_notice.text.is_empty():
            mastery_levelup_notice.visible = true
            mastery_levelup_notice.modulate.a = 1.0
            mastery_levelup_notice_time = 4.0
    last_mastery_level = level
    last_mastery_tier = tier
    last_mastery_character_id = character_id
    var tier_color := Color("#63C7FF")
    if tier == "SKILLED":
        tier_color = Color("#55D6A0")
    elif tier == "EXPERT":
        tier_color = Color("#B58BFF")
    elif tier == "ELITE":
        tier_color = Color("#FFD166")
    if level >= 100:
        mastery_progress_label.text = "MASTERY  LV %d • %s • MAX" % [level, tier]
        if is_instance_valid(mastery_progress_bar):
            mastery_progress_bar.value = 500
    else:
        mastery_progress_label.text = "MASTERY  LV %d • %s • %d / 500 XP" % [level, tier, total_xp % 500]
        if is_instance_valid(mastery_progress_bar):
            mastery_progress_bar.value = float(total_xp % 500)
    if is_instance_valid(mastery_progress_bar):
        var fill_style := StyleBoxFlat.new()
        fill_style.bg_color = tier_color
        fill_style.set_corner_radius_all(5)
        mastery_progress_bar.add_theme_stylebox_override("fill", fill_style)

func _apply_remote_player_entry(entry: Dictionary) -> void:
    var player_ref := str(entry.get("playerRef", ""))
    if player_ref.is_empty():
        return
    var position_data: Dictionary = entry.get("position", {}) if entry.get("position", {}) is Dictionary else {}
    var target := Vector3(
        float(position_data.get("x", 0.0)),
        float(position_data.get("y", 1.2)),
        float(position_data.get("z", 0.0))
    )
    var server_yaw := float(entry.get("rotationY", 0.0))
    var current_health := int(entry.get("health", 200))
    var max_health := maxi(1, int(entry.get("maxHealth", 200)))
    var current_mp := float(entry.get("mp", 0.0))
    var max_mp := maxf(1.0, float(entry.get("maxMp", 200.0)))
    var eliminated := bool(entry.get("eliminated", false))

    if player_ref == local_player_ref:
        local_team_index = int(entry.get("teamIndex", local_team_index))
        _update_mastery_progress_hud(entry)
        player.apply_authoritative_transform(target, server_yaw)
        player.set_vehicle_occupancy(str(entry.get("vehicleId", "")), str(entry.get("vehicleSeat", "")))
        player.apply_authoritative_status(current_health, max_health, current_mp, max_mp, eliminated)
        if is_instance_valid(jump_button):
            jump_button.disabled = eliminated or player.vehicle_mode_enabled
        if is_instance_valid(combat_fire_button):
            combat_fire_button.disabled = eliminated or player.vehicle_mode_enabled
        if is_instance_valid(combat_reload_button):
            combat_reload_button.disabled = eliminated or player.vehicle_mode_enabled
        health_bar.max_value = max_health
        health_bar.value = current_health
        health_text.text = "HP  %d / %d" % [current_health, max_health]
        shield_text.text = "SHIELD  %.0f" % float(entry.get("shield", 0.0))
        if eliminated:
            if is_instance_valid(spectator_button):
                spectator_button.visible = true
            _cycle_spectator_target()
        else:
            spectator_target_ref = ""
            player.set_spectator_target(null)
            if is_instance_valid(spectator_button):
                spectator_button.visible = false
                spectator_button.disabled = false
            if is_instance_valid(spectator_info_label):
                spectator_info_label.visible = false
        mp_bar.max_value = max_mp
        mp_bar.value = current_mp
        mp_text.text = "MP  %.1f / %.0f" % [current_mp, max_mp]
        if eliminated:
            status_label.text = "ELIMINATED • SPECTATING"
            if is_instance_valid(combat_fire_button):
                combat_fire_button.disabled = true
            if is_instance_valid(combat_reload_button):
                combat_reload_button.disabled = true
        return

    var remote: Node3D = remote_players.get(player_ref)
    if not is_instance_valid(remote):
        remote = _create_remote_player(player_ref, int(entry.get("teamIndex", 0)), target)
        remote_players[player_ref] = remote
    remote.set_meta("target_position", target)
    remote.rotation.y = server_yaw
    var was_eliminated := bool(remote.get_meta("server_eliminated", false))
    var remote_team_index := int(entry.get("teamIndex", -2))
    var remote_connected := bool(entry.get("connected", false))
    if local_team_index >= 0 and remote_team_index == local_team_index and remote_connected and not eliminated:
        var teammate_slot := int(entry.get("teamPosition", 0)) + 1
        teammate_positions[player_ref] = {"position": target, "label": str(teammate_slot)}
    else:
        teammate_positions.erase(player_ref)
    if is_instance_valid(minimap):
        minimap.call("set_teammates", teammate_positions.values())
    var character_id := str(entry.get("characterId", "kael_vanguard"))
    var remote_visual: ZeroSurvivorsHeroVisual = remote.get_meta("hero_visual")
    if str(remote.get_meta("hero_id", "")) != character_id:
        if is_instance_valid(remote_visual):
            remote_visual.build(character_id)
        remote.set_meta("hero_id", character_id)
    if is_instance_valid(remote_visual):
        var equipment: Dictionary = entry.get("equipment", {}) if entry.get("equipment", {}) is Dictionary else {}
        remote_visual.set_equipment(equipment)
    var pet_id := str(entry.get("petId", ""))
    if pet_id not in ["emberling", "holo_fox", "skyfinch"]:
        pet_id = ""
    remote.set_meta("pet_id", pet_id)
    var remote_pet: Node3D = remote.get_meta("pet_visual")
    if is_instance_valid(remote_pet) and str(remote.get_meta("pet_visual_id", "")) != pet_id:
        remote_pet.call("build", pet_id)
        remote.set_meta("pet_visual_id", pet_id)
    var skill_active: Dictionary = entry.get("skillActive", {}) if entry.get("skillActive", {}) is Dictionary else {}
    var concealed := str(skill_active.get("type", "")) == "stealth" and int(skill_active.get("expiresAt", 0)) > int(Time.get_unix_time_from_system() * 1000.0)
    if eliminated and not was_eliminated and is_instance_valid(remote_visual):
        remote_visual.play_elimination()
    remote.set_meta("server_eliminated", eliminated)
    remote.set_meta("server_connected", remote_connected)
    remote.set_meta("server_health", current_health)
    remote.set_meta("server_max_health", max_health)
    remote.set_meta("server_team_index", remote_team_index)
    var riding_vehicle := not str(entry.get("vehicleId", "")).is_empty()
    remote.visible = remote_connected and (not eliminated or (is_instance_valid(remote_visual) and remote_visual.is_elimination_playing())) and not concealed and not riding_vehicle
    if spectator_target_ref == player_ref and (eliminated or not remote_connected or not remote.visible):
        _cycle_spectator_target()
    elif spectator_target_ref == player_ref:
        _refresh_spectator_hud()
    elif is_instance_valid(player) and player.network_eliminated and spectator_target_ref.is_empty() and remote.visible:
        _cycle_spectator_target()

func _create_remote_player(player_ref: String, team_index: int, at: Vector3) -> Node3D:
    var remote := Node3D.new()
    remote.name = "Remote_" + player_ref
    remote.position = at
    remote.set_meta("target_position", at)
    remote.set_meta("previous_render_position", at)
    remote.set_meta("hero_id", "kael_vanguard")

    var visual: ZeroSurvivorsHeroVisual = HERO_VISUAL_SCRIPT.new()
    visual.name = "RemoteHeroVisual"
    remote.add_child(visual)
    visual.build("kael_vanguard")
    remote.set_meta("hero_visual", visual)

    var pet_visual: Node3D = PET_VISUAL_SCRIPT.new()
    pet_visual.name = "RemoteCosmeticPet"
    remote.add_child(pet_visual)
    pet_visual.build("")
    remote.set_meta("pet_visual", pet_visual)
    remote.set_meta("pet_id", "")
    add_child(remote)
    return remote

func _on_match_instance_disconnected(_code: int, _reason: String) -> void:
    if is_instance_valid(network_status_label):
        network_status_label.visible = true
        network_status_label.text = "RECONNECTING" if _code != 1000 else "OFFLINE"
        var status_color := Color("#F4C66A") if _code != 1000 else Color("#AAB6C5")
        network_status_label.add_theme_color_override("font_color", status_color)
    if is_instance_valid(team_status_panel):
        team_status_panel.call("end_match_voice")
    _set_status("MATCH CONNECTION LOST • RECONNECT TO RESUME")

func _build_account_panel() -> void:
    account_panel = ACCOUNT_PANEL_SCRIPT.new()
    account_panel.backend = backend_client
    account_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    account_panel.name = "AccountPanel"
    account_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    account_panel.visible = false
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

func _build_currency_shop_panel() -> void:
    currency_shop_panel = CURRENCY_SHOP_PANEL_SCRIPT.new()
    currency_shop_panel.name = "CurrencyShopPanel"
    currency_shop_panel.backend = backend_client
    currency_shop_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    currency_shop_panel.visible = false
    hud_layer.add_child(currency_shop_panel)

    var shop_toggle := Button.new()
    shop_toggle.text = "SHOP"
    shop_toggle.anchor_left = 0.02
    shop_toggle.anchor_right = 0.02
    shop_toggle.anchor_top = 0.02
    shop_toggle.anchor_bottom = 0.02
    shop_toggle.offset_left = 420
    shop_toggle.offset_right = 510
    shop_toggle.offset_top = 12
    shop_toggle.offset_bottom = 52
    shop_toggle.z_index = 20
    shop_toggle.pressed.connect(func():
        currency_shop_panel.visible = not currency_shop_panel.visible
        if currency_shop_panel.visible:
            currency_shop_panel.call("refresh_wallet")
    )
    hud_layer.add_child(shop_toggle)

func _on_lobby_currency_changed(_result: Dictionary) -> void:
    # Re-read the authoritative wallet after a server-confirmed shop transaction.
    if is_instance_valid(backend_client) and backend_client.has_valid_session():
        backend_client.get_currency_wallet()

func _refresh_lobby_account_status() -> void:
    if not is_instance_valid(lobby_account_status_label):
        return
    var signed_in: bool = is_instance_valid(backend_client) and backend_client.has_valid_session()
    lobby_account_status_label.text = "ACCOUNT • SIGNED IN" if signed_in else "ACCOUNT • GUEST"
    lobby_account_status_label.add_theme_color_override("font_color", Color("#76E6B0") if signed_in else Color("#F2C477"))
    if not signed_in:
        if is_instance_valid(lobby_identity_label):
            lobby_identity_label.text = "GUEST PLAYER"
        if is_instance_valid(lobby_avatar_label):
            _set_lobby_character_badge("kael_vanguard")

func _on_lobby_wallet_received(wallet: Dictionary) -> void:
    if not is_instance_valid(lobby_wallet_label):
        return
    lobby_wallet_label.text = "DIAMONDS  %s     GOLD  %s" % [
        _format_lobby_amount(int(wallet.get("diamonds", 0))),
        _format_lobby_amount(int(wallet.get("goldCoins", 0)))
    ]

func _format_lobby_amount(value: int) -> String:
    if value >= 1000000:
        return "%.1fM" % (float(value) / 1000000.0)
    if value >= 1000:
        return "%.1fK" % (float(value) / 1000.0)
    return str(maxi(0, value))

func _open_lobby_mode(mode: String) -> void:
    if not is_instance_valid(matchmaking_panel):
        return
    var mode_index: int = int({"solo": 0, "duo": 1, "squad": 2}.get(mode, 0))
    if is_instance_valid(matchmaking_panel.mode_select):
        matchmaking_panel.mode_select.select(mode_index)
        matchmaking_panel.call("_refresh_controls")
    if is_instance_valid(squad_panel):
        squad_panel.visible = false
    matchmaking_panel.visible = true

func _open_lobby_section(section: String) -> void:
    match section:
        "shop":
            currency_shop_panel.visible = true
            currency_shop_panel.call("refresh_wallet")
        "collection":
            collection_panel.visible = true
            collection_panel.call("refresh_collection")
        "arsenal":
            weapon_catalog_panel.visible = true
        "account":
            account_panel.visible = true
        "profile":
            player_profile_panel.visible = true
            player_profile_panel.call("refresh_profile")
        "settings":
            settings_menu.visible = true
        "missions":
            missions_panel.visible = true
            missions_panel.call("refresh_missions")
        "history":
            match_history_panel.visible = true
            match_history_panel.call("refresh_history")
        "play":
            matchmaking_panel.call("_refresh_controls")
            matchmaking_panel.visible = true
        "squad":
            squad_panel.visible = true
            squad_panel.call("refresh_squad")
        "friends":
            friends_panel.visible = true
            friends_panel.call("refresh_friends")
        "royale":
            royale_emote_panel.visible = true
            royale_emote_panel.call("refresh")
        "events":
            lobby_status_label.text = "EVENTS • NOT AVAILABLE YET"

func _build_missions_panel() -> void:
    missions_panel = MISSIONS_PANEL_SCRIPT.new()
    missions_panel.name = "MissionsPanel"
    missions_panel.backend = backend_client
    if backend_client.has_signal("mission_claim_completed"):
        backend_client.mission_claim_completed.connect(_on_lobby_mission_claim_completed)
    missions_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    missions_panel.visible = false
    hud_layer.add_child(missions_panel)

func _build_squad_panel() -> void:
    squad_panel = SQUAD_PANEL_SCRIPT.new()
    squad_panel.name = "SquadPanel"
    squad_panel.backend = backend_client
    squad_panel.matchmaking_requested.connect(_open_lobby_mode)
    squad_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    squad_panel.visible = false
    hud_layer.add_child(squad_panel)

func _build_friends_panel() -> void:
    friends_panel = FRIENDS_PANEL_SCRIPT.new()
    friends_panel.name = "FriendsPanel"
    friends_panel.backend = backend_client
    friends_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    friends_panel.visible = false
    hud_layer.add_child(friends_panel)

func _build_player_profile_panel() -> void:
    player_profile_panel = PLAYER_PROFILE_PANEL_SCRIPT.new()
    player_profile_panel.name = "PlayerProfilePanel"
    player_profile_panel.backend = backend_client
    player_profile_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    player_profile_panel.visible = false
    hud_layer.add_child(player_profile_panel)

func _build_match_history_panel() -> void:
    match_history_panel = MATCH_HISTORY_PANEL_SCRIPT.new()
    match_history_panel.name = "MatchHistoryPanel"
    match_history_panel.backend = backend_client
    match_history_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    match_history_panel.visible = false
    hud_layer.add_child(match_history_panel)

func _build_lobby_hub() -> void:
    lobby_hub = Control.new()
    lobby_hub.name = "LandscapeLobbyHub"
    lobby_hub.set_anchors_preset(Control.PRESET_FULL_RECT)
    lobby_hub.mouse_filter = Control.MOUSE_FILTER_PASS
    lobby_hub.z_index = 15
    hud_layer.add_child(lobby_hub)

    lobby_backdrop = Control.new()
    var backdrop := lobby_backdrop
    backdrop.name = "VeyraLobbyAtmosphere"
    backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
    backdrop.draw.connect(func():
        var w := backdrop.size.x
        var h := backdrop.size.y
        backdrop.draw_rect(Rect2(Vector2.ZERO, backdrop.size), Color("#081522"), true)
        backdrop.draw_rect(Rect2(0, h * 0.56, w, h * 0.44), Color("#0b2030"), true)
        backdrop.draw_colored_polygon(PackedVector2Array([Vector2(0, h * 0.66), Vector2(w * 0.16, h * 0.48), Vector2(w * 0.31, h * 0.64), Vector2(w * 0.47, h * 0.45), Vector2(w * 0.66, h * 0.63), Vector2(w * 0.82, h * 0.50), Vector2(w, h * 0.65), Vector2(w, h), Vector2(0, h)]), Color("#102b3b"))
        backdrop.draw_arc(Vector2(w * 0.69, h * 0.42), minf(w, h) * 0.19, -2.8, 2.4, 48, Color("#4b8fb0", 0.22), 1.5, true)
        backdrop.draw_arc(Vector2(w * 0.69, h * 0.42), minf(w, h) * 0.23, -2.6, 2.2, 48, Color("#8ec7ff", 0.12), 1.0, true)
        for point in [Vector2(0.12, 0.18), Vector2(0.28, 0.29), Vector2(0.49, 0.14), Vector2(0.77, 0.19), Vector2(0.91, 0.31)]:
            backdrop.draw_circle(Vector2(point.x * w, point.y * h), 1.4, Color("#c9e7ff", 0.55))
        var t := Time.get_ticks_msec() / 1000.0
        for cloud_index in range(3):
            var cloud_x := fposmod(t * (5.0 + cloud_index * 1.4) + cloud_index * w * 0.39, w + 180.0) - 90.0
            var cloud_y := h * (0.25 + cloud_index * 0.075)
            var cloud_color := Color("#8fb4c8", 0.035 + cloud_index * 0.008)
            backdrop.draw_circle(Vector2(cloud_x, cloud_y), 24.0 + cloud_index * 5.0, cloud_color)
            backdrop.draw_circle(Vector2(cloud_x + 25.0, cloud_y - 5.0), 19.0 + cloud_index * 4.0, cloud_color)
            backdrop.draw_circle(Vector2(cloud_x + 48.0, cloud_y + 2.0), 22.0 + cloud_index * 3.0, cloud_color)
        for particle_index in range(12):
            var px := fposmod(float(particle_index) * 83.0 + t * (8.0 + float(particle_index % 4) * 2.0), maxf(w, 1.0))
            var py := h * (0.22 + float(particle_index % 5) * 0.105) + sin(t * 1.4 + particle_index) * 7.0
            var pulse := 0.25 + 0.25 * (0.5 + 0.5 * sin(t * 2.0 + particle_index))
            backdrop.draw_circle(Vector2(px, py), 1.0 + float(particle_index % 2) * 0.6, Color("#a9dcff", pulse))
    )
    lobby_hub.add_child(backdrop)

    var top := PanelContainer.new()
    top.anchor_left = 0.015
    top.anchor_right = 0.985
    top.anchor_top = 0.015
    top.anchor_bottom = 0.015
    top.offset_bottom = 72
    lobby_hub.add_child(top)
    var top_row := HBoxContainer.new()
    top_row.add_theme_constant_override("separation", 18)
    top.add_child(top_row)

    var brand := Label.new()
    brand.text = "ZERO SURVIVORS"
    brand.add_theme_font_size_override("font_size", 24)
    brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top_row.add_child(brand)

    lobby_wallet_label = Button.new()
    lobby_wallet_label.text = "DIAMONDS  —     GOLD  —"
    lobby_wallet_label.tooltip_text = "Open Shop and view your server wallet"
    lobby_wallet_label.custom_minimum_size = Vector2(210, 42)
    lobby_wallet_label.add_theme_font_size_override("font_size", 15)
    lobby_wallet_label.pressed.connect(_open_lobby_section.bind("shop"))
    top_row.add_child(lobby_wallet_label)

    lobby_account_status_label = Label.new()
    lobby_account_status_label.text = "ACCOUNT • CHECKING"
    lobby_account_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    lobby_account_status_label.add_theme_font_size_override("font_size", 13)
    top_row.add_child(lobby_account_status_label)

    lobby_avatar_label = Button.new()
    lobby_avatar_label.text = "KV"
    lobby_avatar_label.tooltip_text = "Choose your character"
    lobby_avatar_label.custom_minimum_size = Vector2(46, 42)
    lobby_avatar_label.add_theme_font_size_override("font_size", 15)
    lobby_avatar_label.add_theme_color_override("font_color", Color("#8EC7FF"))
    lobby_avatar_label.pressed.connect(_open_lobby_section.bind("collection"))
    top_row.add_child(lobby_avatar_label)
    lobby_mastery_badge_label = Label.new()
    lobby_mastery_badge_label.text = ""
    lobby_mastery_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lobby_mastery_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    lobby_mastery_badge_label.add_theme_font_size_override("font_size", 9)
    lobby_mastery_badge_label.add_theme_color_override("font_color", Color("#101820"))
    lobby_mastery_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lobby_mastery_badge_label.visible = false
    lobby_avatar_label.add_child(lobby_mastery_badge_label)
    lobby_mastery_badge_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    lobby_mastery_badge_label.position = Vector2(-20, -15)
    lobby_mastery_badge_label.size = Vector2(20, 14)

    lobby_identity_label = Label.new()
    lobby_identity_label.text = "GUEST PLAYER"
    lobby_identity_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    lobby_identity_label.add_theme_font_size_override("font_size", 13)
    top_row.add_child(lobby_identity_label)

    var profile := Button.new()
    profile.text = "PROFILE"
    profile.custom_minimum_size = Vector2(112, 42)
    profile.pressed.connect(_open_lobby_section.bind("profile"))
    top_row.add_child(profile)

    var nav := PanelContainer.new()
    nav.anchor_left = 0.02
    nav.anchor_top = 0.5
    nav.anchor_bottom = 0.5
    nav.offset_top = -132
    nav.offset_bottom = 132
    nav.offset_right = 176
    lobby_hub.add_child(nav)
    var nav_col := VBoxContainer.new()
    nav_col.add_theme_constant_override("separation", 8)
    nav.add_child(nav_col)

    for item in [
        {"label":"SHOP", "id":"shop"},
        {"label":"COLLECTION", "id":"collection"},
        {"label":"ARSENAL", "id":"arsenal"},
        {"label":"MISSIONS", "id":"missions"},
        {"label":"MATCH HISTORY", "id":"history"},
        {"label":"ACCOUNT", "id":"account"},
        {"label":"ROYALE EMOTES", "id":"royale"},
        {"label":"FRIENDS", "id":"friends"},
        {"label":"SQUAD", "id":"squad"},
        {"label":"SETTINGS", "id":"settings"}
    ]:
        var button := Button.new()
        button.text = str(item.label)
        button.custom_minimum_size = Vector2(154, 38)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.pressed.connect(_open_lobby_section.bind(str(item.id)))
        nav_col.add_child(button)
        lobby_nav_buttons[str(item.id)] = button

    var feature_card := PanelContainer.new()
    feature_card.anchor_left = 0.205
    feature_card.anchor_right = 0.785
    feature_card.anchor_top = 0.17
    feature_card.anchor_bottom = 0.80
    feature_card.offset_left = 0
    feature_card.offset_right = 0
    feature_card.offset_top = 0
    feature_card.offset_bottom = 0
    feature_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lobby_hub.add_child(feature_card)
    var feature_column := VBoxContainer.new()
    feature_column.add_theme_constant_override("separation", 12)
    feature_card.add_child(feature_column)

    var eyebrow := Label.new()
    eyebrow.text = "VEYRA ISLAND  /  SEASON ZERO"
    eyebrow.add_theme_font_size_override("font_size", 13)
    eyebrow.add_theme_color_override("font_color", Color("#8EC7FF"))
    feature_column.add_child(eyebrow)

    var welcome := Label.new()
    welcome.text = "YOUR NEXT\nSURVIVAL STORY"
    welcome.add_theme_font_size_override("font_size", 38)
    welcome.add_theme_color_override("font_color", Color("#FFFFFF"))
    feature_column.add_child(welcome)

    var progression_card := PanelContainer.new()
    progression_card.custom_minimum_size = Vector2(0, 66)
    feature_column.add_child(progression_card)
    var progression_column := VBoxContainer.new()
    progression_column.add_theme_constant_override("separation", 5)
    progression_card.add_child(progression_column)
    lobby_level_label = Label.new()
    lobby_level_label.text = "PLAYER LEVEL  —     XP  — / —"
    lobby_level_label.add_theme_font_size_override("font_size", 14)
    progression_column.add_child(lobby_level_label)
    lobby_xp_bar = ProgressBar.new()
    lobby_xp_bar.min_value = 0
    lobby_xp_bar.max_value = 100
    lobby_xp_bar.value = 0
    lobby_xp_bar.show_percentage = false
    lobby_xp_bar.custom_minimum_size = Vector2(0, 10)
    progression_column.add_child(lobby_xp_bar)

    var description := Label.new()
    description.text = "Drop into Veyra Island. Build your squad, choose your hero, and be the last team standing."
    description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    description.custom_minimum_size = Vector2(480, 44)
    description.add_theme_color_override("font_color", Color("#B7C6D8"))
    feature_column.add_child(description)

    var divider := HSeparator.new()
    feature_column.add_child(divider)
    var highlights := HBoxContainer.new()
    highlights.add_theme_constant_override("separation", 12)
    feature_column.add_child(highlights)
    for stat in [
        {"value":"10 MIN", "caption":"MATCH"},
        {"value":"50", "caption":"SURVIVORS"},
        {"value":"3 MODES", "caption":"SOLO • DUO • SQUAD"}
    ]:
        var stat_panel := PanelContainer.new()
        stat_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        highlights.add_child(stat_panel)
        var stat_col := VBoxContainer.new()
        stat_col.add_theme_constant_override("separation", 2)
        stat_panel.add_child(stat_col)
        var stat_value := Label.new()
        stat_value.text = str(stat.value)
        stat_value.add_theme_font_size_override("font_size", 21)
        stat_value.add_theme_color_override("font_color", Color("#FFFFFF"))
        stat_col.add_child(stat_value)
        var stat_caption := Label.new()
        stat_caption.text = str(stat.caption)
        stat_caption.add_theme_font_size_override("font_size", 11)
        stat_caption.add_theme_color_override("font_color", Color("#8FA5BE"))
        stat_col.add_child(stat_caption)

    var mode_heading := Label.new()
    mode_heading.text = "CHOOSE YOUR DROP"
    mode_heading.add_theme_font_size_override("font_size", 12)
    mode_heading.add_theme_color_override("font_color", Color("#8EC7FF"))
    feature_column.add_child(mode_heading)

    var mode_row := HBoxContainer.new()
    mode_row.add_theme_constant_override("separation", 10)
    feature_column.add_child(mode_row)
    for mode_item in [
        {"label":"SOLO", "mode":"solo"},
        {"label":"DUO", "mode":"duo"},
        {"label":"SQUAD", "mode":"squad"}
    ]:
        var mode_button := Button.new()
        mode_button.text = str(mode_item.label)
        mode_button.custom_minimum_size = Vector2(104, 42)
        mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        mode_button.pressed.connect(_open_lobby_mode.bind(str(mode_item.mode)))
        mode_row.add_child(mode_button)

    var hero_card := PanelContainer.new()
    hero_card.anchor_left = 0.805
    hero_card.anchor_right = 0.985
    hero_card.anchor_top = 0.23
    hero_card.anchor_bottom = 0.73
    lobby_hub.add_child(hero_card)
    var hero_column := VBoxContainer.new()
    hero_column.add_theme_constant_override("separation", 7)
    hero_column.alignment = BoxContainer.ALIGNMENT_CENTER
    hero_card.add_child(hero_column)
    var hero_eyebrow := Label.new()
    hero_eyebrow.text = "ACTIVE HERO"
    hero_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hero_eyebrow.add_theme_font_size_override("font_size", 11)
    hero_eyebrow.add_theme_color_override("font_color", Color("#8EC7FF"))
    hero_column.add_child(hero_eyebrow)
    lobby_hero_portrait = HERO_PORTRAIT_SCRIPT.new()
    lobby_hero_portrait.custom_minimum_size = Vector2(88, 104)
    lobby_hero_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    lobby_hero_portrait.visible = false
    hero_column.add_child(lobby_hero_portrait)
    var hero_preview_container := SubViewportContainer.new()
    hero_preview_container.name = "LobbyHero3DPreviewContainer"
    hero_preview_container.custom_minimum_size = Vector2(156, 168)
    hero_preview_container.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    hero_preview_container.stretch = true
    hero_column.add_child(hero_preview_container)
    lobby_hero_preview_viewport = SubViewport.new()
    lobby_hero_preview_viewport.name = "LobbyHero3DPreviewViewport"
    lobby_hero_preview_viewport.size = Vector2i(320, 340)
    lobby_hero_preview_viewport.transparent_bg = false
    lobby_hero_preview_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
    hero_preview_container.add_child(lobby_hero_preview_viewport)
    var hero_preview_world := Node3D.new()
    hero_preview_world.name = "LobbyHeroPreviewWorld"
    lobby_hero_preview_viewport.add_child(hero_preview_world)
    var hero_preview_camera := Camera3D.new()
    hero_preview_camera.position = Vector3(0.22, 1.12, 5.05)
    hero_preview_camera.look_at(Vector3(0.22, 1.0, 0.0))
    hero_preview_camera.current = true
    hero_preview_world.add_child(hero_preview_camera)
    var hero_preview_light := DirectionalLight3D.new()
    hero_preview_light.rotation_degrees = Vector3(-32.0, -25.0, 0.0)
    hero_preview_light.light_energy = 1.2
    hero_preview_light.shadow_enabled = false
    hero_preview_world.add_child(hero_preview_light)
    var hero_preview_fill := OmniLight3D.new()
    hero_preview_fill.position = Vector3(2.0, 1.5, 2.0)
    hero_preview_fill.light_energy = 0.4
    hero_preview_fill.omni_range = 6.0
    hero_preview_world.add_child(hero_preview_fill)
    lobby_hero_preview = HERO_VISUAL_SCRIPT.new()
    lobby_hero_preview.name = "LobbyActiveHero3D"
    hero_preview_world.add_child(lobby_hero_preview)
    lobby_hero_preview.call("build", "kael_vanguard")
    lobby_pet_preview = PET_VISUAL_SCRIPT.new()
    lobby_pet_preview.name = "LobbyEquippedPet3D"
    hero_preview_world.add_child(lobby_pet_preview)
    lobby_pet_preview.call("build", "")
    lobby_hero_title = Label.new()
    lobby_hero_title.text = "KAEL"
    lobby_hero_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lobby_hero_title.add_theme_font_size_override("font_size", 17)
    hero_column.add_child(lobby_hero_title)
    lobby_hero_role = Label.new()
    lobby_hero_role.text = "VANGUARD"
    lobby_hero_role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lobby_hero_role.add_theme_font_size_override("font_size", 11)
    lobby_hero_role.add_theme_color_override("font_color", Color("#A9BBD0"))
    hero_column.add_child(lobby_hero_role)
    var change_hero := Button.new()
    change_hero.text = "VIEW HEROES"
    change_hero.pressed.connect(_open_lobby_section.bind("collection"))
    hero_column.add_child(change_hero)

    var profile_card := PanelContainer.new()
    profile_card.anchor_left = 0.805
    profile_card.anchor_right = 0.985
    profile_card.anchor_top = 0.755
    profile_card.anchor_bottom = 0.91
    lobby_hub.add_child(profile_card)
    var profile_column := VBoxContainer.new()
    profile_column.add_theme_constant_override("separation", 3)
    profile_card.add_child(profile_column)
    var profile_heading := Label.new()
    profile_heading.text = "PLAYER OVERVIEW"
    profile_heading.add_theme_font_size_override("font_size", 10)
    profile_heading.add_theme_color_override("font_color", Color("#8EC7FF"))
    profile_column.add_child(profile_heading)
    var identity_row := HBoxContainer.new()
    identity_row.add_theme_constant_override("separation", 8)
    profile_column.add_child(identity_row)
    lobby_profile_name_label = Label.new()
    lobby_profile_name_label.text = "GUEST PLAYER"
    lobby_profile_name_label.add_theme_font_size_override("font_size", 16)
    lobby_profile_name_label.clip_text = true
    lobby_profile_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    identity_row.add_child(lobby_profile_name_label)
    lobby_profile_title_label = Label.new()
    lobby_profile_title_label.text = ""
    lobby_profile_title_label.add_theme_font_size_override("font_size", 10)
    lobby_profile_title_label.add_theme_color_override("font_color", Color("#FFD166"))
    lobby_profile_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    lobby_profile_title_label.visible = false
    identity_row.add_child(lobby_profile_title_label)
    lobby_profile_stats_label = Label.new()
    lobby_profile_stats_label.text = "CAREER  •  Sign in to load"
    lobby_profile_stats_label.add_theme_font_size_override("font_size", 10)
    lobby_profile_stats_label.add_theme_color_override("font_color", Color("#B7C6D8"))
    profile_column.add_child(lobby_profile_stats_label)
    lobby_profile_cosmetics_label = Label.new()
    lobby_profile_cosmetics_label.text = "MASTERY GIFTS  •  NONE"
    lobby_profile_cosmetics_label.add_theme_font_size_override("font_size", 9)
    lobby_profile_cosmetics_label.add_theme_color_override("font_color", Color("#FFD166"))
    lobby_profile_cosmetics_label.clip_text = true
    profile_column.add_child(lobby_profile_cosmetics_label)
    lobby_profile_win_rate_label = Label.new()
    lobby_profile_win_rate_label.text = "CAREER WIN RATE  •  —"
    lobby_profile_win_rate_label.add_theme_font_size_override("font_size", 9)
    lobby_profile_win_rate_label.add_theme_color_override("font_color", Color("#8EC7FF"))
    profile_column.add_child(lobby_profile_win_rate_label)
    lobby_profile_win_rate_bar = ProgressBar.new()
    lobby_profile_win_rate_bar.custom_minimum_size = Vector2(0, 7)
    lobby_profile_win_rate_bar.max_value = 100.0
    lobby_profile_win_rate_bar.value = 0.0
    lobby_profile_win_rate_bar.show_percentage = false
    profile_column.add_child(lobby_profile_win_rate_bar)
    var open_profile := Button.new()
    open_profile.text = "VIEW PROFILE"
    open_profile.custom_minimum_size = Vector2(0, 30)
    open_profile.pressed.connect(_open_lobby_section.bind("profile"))
    profile_column.add_child(open_profile)

    var missions_card := PanelContainer.new()
    missions_card.anchor_left = 0.205
    missions_card.anchor_right = 0.785
    missions_card.anchor_top = 0.815
    missions_card.anchor_bottom = 0.935
    lobby_hub.add_child(missions_card)
    var missions_row := HBoxContainer.new()
    missions_row.add_theme_constant_override("separation", 10)
    missions_card.add_child(missions_row)
    var missions_column := VBoxContainer.new()
    missions_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    missions_column.add_theme_constant_override("separation", 3)
    missions_row.add_child(missions_column)
    var missions_heading := Label.new()
    missions_heading.text = "DAILY MISSIONS"
    missions_heading.add_theme_font_size_override("font_size", 11)
    missions_heading.add_theme_color_override("font_color", Color("#8EC7FF"))
    missions_column.add_child(missions_heading)
    lobby_mission_reset_label = Label.new()
    lobby_mission_reset_label.text = "DAILY RESET  •  --H --M"
    lobby_mission_reset_label.add_theme_font_size_override("font_size", 9)
    lobby_mission_reset_label.add_theme_color_override("font_color", Color("#8FA5BE"))
    missions_column.add_child(lobby_mission_reset_label)
    lobby_missions_label = Label.new()
    lobby_missions_label.text = "Sign in to load today's missions."
    lobby_missions_label.add_theme_font_size_override("font_size", 12)
    lobby_missions_label.add_theme_color_override("font_color", Color("#D7E4F2"))
    lobby_missions_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    missions_column.add_child(lobby_missions_label)
    lobby_missions_list = VBoxContainer.new()
    lobby_missions_list.add_theme_constant_override("separation", 4)
    lobby_missions_list.visible = false
    missions_column.add_child(lobby_missions_list)
    var open_missions := Button.new()
    open_missions.text = "MISSION BOARD"
    open_missions.custom_minimum_size = Vector2(130, 38)
    open_missions.pressed.connect(_open_lobby_section.bind("missions"))
    missions_row.add_child(open_missions)

    var social_card := PanelContainer.new()
    social_card.anchor_left = 0.02
    social_card.anchor_right = 0.195
    social_card.anchor_top = 0.79
    social_card.anchor_bottom = 0.965
    lobby_hub.add_child(social_card)
    var social_column := VBoxContainer.new()
    social_column.add_theme_constant_override("separation", 5)
    social_card.add_child(social_column)
    var social_heading := Label.new()
    social_heading.text = "SOCIAL HUB"
    social_heading.add_theme_font_size_override("font_size", 11)
    social_heading.add_theme_color_override("font_color", Color("#8EC7FF"))
    social_column.add_child(social_heading)
    lobby_social_status_label = Label.new()
    lobby_social_status_label.text = "Friends & squad"
    lobby_social_status_label.add_theme_font_size_override("font_size", 10)
    lobby_social_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    social_column.add_child(lobby_social_status_label)
    var social_actions := HBoxContainer.new()
    social_actions.add_theme_constant_override("separation", 4)
    social_column.add_child(social_actions)
    var friends_button := Button.new()
    friends_button.text = "FRIENDS"
    friends_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    friends_button.pressed.connect(_open_lobby_section.bind("friends"))
    social_actions.add_child(friends_button)
    var squad_button := Button.new()
    squad_button.text = "SQUAD"
    squad_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    squad_button.pressed.connect(_open_lobby_section.bind("squad"))
    social_actions.add_child(squad_button)

    lobby_notification_button = Button.new()
    lobby_notification_button.text = "INBOX  •  0"
    lobby_notification_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    lobby_notification_button.pressed.connect(_toggle_lobby_notifications)
    social_column.add_child(lobby_notification_button)

    lobby_notification_panel = PanelContainer.new()
    lobby_notification_panel.name = "LobbyNotificationCentre"
    lobby_notification_panel.anchor_left = 0.5
    lobby_notification_panel.anchor_right = 0.5
    lobby_notification_panel.anchor_top = 0.5
    lobby_notification_panel.anchor_bottom = 0.5
    lobby_notification_panel.offset_left = -250
    lobby_notification_panel.offset_right = 250
    lobby_notification_panel.offset_top = -150
    lobby_notification_panel.offset_bottom = 150
    lobby_notification_panel.z_index = 40
    lobby_notification_panel.visible = false
    lobby_hub.add_child(lobby_notification_panel)
    var inbox_column := VBoxContainer.new()
    inbox_column.add_theme_constant_override("separation", 12)
    lobby_notification_panel.add_child(inbox_column)
    var inbox_header := HBoxContainer.new()
    inbox_column.add_child(inbox_header)
    var inbox_title := Label.new()
    inbox_title.text = "NOTIFICATION CENTRE"
    inbox_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    inbox_title.add_theme_font_size_override("font_size", 18)
    inbox_header.add_child(inbox_title)
    var inbox_close := Button.new()
    inbox_close.text = "CLOSE"
    inbox_close.pressed.connect(func(): lobby_notification_panel.visible = false)
    inbox_header.add_child(inbox_close)
    lobby_notification_summary = Label.new()
    lobby_notification_summary.text = "Waiting for social updates."
    lobby_notification_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    inbox_column.add_child(lobby_notification_summary)
    lobby_notification_refresh_button = Button.new()
    lobby_notification_refresh_button.text = "REFRESH INVITATIONS"
    lobby_notification_refresh_button.pressed.connect(_start_lobby_notification_refresh)
    inbox_column.add_child(lobby_notification_refresh_button)
    var friend_inbox := Button.new()
    friend_inbox.text = "OPEN FRIEND REQUESTS"
    friend_inbox.pressed.connect(func():
        lobby_notification_panel.visible = false
        _open_lobby_section("friends")
    )
    inbox_column.add_child(friend_inbox)
    var squad_inbox := Button.new()
    squad_inbox.text = "OPEN SQUAD INVITATIONS"
    squad_inbox.pressed.connect(func():
        lobby_notification_panel.visible = false
        _open_lobby_section("squad")
    )
    inbox_column.add_child(squad_inbox)
    var inbox_note := Label.new()
    inbox_note.text = "Counts update when the server returns your friends and squad overview. No invitation is accepted automatically."
    inbox_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    inbox_note.add_theme_font_size_override("font_size", 11)
    inbox_column.add_child(inbox_note)

    lobby_invite_toast = PanelContainer.new()
    lobby_invite_toast.name = "LiveSquadInviteToast"
    lobby_invite_toast.anchor_left = 0.5
    lobby_invite_toast.anchor_right = 0.5
    lobby_invite_toast.anchor_top = 0.0
    lobby_invite_toast.anchor_bottom = 0.0
    lobby_invite_toast.offset_left = -260
    lobby_invite_toast.offset_right = 260
    lobby_invite_toast.offset_top = 88
    lobby_invite_toast.offset_bottom = 154
    lobby_invite_toast.z_index = 60
    lobby_invite_toast.visible = false
    lobby_hub.add_child(lobby_invite_toast)
    var invite_toast_row := HBoxContainer.new()
    invite_toast_row.add_theme_constant_override("separation", 10)
    lobby_invite_toast.add_child(invite_toast_row)
    lobby_invite_toast_label = Label.new()
    lobby_invite_toast_label.text = "NEW SQUAD INVITATION"
    lobby_invite_toast_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    lobby_invite_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    lobby_invite_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    invite_toast_row.add_child(lobby_invite_toast_label)
    var view_invite := Button.new()
    view_invite.text = "VIEW"
    view_invite.pressed.connect(_open_lobby_invite_toast)
    invite_toast_row.add_child(view_invite)
    var dismiss_invite := Button.new()
    dismiss_invite.text = "CLOSE"
    dismiss_invite.pressed.connect(_dismiss_lobby_invite_toast)
    invite_toast_row.add_child(dismiss_invite)

    var play := Button.new()
    play.text = "PLAY  •  SOLO / DUO / SQUAD"
    play.anchor_left = 0.5
    play.anchor_right = 0.5
    play.anchor_top = 1.0
    play.anchor_bottom = 1.0
    play.offset_left = -175
    play.offset_right = 175
    play.offset_top = -82
    play.offset_bottom = -20
    play.custom_minimum_size = Vector2(350, 58)
    play.add_theme_font_size_override("font_size", 21)
    play.pressed.connect(_open_lobby_section.bind("play"))
    lobby_hub.add_child(play)

    lobby_status_label = Label.new()
    lobby_status_label.anchor_left = 0.5
    lobby_status_label.anchor_right = 0.5
    lobby_status_label.anchor_top = 1.0
    lobby_status_label.anchor_bottom = 1.0
    lobby_status_label.offset_left = -180
    lobby_status_label.offset_right = 180
    lobby_status_label.offset_top = -116
    lobby_status_label.offset_bottom = -88
    lobby_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lobby_hub.add_child(lobby_status_label)

    if is_instance_valid(backend_client) and backend_client.has_valid_session():
        backend_client.get_currency_wallet()
        backend_client.get_player_profile()
        backend_client.get_missions()

func _on_lobby_friends_updated(result: Dictionary) -> void:
    if not is_instance_valid(lobby_social_status_label):
        return
    var friends: Array = result.get("friends", []) if result.get("friends", []) is Array else []
    var online_count := 0
    for friend in friends:
        if friend is Dictionary and bool(friend.get("online", false)):
            online_count += 1
    lobby_social_status_label.text = "%d FRIENDS  •  %d ONLINE" % [friends.size(), online_count]
    var requests: Array = result.get("incomingRequests", []) if result.get("incomingRequests", []) is Array else []
    lobby_friend_request_count = requests.size()
    lobby_friend_invite_previews.clear()
    for request in requests:
        if request is Dictionary:
            var sender := str(request.get("username", "PLAYER")).strip_edges()
            if sender.is_empty():
                sender = "PLAYER"
            lobby_friend_invite_previews.append(sender)
    _refresh_lobby_notification_summary()
    if lobby_notification_refreshing:
        lobby_notification_refresh_button.disabled = true
        lobby_notification_refresh_button.text = "REFRESHING SQUAD INVITATIONS..."
        backend_client.call("get_squad")

func _on_lobby_squad_updated(result: Dictionary) -> void:
    if not is_instance_valid(lobby_social_status_label):
        return
    var squad: Dictionary = result.get("squad", {}) if result.get("squad", {}) is Dictionary else {}
    var incoming: Array = result.get("incomingInvites", []) if result.get("incomingInvites", []) is Array else []
    lobby_squad_invite_count = incoming.size()
    lobby_squad_invite_previews.clear()
    for invite in incoming:
        if invite is Dictionary:
            var sender := str(invite.get("username", "PLAYER")).strip_edges()
            if sender.is_empty():
                sender = "PLAYER"
            lobby_squad_invite_previews.append(sender)
    _refresh_lobby_notification_summary()
    if lobby_notification_refreshing:
        _finish_lobby_notification_refresh("Invitations updated.")
    if squad.is_empty():
        lobby_social_status_label.text += "\nNO ACTIVE SQUAD"
        return
    var members: Array = squad.get("members", []) if squad.get("members", []) is Array else []
    var ready_count := 0
    for member in members:
        if member is Dictionary and bool(member.get("ready", false)):
            ready_count += 1
    var friend_summary := lobby_social_status_label.text.split("\n")[0]
    lobby_social_status_label.text = "%s\nSQUAD  •  %d/%d READY" % [friend_summary, ready_count, members.size()]

func _start_lobby_notification_refresh() -> void:
    if lobby_notification_refreshing:
        return
    if not is_instance_valid(backend_client) or not backend_client.has_valid_session():
        _finish_lobby_notification_refresh("Sign in to refresh invitations.")
        return
    lobby_notification_refreshing = true
    lobby_notification_refresh_button.disabled = true
    lobby_notification_refresh_button.text = "REFRESHING FRIEND REQUESTS..."
    lobby_notification_summary.text = "Refreshing friend requests..."
    backend_client.call("get_friends")

func _toggle_lobby_notifications() -> void:
    if is_instance_valid(lobby_notification_panel):
        lobby_notification_panel.visible = not lobby_notification_panel.visible
        if lobby_notification_panel.visible:
            lobby_new_squad_invite = false
            if is_instance_valid(lobby_invite_toast):
                lobby_invite_toast.visible = false
            _refresh_lobby_notification_summary()

func _on_lobby_squad_invite_received(event: Dictionary) -> void:
    var sender := str(event.get("fromUsername", "A player")).strip_edges()
    if sender.is_empty():
        sender = "A player"
    lobby_new_squad_invite = true
    _refresh_lobby_notification_summary()
    if is_instance_valid(lobby_notification_summary):
        lobby_notification_summary.text = "NEW LIVE SQUAD INVITATION • %s\n\n%s" % [sender, lobby_notification_summary.text]
    if is_instance_valid(lobby_invite_toast_label):
        lobby_invite_toast_label.text = "%s invited you to a squad." % sender
    if is_instance_valid(lobby_invite_toast):
        lobby_invite_toast.visible = true

func _open_lobby_invite_toast() -> void:
    _dismiss_lobby_invite_toast()
    lobby_new_squad_invite = false
    _refresh_lobby_notification_summary()
    _open_lobby_section("squad")

func _dismiss_lobby_invite_toast() -> void:
    if is_instance_valid(lobby_invite_toast):
        lobby_invite_toast.visible = false

func _refresh_lobby_notification_summary() -> void:
    var total := lobby_friend_request_count + lobby_squad_invite_count
    if is_instance_valid(lobby_notification_button):
        var new_marker := "  •  NEW" if lobby_new_squad_invite else ""
        lobby_notification_button.text = "INBOX  •  %d%s" % [total, new_marker]
    if is_instance_valid(lobby_notification_summary):
        var preview_lines := PackedStringArray()
        preview_lines.append("FRIEND REQUESTS  •  %d" % lobby_friend_request_count)
        if lobby_friend_invite_previews.is_empty():
            preview_lines.append("  No pending friend requests")
        else:
            for index in range(mini(3, lobby_friend_invite_previews.size())):
                preview_lines.append("  • %s" % lobby_friend_invite_previews[index])
            if lobby_friend_invite_previews.size() > 3:
                preview_lines.append("  +%d more" % (lobby_friend_invite_previews.size() - 3))
        preview_lines.append("SQUAD INVITATIONS  •  %d" % lobby_squad_invite_count)
        if lobby_squad_invite_previews.is_empty():
            preview_lines.append("  No pending squad invitations")
        else:
            for index in range(mini(3, lobby_squad_invite_previews.size())):
                preview_lines.append("  • %s" % lobby_squad_invite_previews[index])
            if lobby_squad_invite_previews.size() > 3:
                preview_lines.append("  +%d more" % (lobby_squad_invite_previews.size() - 3))
        preview_lines.append("TOTAL PENDING  •  %d" % total)
        lobby_notification_summary.text = "\n".join(preview_lines)

    var friends_button: Button = lobby_nav_buttons.get("friends")
    if is_instance_valid(friends_button):
        friends_button.text = "FRIENDS" if lobby_friend_request_count == 0 else "FRIENDS  •  %d" % lobby_friend_request_count
    var squad_button: Button = lobby_nav_buttons.get("squad")
    if is_instance_valid(squad_button):
        var squad_new_marker := "  •  NEW" if lobby_new_squad_invite else ""
        squad_button.text = "SQUAD%s%s" % [
            "" if lobby_squad_invite_count == 0 else "  •  %d" % lobby_squad_invite_count,
            squad_new_marker
        ]

func _on_lobby_mission_claim_completed(_result: Dictionary) -> void:
    # Keep the lobby preview and wallet in sync after a server-confirmed claim.
    if is_instance_valid(backend_client) and backend_client.has_valid_session():
        backend_client.get_missions()
    if is_instance_valid(currency_shop_panel):
        currency_shop_panel.call("refresh_wallet")

func _on_lobby_missions_received(result: Dictionary) -> void:
    if not is_instance_valid(lobby_missions_label) or not is_instance_valid(lobby_missions_list):
        return
    for child in lobby_missions_list.get_children():
        child.queue_free()
    if not bool(result.get("progressEnabled", false)):
        lobby_missions_list.visible = false
        lobby_missions_label.visible = true
        lobby_missions_label.text = "Mission progress is temporarily unavailable."
        return
    var missions: Array = result.get("missions", []) if result.get("missions", []) is Array else []
    var displayed := 0
    for value in missions:
        if not value is Dictionary:
            continue
        var mission: Dictionary = value
        if str(mission.get("category", "daily")) != "daily" or bool(mission.get("claimed", false)):
            continue
        var title := str(mission.get("title", "Daily mission"))
        var progress := maxf(0.0, float(mission.get("progress", 0)))
        var target := maxf(0.0, float(mission.get("target", 0)))
        var reward := int(mission.get("rewardGoldCoins", 0))
        var row := VBoxContainer.new()
        row.add_theme_constant_override("separation", 1)
        lobby_missions_list.add_child(row)
        var line := HBoxContainer.new()
        row.add_child(line)
        var title_label := Label.new()
        title_label.text = title
        title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        title_label.add_theme_font_size_override("font_size", 11)
        title_label.clip_text = true
        line.add_child(title_label)
        var progress_label := Label.new()
        progress_label.text = "READY  •  %d GOLD" % reward if bool(mission.get("claimable", false)) else "%s/%s  •  %d GOLD" % [str(mission.get("progress", 0)), str(mission.get("target", 0)), reward]
        progress_label.add_theme_font_size_override("font_size", 10)
        progress_label.add_theme_color_override("font_color", Color("#8EC7FF"))
        line.add_child(progress_label)
        var meter := ProgressBar.new()
        meter.custom_minimum_size = Vector2(0, 5)
        meter.max_value = maxf(target, 1.0)
        meter.value = clampf(progress, 0.0, meter.max_value)
        meter.show_percentage = false
        row.add_child(meter)
        displayed += 1
        if displayed >= 2:
            break
    lobby_missions_label.visible = displayed == 0
    lobby_missions_label.text = "No unclaimed daily missions." if displayed == 0 else ""
    lobby_missions_list.visible = displayed > 0

func _refresh_lobby_progression(progression: Dictionary) -> void:
    if not is_instance_valid(lobby_level_label) or not is_instance_valid(lobby_xp_bar):
        return
    var level := int(progression.get("level", 0))
    var xp := int(progression.get("xp", 0))
    var next_level_xp := int(progression.get("xpToNextLevel", 0))
    if level <= 0 or next_level_xp <= 0:
        lobby_level_label.text = "PLAYER LEVEL  —     XP PROGRESSION NOT SYNCED"
        lobby_xp_bar.value = 0
        return
    var previous_level := last_known_player_level
    var current_xp := maxi(0, xp)
    lobby_level_label.text = "PLAYER LEVEL  %d     XP  %s / %s" % [level, _format_lobby_amount(current_xp), _format_lobby_amount(next_level_xp)]
    lobby_xp_bar.value = clampf((float(current_xp) / float(next_level_xp)) * 100.0, 0.0, 100.0)
    last_known_player_level = level
    if previous_level > 0 and level > previous_level:
        _show_level_up_celebration(level)

func _show_level_up_celebration(new_level: int) -> void:
    if not is_instance_valid(hud_layer):
        return
    if is_instance_valid(level_up_overlay):
        level_up_overlay.queue_free()
    level_up_overlay = PanelContainer.new()
    level_up_overlay.name = "LevelUpCelebration"
    level_up_overlay.z_index = 80
    level_up_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    level_up_overlay.anchor_left = 0.5
    level_up_overlay.anchor_right = 0.5
    level_up_overlay.anchor_top = 0.18
    level_up_overlay.anchor_bottom = 0.18
    level_up_overlay.offset_left = -150
    level_up_overlay.offset_right = 150
    level_up_overlay.offset_top = 0
    level_up_overlay.offset_bottom = 76
    level_up_overlay.modulate.a = 0.0
    hud_layer.add_child(level_up_overlay)
    var content := VBoxContainer.new()
    content.alignment = BoxContainer.ALIGNMENT_CENTER
    level_up_overlay.add_child(content)
    var title := Label.new()
    title.text = "LEVEL UP!"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 24)
    title.add_theme_color_override("font_color", Color("#FFD166"))
    content.add_child(title)
    var detail := Label.new()
    detail.text = "YOU REACHED LEVEL %d" % new_level
    detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    detail.add_theme_font_size_override("font_size", 15)
    content.add_child(detail)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(level_up_overlay, "modulate:a", 1.0, 0.25)
    tween.tween_property(level_up_overlay, "position:y", -12.0, 0.25).from(0.0)
    tween.set_parallel(false)
    tween.tween_interval(2.4)
    tween.tween_property(level_up_overlay, "modulate:a", 0.0, 0.35)
    tween.tween_callback(func():
        if is_instance_valid(level_up_overlay):
            level_up_overlay.queue_free()
            level_up_overlay = null
    )

func _on_lobby_profile_received(profile: Dictionary) -> void:
    if not is_instance_valid(lobby_profile_name_label) or not is_instance_valid(lobby_profile_stats_label):
        return
    var stats: Dictionary = profile.get("stats", {}) if profile.get("stats", {}) is Dictionary else {}
    var progression: Dictionary = profile.get("progression", {}) if profile.get("progression", {}) is Dictionary else {}
    _refresh_lobby_progression(progression)
    var username := str(profile.get("username", "PLAYER"))
    var matches := int(stats.get("matchesPlayed", 0))
    var wins := int(stats.get("victories", 0))
    var win_rate := (float(wins) / float(matches)) * 100.0 if matches > 0 else 0.0
    var best_place := int(stats.get("bestPlacement", 0))
    lobby_profile_name_label.text = username.to_upper()
    if is_instance_valid(lobby_identity_label):
        lobby_identity_label.text = username.to_upper()
    var equipped: Dictionary = profile.get("equipped", {}) if profile.get("equipped", {}) is Dictionary else {}
    _set_lobby_character_badge(str(equipped.get("characterId", "kael_vanguard")))
    _set_lobby_3d_pet(str(equipped.get("petId", "")))
    var cosmetic_labels := {
        "profile_frame": "FRAME",
        "profile_title": "TITLE",
        "profile_badge": "BADGE",
        "skill_aura": "AURA"
    }
    var equipped_cosmetics: Variant = profile.get("equippedMasteryCosmetics", [])
    var cosmetic_summary: Array[String] = []
    if equipped_cosmetics is Array:
        for cosmetic in equipped_cosmetics:
            if cosmetic is Dictionary:
                var slot := str(cosmetic.get("slot", ""))
                if not str(cosmetic.get("rewardId", "")).is_empty():
                    cosmetic_summary.append(str(cosmetic_labels.get(slot, slot.to_upper())))
    if is_instance_valid(lobby_profile_cosmetics_label):
        lobby_profile_cosmetics_label.text = "MASTERY GIFTS  •  " + (" / ".join(cosmetic_summary) if not cosmetic_summary.is_empty() else "NONE")
    _apply_lobby_mastery_cosmetics(equipped_cosmetics)
    _apply_lobby_profile_title(equipped_cosmetics)
    lobby_profile_stats_label.text = "MATCHES %d  •  WINS %d  •  ELIMS %d" % [
        matches, wins, int(stats.get("totalKills", 0))
    ] + "\nBEST PLACE  %s  •  DAMAGE  %d" % [
        ("#%d" % best_place) if best_place > 0 else "—",
        int(stats.get("totalDamage", 0))
    ]
    if is_instance_valid(lobby_profile_win_rate_label):
        lobby_profile_win_rate_label.text = "CAREER WIN RATE  •  %.1f%%" % win_rate
    if is_instance_valid(lobby_profile_win_rate_bar):
        lobby_profile_win_rate_bar.value = clampf(win_rate, 0.0, 100.0)

func _set_lobby_3d_hero(character_id: String) -> void:
    if not is_instance_valid(lobby_hero_preview):
        return
    lobby_hero_preview.call("build", character_id)
    lobby_hero_preview.rotation = Vector3.ZERO

func _set_lobby_3d_pet(pet_id: String) -> void:
    if not is_instance_valid(lobby_pet_preview):
        return
    lobby_pet_preview.call("build", pet_id)

func _set_lobby_character_badge(character_id: String) -> void:
    if not is_instance_valid(lobby_avatar_label):
        return
    var portraits := {
        "kael_vanguard": {"initials": "KV", "name": "KAEL VANGUARD"},
        "nyra_flux": {"initials": "NF", "name": "NYRA FLUX"},
        "orion_spark": {"initials": "OS", "name": "ORION SPARK"}
    }
    var portrait: Dictionary = portraits.get(character_id, portraits["kael_vanguard"])
    lobby_avatar_label.text = str(portrait.get("initials", "KV"))
    lobby_avatar_label.tooltip_text = "SELECT CHARACTER • " + str(portrait.get("name", "KAEL VANGUARD"))



func _apply_lobby_profile_title(cosmetics: Variant) -> void:
    if not is_instance_valid(lobby_profile_title_label):
        return
    var title_level := 0
    if cosmetics is Array:
        for cosmetic in cosmetics:
            if not cosmetic is Dictionary:
                continue
            if str(cosmetic.get("slot", "")) != "profile_title":
                continue
            var reward_id := str(cosmetic.get("rewardId", ""))
            var parts := reward_id.split("_")
            if parts.size() != 4 or parts[0] != "mastery" or parts[2] != "profile" or parts[3] != "title":
                continue
            if not parts[1].is_valid_int():
                continue
            var candidate_level := int(parts[1])
            if candidate_level < 5 or candidate_level > 100 or candidate_level % 5 != 0:
                continue
            title_level = candidate_level
            break
    lobby_profile_title_label.visible = title_level > 0
    lobby_profile_title_label.text = "✦ LV %d TITLE" % title_level if title_level > 0 else ""
    lobby_profile_title_label.tooltip_text = "SERVER-EQUIPPED MASTERY TITLE" if title_level > 0 else ""
    var title_chip := StyleBoxFlat.new()
    title_chip.bg_color = Color("#292315")
    title_chip.border_color = Color("#FFD166") if title_level > 0 else Color("#292315")
    title_chip.set_border_width_all(1 if title_level > 0 else 0)
    title_chip.set_corner_radius_all(6)
    title_chip.content_margin_left = 7
    title_chip.content_margin_right = 7
    title_chip.content_margin_top = 3
    title_chip.content_margin_bottom = 3
    lobby_profile_title_label.add_theme_stylebox_override("normal", title_chip)

func _apply_lobby_mastery_cosmetics(cosmetics: Variant) -> void:
    if not is_instance_valid(lobby_avatar_label):
        return
    var frame_level := 0
    var badge_level := 0
    if cosmetics is Array:
        for cosmetic in cosmetics:
            if not cosmetic is Dictionary:
                continue
            var slot := str(cosmetic.get("slot", ""))
            var reward_id := str(cosmetic.get("rewardId", ""))
            var parts := reward_id.split("_")
            if parts.size() >= 3 and parts[0] == "mastery":
                var level := int(parts[1])
                if slot == "profile_frame":
                    frame_level = level
                elif slot == "profile_badge":
                    badge_level = level
    var frame_color := Color("#FFD166") if frame_level >= 40 else (Color("#B58BFF") if frame_level >= 20 else Color("#8EC7FF"))
    for state in ["normal", "hover", "pressed", "disabled"]:
        var style := StyleBoxFlat.new()
        style.bg_color = Color("#102235")
        style.border_color = frame_color if frame_level > 0 else Color("#38516A")
        style.set_border_width_all(3 if frame_level > 0 else 1)
        style.set_corner_radius_all(8)
        style.content_margin_left = 5
        style.content_margin_right = 5
        style.content_margin_top = 4
        style.content_margin_bottom = 4
        lobby_avatar_label.add_theme_stylebox_override("normal" if state == "normal" else state, style)
    if is_instance_valid(lobby_mastery_badge_label):
        lobby_mastery_badge_label.visible = badge_level > 0
        lobby_mastery_badge_label.text = "M%d" % badge_level if badge_level > 0 else ""
        var badge_style := StyleBoxFlat.new()
        badge_style.bg_color = Color("#FFD166")
        badge_style.set_corner_radius_all(4)
        lobby_mastery_badge_label.add_theme_stylebox_override("normal", badge_style)

func _on_lobby_loadout_visual_updated(character_id: String, pet_id: String) -> void:
    _set_lobby_character_badge(character_id)
    _set_lobby_3d_hero(character_id)
    _set_lobby_3d_pet(pet_id)
    if is_instance_valid(royale_emote_panel):
        royale_emote_panel.call("set_preview_character", character_id)
    if is_instance_valid(player) and not player.network_mode_enabled:
        player.set_server_character_id(character_id)
        player.set_server_pet_id(pet_id)
    # Keep the live gameplay HUD and selected hero in sync with the saved loadout.
    if is_instance_valid(character_select):
        for index in range(character_roster.size()):
            if str(character_roster[index].get("id", "")) == character_id:
                character_select.select(index)
                _on_character_selected(index)
                break

func _on_collection_panel_visibility_changed() -> void:
    if is_instance_valid(player):
        player.set_collection_preview_active(is_instance_valid(collection_panel) and collection_panel.visible)

func _build_royale_emote_panel() -> void:
    royale_emote_panel = ROYALE_EMOTE_PANEL_SCRIPT.new()
    royale_emote_panel.name = "RoyaleEmotePanel"
    royale_emote_panel.backend = backend_client
    royale_emote_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    royale_emote_panel.visible = false
    hud_layer.add_child(royale_emote_panel)

func _build_collection_panel() -> void:
    collection_panel = COLLECTION_PANEL_SCRIPT.new()
    collection_panel.name = "CharacterPetCollectionPanel"
    collection_panel.backend = backend_client
    collection_panel.loadout_visual_updated.connect(_on_lobby_loadout_visual_updated)
    collection_panel.visibility_changed.connect(_on_collection_panel_visibility_changed)
    collection_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    collection_panel.visible = false
    hud_layer.add_child(collection_panel)

    var collection_toggle := Button.new()
    collection_toggle.text = "COLLECTION"
    collection_toggle.anchor_left = 0.02
    collection_toggle.anchor_right = 0.02
    collection_toggle.anchor_top = 0.02
    collection_toggle.anchor_bottom = 0.02
    collection_toggle.offset_left = 520
    collection_toggle.offset_right = 650
    collection_toggle.offset_top = 12
    collection_toggle.offset_bottom = 52
    collection_toggle.z_index = 20
    collection_toggle.pressed.connect(func():
        collection_panel.visible = not collection_panel.visible
        if collection_panel.visible:
            collection_panel.call("refresh_collection")
    )
    hud_layer.add_child(collection_toggle)

func _build_weapon_catalog_panel() -> void:
    weapon_catalog_panel = WEAPON_CATALOG_PANEL_SCRIPT.new()
    weapon_catalog_panel.name = "WeaponCatalogPanel"
    weapon_catalog_panel.equip_requested.connect(_on_arsenal_equip_requested)
    hud_layer.add_child(weapon_catalog_panel)

func _build_inventory_ui() -> void:
    inventory_panel = PanelContainer.new()
    inventory_panel.anchor_left = 1.0
    inventory_panel.anchor_right = 1.0
    inventory_panel.anchor_top = 0.0
    inventory_panel.anchor_bottom = 0.0
    inventory_panel.offset_left = -250
    inventory_panel.offset_right = -18
    inventory_panel.offset_top = 94
    inventory_panel.offset_bottom = 350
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

    equip_gadget_button = Button.new()
    equip_gadget_button.text = "EQUIP ENERGY WALL"
    equip_gadget_button.disabled = true
    equip_gadget_button.pressed.connect(_equip_server_gadget)
    box.add_child(equip_gadget_button)

    use_field_kit_button = Button.new()
    use_field_kit_button.text = "USE FIELD KIT"
    use_field_kit_button.disabled = true
    use_field_kit_button.pressed.connect(func(): _use_server_item("field_kit"))
    box.add_child(use_field_kit_button)

    use_energy_cell_button = Button.new()
    use_energy_cell_button.text = "USE ENERGY CELL"
    use_energy_cell_button.disabled = true
    use_energy_cell_button.pressed.connect(func(): _use_server_item("energy_cell"))
    box.add_child(use_energy_cell_button)

    equip_pulse_carbine_button = Button.new()
    equip_pulse_carbine_button.text = "EQUIP PULSE CARBINE"
    equip_pulse_carbine_button.disabled = true
    equip_pulse_carbine_button.pressed.connect(func(): _equip_server_weapon("pulse_carbine"))
    box.add_child(equip_pulse_carbine_button)

    equip_nova_repeater_button = Button.new()
    equip_nova_repeater_button.text = "EQUIP NOVA REPEATER"
    equip_nova_repeater_button.disabled = true
    equip_nova_repeater_button.pressed.connect(func(): _equip_server_weapon("nova_repeater"))
    box.add_child(equip_nova_repeater_button)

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
    if is_instance_valid(player) and player.network_mode_enabled:
        _refresh_server_inventory_display()
        return
    inventory_label.text = String.chr(10).join(player.inventory.get_display_lines())

func _on_server_inventory_updated(inventory: Dictionary) -> void:
    server_inventory = inventory.duplicate(true)
    if is_instance_valid(weapon_catalog_panel):
        weapon_catalog_panel.call("set_server_inventory", server_inventory, is_instance_valid(player) and player.network_mode_enabled)
    var equipped: Dictionary = server_inventory.get("equipped", {}) if server_inventory.get("equipped", {}) is Dictionary else {}
    if is_instance_valid(player):
        player.set_authoritative_equipment({
            "tool": str(equipped.get("tool", "arc_tool")),
            "gadget": str(equipped.get("gadget", "")),
            "armorLevel": int(server_inventory.get("armorLevel", 0))
        })
    _refresh_server_inventory_display()

func _refresh_server_inventory_display() -> void:
    if not is_instance_valid(inventory_label):
        return
    var items: Dictionary = server_inventory.get("items", {}) if server_inventory.get("items", {}) is Dictionary else {}
    var equipped: Dictionary = server_inventory.get("equipped", {}) if server_inventory.get("equipped", {}) is Dictionary else {}
    var lines: Array[String] = []
    for item_id in items.keys():
        lines.append("%s  x%d" % [_server_item_name(str(item_id)), int(items[item_id])])
    if lines.is_empty():
        lines.append("Inventory empty")
    lines.append("TOOL: %s" % _server_item_name(str(equipped.get("tool", "arc_tool"))))
    lines.append("GADGET: %s" % _server_item_name(str(equipped.get("gadget", "none"))))
    lines.append("ARMOR LEVEL: %d / 3" % int(server_inventory.get("armorLevel", 0)))
    inventory_label.text = String.chr(10).join(lines)
    if is_instance_valid(equip_gadget_button):
        equip_gadget_button.disabled = not (is_instance_valid(player) and player.network_mode_enabled
            and int(items.get("barrier_pod", 0)) > 0
            and str(equipped.get("gadget", "")) != "barrier_pod")
    if is_instance_valid(deploy_energy_wall_button):
        deploy_energy_wall_button.disabled = not (is_instance_valid(player) and player.network_mode_enabled
            and str(equipped.get("gadget", "")) == "barrier_pod" and int(items.get("barrier_pod", 0)) > 0)
    var online: bool = is_instance_valid(player) and player.network_mode_enabled
    if is_instance_valid(use_field_kit_button):
        use_field_kit_button.disabled = not online or int(items.get("field_kit", 0)) <= 0
    if is_instance_valid(use_energy_cell_button):
        use_energy_cell_button.disabled = not online or int(items.get("energy_cell", 0)) <= 0
    if is_instance_valid(equip_pulse_carbine_button):
        equip_pulse_carbine_button.disabled = not online or int(items.get("pulse_carbine", 0)) <= 0 or str(equipped.get("tool", "")) == "pulse_carbine"
    if is_instance_valid(equip_nova_repeater_button):
        equip_nova_repeater_button.disabled = not online or int(items.get("nova_repeater", 0)) <= 0 or str(equipped.get("tool", "")) == "nova_repeater"

func _server_item_name(item_id: String) -> String:
    match item_id:
        "arc_tool": return "Arc Tool"
        "pulse_carbine": return "Pulse Carbine"
        "nova_repeater": return "Nova Repeater"
        "pulse_cell": return "Pulse Cell"
        "nova_charge": return "Nova Charge"
        "barrier_pod": return "Energy Wall"
        "field_kit": return "Field Kit"
        "armor_plate": return "Armor Plate"
        "energy_cell": return "Energy Cell"
        "vehicle_repair_kit": return "Vehicle Repair Kit"
        "none", "": return "NONE"
        _: return item_id.replace("_", " ").capitalize()

func _use_server_item(item_id: String) -> void:
    if is_instance_valid(backend_client) and backend_client.use_online_item(item_id):
        pickup_notice.text = "USING %s…" % _server_item_name(item_id).to_upper()
        notice_time = 2.5

func _on_item_use_updated(details: Dictionary) -> void:
    var updated_player: Dictionary = details.get("player", {}) if details.get("player", {}) is Dictionary else {}
    if not updated_player.is_empty():
        var max_health := maxi(1, int(updated_player.get("maxHealth", 200)))
        var max_mp := maxf(1.0, float(updated_player.get("maxMp", 200.0)))
        var current_health := int(updated_player.get("health", 200))
        var current_mp := float(updated_player.get("mp", 0.0))
        player.apply_authoritative_status(current_health, max_health, current_mp, max_mp, bool(updated_player.get("eliminated", false)))
        health_bar.max_value = max_health
        health_bar.value = current_health
        health_text.text = "HP  %d / %d" % [current_health, max_health]
        mp_bar.max_value = max_mp
        mp_bar.value = current_mp
        mp_text.text = "MP  %.1f / %.0f" % [current_mp, max_mp]
    pickup_notice.text = "%s RESTORED %.0f" % [
        _server_item_name(str(details.get("itemId", ""))).to_upper(),
        float(details.get("restored", 0))
    ]
    notice_time = 3.0

func _on_backend_request_failed(action: String, message: String) -> void:
    if lobby_notification_refreshing and action in ["friends", "squad"]:
        _finish_lobby_notification_refresh("Refresh failed: %s" % message)
    if is_instance_valid(pickup_notice):
        pickup_notice.text = message
        notice_time = 4.0

func _finish_lobby_notification_refresh(message: String) -> void:
    lobby_notification_refreshing = false
    if is_instance_valid(lobby_notification_refresh_button):
        lobby_notification_refresh_button.disabled = false
        lobby_notification_refresh_button.text = "REFRESH INVITATIONS"
    if is_instance_valid(lobby_notification_summary):
        lobby_notification_summary.text = "%s\n\n%s" % [message, lobby_notification_summary.text]

func _on_arsenal_equip_requested(weapon_id: String) -> void:
    if weapon_id not in ["arc_tool", "pulse_carbine", "nova_repeater"]:
        return
    if not is_instance_valid(player) or not player.network_mode_enabled:
        weapon_catalog_panel.call("show_equip_result", "Join an online match before equipping.")
        return
    if weapon_id == "arc_tool":
        weapon_catalog_panel.call("show_equip_result", "ARC TOOL is your default weapon.")
        return
    _equip_server_weapon(weapon_id)

func _equip_server_weapon(weapon_id: String) -> void:
    if is_instance_valid(backend_client) and backend_client.equip_online_item(weapon_id):
        pickup_notice.text = "SWITCHING TO %s…" % _server_item_name(weapon_id).to_upper()
        notice_time = 2.5
        weapon_catalog_panel.call("show_equip_result", "Request sent • waiting for server confirmation.")

func _equip_server_gadget() -> void:
    if is_instance_valid(backend_client) and backend_client.equip_online_item("barrier_pod"):
        pickup_notice.text = "EQUIPPING ENERGY WALL…"
        notice_time = 2.5

func _create_energy_wall_preview() -> void:
    if is_instance_valid(energy_wall_preview):
        return
    energy_wall_preview = MeshInstance3D.new()
    energy_wall_preview.name = "EnergyWallPlacementPreview"
    var preview_mesh := BoxMesh.new()
    preview_mesh.size = Vector3(5.0, 2.8, 0.35)
    var preview_material := StandardMaterial3D.new()
    preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    preview_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    preview_material.albedo_color = Color(0.18, 1.0, 0.55, 0.28)
    preview_material.emission_enabled = true
    preview_material.emission = Color(0.12, 1.0, 0.42)
    preview_material.emission_energy_multiplier = 0.9
    preview_mesh.material = preview_material
    energy_wall_preview.mesh = preview_mesh
    energy_wall_preview.visible = false
    add_child(energy_wall_preview)

func _update_energy_wall_preview() -> void:
    if not is_instance_valid(energy_wall_preview) or not is_instance_valid(player):
        return
    var items: Dictionary = server_inventory.get("items", {}) if server_inventory.get("items", {}) is Dictionary else {}
    var equipped: Dictionary = server_inventory.get("equipped", {}) if server_inventory.get("equipped", {}) is Dictionary else {}
    var should_show: bool = player.network_mode_enabled and not player.vehicle_mode_enabled \
        and str(equipped.get("gadget", "")) == "barrier_pod" \
        and int(items.get("barrier_pod", 0)) > 0
    energy_wall_preview.visible = should_show
    if not should_show:
        return
    var facing := player.rotation.y
    var distance := 2.2
    energy_wall_preview.global_position = Vector3(
        player.global_position.x - sin(facing) * distance,
        1.4,
        player.global_position.z - cos(facing) * distance
    )
    energy_wall_preview.rotation.y = facing

func _deploy_energy_wall() -> void:
    if is_instance_valid(backend_client) and backend_client.deploy_online_energy_wall():
        pickup_notice.text = "DEPLOYING ENERGY WALL…"
        notice_time = 2.0

func _on_energy_wall_state_updated(walls: Array) -> void:
    var seen := {}
    for details in walls:
        if not details is Dictionary:
            continue
        var wall_id := str(details.get("wallId", ""))
        if wall_id.is_empty():
            continue
        seen[wall_id] = true
        var visual: Node3D = energy_wall_visuals.get(wall_id)
        var is_new_wall := not is_instance_valid(visual)
        if is_new_wall:
            visual = Node3D.new()
            visual.name = "EnergyWall_" + wall_id
            var mesh_instance := MeshInstance3D.new()
            var box := BoxMesh.new()
            box.size = Vector3(
                maxf(0.5, float(details.get("width", 5.0))),
                maxf(0.5, float(details.get("height", 2.8))),
                maxf(0.1, float(details.get("thickness", 0.35)))
            )
            var material := StandardMaterial3D.new()
            material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
            material.albedo_color = Color(0.12, 0.72, 1.0, 0.38)
            material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            material.emission_enabled = true
            material.emission = Color(0.08, 0.55, 1.0)
            material.emission_energy_multiplier = 1.35
            box.material = material
            mesh_instance.mesh = box
            visual.add_child(mesh_instance)

            var bar_width := maxf(0.8, box.size.x * 0.72)
            var durability_bar := Node3D.new()
            durability_bar.name = "DurabilityBar"
            durability_bar.position = Vector3(0.0, box.size.y * 0.5 + 0.22, 0.0)
            durability_bar.set_meta("width", bar_width)

            var bar_background := MeshInstance3D.new()
            bar_background.name = "Background"
            var background_mesh := BoxMesh.new()
            background_mesh.size = Vector3(bar_width + 0.14, 0.13, 0.12)
            var background_material := StandardMaterial3D.new()
            background_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            background_material.albedo_color = Color(0.015, 0.025, 0.045, 0.96)
            background_material.emission_enabled = true
            background_material.emission = Color(0.01, 0.025, 0.05)
            background_material.emission_energy_multiplier = 0.35
            background_mesh.material = background_material
            bar_background.mesh = background_mesh
            durability_bar.add_child(bar_background)

            var bar_fill := MeshInstance3D.new()
            bar_fill.name = "Fill"
            var fill_mesh := BoxMesh.new()
            fill_mesh.size = Vector3(bar_width, 0.09, 0.14)
            var fill_material := StandardMaterial3D.new()
            fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            fill_material.albedo_color = Color(0.12, 0.95, 0.48)
            fill_material.emission_enabled = true
            fill_material.emission = Color(0.08, 0.9, 0.38)
            fill_material.emission_energy_multiplier = 1.2
            fill_mesh.material = fill_material
            bar_fill.mesh = fill_mesh
            durability_bar.add_child(bar_fill)
            visual.add_child(durability_bar)

            var lifetime_label := Label3D.new()
            lifetime_label.name = "Lifetime"
            lifetime_label.text = "18.0s"
            lifetime_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
            lifetime_label.font_size = 40
            lifetime_label.pixel_size = 0.006
            lifetime_label.outline_size = 8
            lifetime_label.outline_modulate = Color(0.005, 0.015, 0.03, 1.0)
            lifetime_label.modulate = Color(0.72, 0.96, 1.0)
            lifetime_label.position = Vector3(0.0, box.size.y * 0.5 + 0.52, 0.0)
            visual.add_child(lifetime_label)

            add_child(visual)
            energy_wall_visuals[wall_id] = visual
        var position_data: Dictionary = details.get("position", {}) if details.get("position", {}) is Dictionary else {}
        visual.position = Vector3(
            float(position_data.get("x", 0.0)),
            float(position_data.get("y", 1.4)),
            float(position_data.get("z", 0.0))
        )
        visual.rotation.y = float(details.get("facing", 0.0))
        visual.set_meta("expires_at_ms", int(details.get("expiresAt", 0)))
        if is_new_wall and is_instance_valid(combat_feedback):
            combat_feedback.play_energy_wall_deploy(
                visual.global_position - Vector3(0.0, 1.4, 0.0),
                visual.rotation.y,
                float(details.get("width", 5.0))
            )
        var wall_mesh := visual.get_child(0) as MeshInstance3D if visual.get_child_count() > 0 else null
        if is_instance_valid(wall_mesh) and wall_mesh.mesh is BoxMesh:
            var wall_material := wall_mesh.mesh.material as StandardMaterial3D
            if is_instance_valid(wall_material):
                var durability_ratio := clampf(float(details.get("durability", 180)) / 180.0, 0.0, 1.0)
                wall_material.albedo_color = Color(0.12, 0.72, 1.0, 0.22 + durability_ratio * 0.38)
                wall_material.emission_energy_multiplier = 0.4 + durability_ratio * 0.95
                visual.set_meta("durability_ratio", durability_ratio)

                var bar_fill := visual.get_node_or_null("DurabilityBar/Fill") as MeshInstance3D
                if is_instance_valid(bar_fill) and bar_fill.mesh is BoxMesh:
                    var bar_width := float(visual.get_node("DurabilityBar").get_meta("width", 3.6))
                    var fill_width := maxf(0.025, bar_width * durability_ratio)
                    var fill_mesh := bar_fill.mesh as BoxMesh
                    fill_mesh.size = Vector3(fill_width, 0.09, 0.14)
                    bar_fill.position.x = -bar_width * 0.5 + fill_width * 0.5
                    var fill_material := fill_mesh.material as StandardMaterial3D
                    if is_instance_valid(fill_material):
                        var fill_color := Color(0.12, 0.95, 0.48)
                        if durability_ratio <= 0.3:
                            fill_color = Color(1.0, 0.22, 0.08)
                        elif durability_ratio <= 0.6:
                            fill_color = Color(1.0, 0.72, 0.12)
                        fill_material.albedo_color = fill_color
                        fill_material.emission = fill_color
                        fill_material.emission_energy_multiplier = 1.0 + (1.0 - durability_ratio) * 0.8
    for old_id in energy_wall_visuals.keys():
        if not seen.has(old_id):
            var old_visual: Node3D = energy_wall_visuals[old_id]
            if is_instance_valid(old_visual):
                old_visual.queue_free()
            energy_wall_visuals.erase(old_id)

func _update_energy_wall_warning() -> void:
    var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.012)
    for wall_id in energy_wall_visuals.keys():
        var visual: Node3D = energy_wall_visuals[wall_id]
        if not is_instance_valid(visual) or visual.get_child_count() == 0:
            continue

        var lifetime_label := visual.get_node_or_null("Lifetime") as Label3D
        if is_instance_valid(lifetime_label):
            var expires_at_ms := int(visual.get_meta("expires_at_ms", 0))
            var server_now_ms: int = int(backend_client.get_server_time_ms()) if is_instance_valid(backend_client) else int(Time.get_unix_time_from_system() * 1000.0)
            var remaining_ms := maxi(0, expires_at_ms - server_now_ms)
            lifetime_label.text = "%.1fs" % (float(remaining_ms) / 1000.0)
            if remaining_ms <= 5000:
                var timer_pulse := 0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.016)
                lifetime_label.modulate = Color(1.0, 0.28 + timer_pulse * 0.28, 0.08)
            else:
                lifetime_label.modulate = Color(0.72, 0.96, 1.0)

        var wall_mesh := visual.get_child(0) as MeshInstance3D
        if not is_instance_valid(wall_mesh) or not wall_mesh.mesh is BoxMesh:
            continue
        var wall_material := wall_mesh.mesh.material as StandardMaterial3D
        if not is_instance_valid(wall_material):
            continue
        var durability_ratio := float(visual.get_meta("durability_ratio", 1.0))
        if durability_ratio <= 0.3:
            var warning_color := Color(1.0, 0.28, 0.08)
            wall_material.albedo_color = warning_color
            wall_material.emission = warning_color
            wall_material.emission_energy_multiplier = 1.1 + pulse * 1.8
        else:
            wall_material.emission = Color(0.02, 0.38, 0.72)
            wall_material.emission_energy_multiplier = 0.4 + durability_ratio * 0.95

func _on_loot_state_updated(state: Dictionary) -> void:
    var seen := {}
    var drops: Array = state.get("drops", []) if state.get("drops", []) is Array else []
    var crates: Array = state.get("crates", []) if state.get("crates", []) is Array else []
    landed_airdrop_markers.clear()
    var new_airdrop_count := 0
    for drop in drops:
        if drop is Dictionary:
            _upsert_online_loot(drop, false, seen)
            if bool(drop.get("airdrop", false)):
                landed_airdrop_markers.append(drop)
                var airdrop_id := str(drop.get("dropId", ""))
                if not known_airdrop_ids.has(airdrop_id):
                    known_airdrop_ids[airdrop_id] = true
                    if received_first_loot_state:
                        new_airdrop_count += 1
    received_first_loot_state = true
    if new_airdrop_count > 0:
        pickup_notice.text = "SUPPLY DROP LANDED • %d NEW" % new_airdrop_count
        notice_time = 4.0
    _refresh_airdrop_map_markers()
    for crate_data in crates:
        if crate_data is Dictionary:
            _upsert_online_loot(crate_data, true, seen)
    for pickup_id in online_loot_nodes.keys():
        if not seen.has(pickup_id):
            var old_pickup: ZeroSurvivorsOnlineLootPickup = online_loot_nodes[pickup_id]
            if is_instance_valid(old_pickup):
                old_pickup.queue_free()
            online_loot_nodes.erase(pickup_id)

func _on_building_state_updated(state: Dictionary) -> void:
    if str(state.get("buildingId", "")).is_empty():
        return
    for building in get_tree().get_nodes_in_group("network_building_doors"):
        if is_instance_valid(building) and building.has_method("apply_server_state"):
            building.call("apply_server_state", state)

func _on_vehicle_state_updated(vehicles: Array) -> void:
    vehicle_states = vehicles.duplicate(true)
    var seen := {}
    for details in vehicle_states:
        if not details is Dictionary:
            continue
        var vehicle_id := str(details.get("vehicleId", ""))
        if vehicle_id.is_empty():
            continue
        seen[vehicle_id] = true
        var visual: Node3D = vehicle_visuals.get(vehicle_id)
        if not is_instance_valid(visual):
            visual = Node3D.new()
            visual.name = "Vehicle_" + vehicle_id
            visual.set_script(VEHICLE_VISUAL_SCRIPT)
            visual.call("configure", details)
            add_child(visual)
            vehicle_visuals[vehicle_id] = visual
        else:
            visual.call("update_from_server", details)
    for old_id in vehicle_visuals.keys():
        if not seen.has(old_id):
            var old_visual: Node3D = vehicle_visuals[old_id]
            if is_instance_valid(old_visual):
                old_visual.queue_free()
            vehicle_visuals.erase(old_id)
    if is_instance_valid(minimap):
        minimap.call("set_vehicles", vehicle_states)
    _update_vehicle_interaction_ui()

func _update_vehicle_interaction_ui() -> void:
    if not is_instance_valid(vehicle_interact_button) or not is_instance_valid(player):
        return
    var online: bool = player.network_mode_enabled and is_instance_valid(backend_client) and backend_client.is_match_connected()
    if not online:
        vehicle_interact_button.visible = false
        vehicle_status_label.visible = false
        vehicle_lights_button.visible = false
        vehicle_horn_button.visible = false
        nearest_vehicle_id = ""
        return
    if player.vehicle_mode_enabled:
        vehicle_interact_button.visible = true
        vehicle_interact_button.disabled = false
        vehicle_interact_button.text = "EXIT VEHICLE"
        vehicle_repair_button.visible = false
        vehicle_lights_button.visible = player.vehicle_seat == "driver"
        vehicle_horn_button.visible = true
        vehicle_lights_button.text = "LIGHTS • ON" if vehicle_lights_enabled else "LIGHTS • OFF"
        vehicle_status_label.visible = true
        var occupied_health := 300.0
        var occupied_max := 300.0
        for details in vehicle_states:
            if str(details.get("vehicleId", "")) == player.vehicle_id:
                occupied_health = float(details.get("health", 300.0))
                occupied_max = float(details.get("maxHealth", 300.0))
                vehicle_lights_enabled = bool(details.get("headlights", false))
                break
        vehicle_status_label.text = "%s • VEHICLE HP %.0f / %.0f" % [
            "DRIVER" if player.vehicle_seat == "driver" else "PASSENGER",
            occupied_health, occupied_max
        ]
        return

    vehicle_lights_button.visible = false
    vehicle_horn_button.visible = false
    nearest_vehicle_id = ""
    var nearest_distance := 7.0
    var nearest_type := ""
    var nearest_health := 300.0
    var nearest_max_health := 300.0
    var nearest_destroyed := false
    for details in vehicle_states:
        if not details is Dictionary:
            continue
        var position_data: Dictionary = details.get("position", {}) if details.get("position", {}) is Dictionary else {}
        var vehicle_position := Vector3(
            float(position_data.get("x", 0.0)),
            float(position_data.get("y", 1.0)),
            float(position_data.get("z", 0.0))
        )
        var distance := Vector2(player.global_position.x - vehicle_position.x, player.global_position.z - vehicle_position.z).length()
        if distance < nearest_distance:
            nearest_distance = distance
            nearest_vehicle_id = str(details.get("vehicleId", ""))
            nearest_type = str(details.get("vehicleType", "trail_rover"))
            nearest_health = float(details.get("health", 300.0))
            nearest_max_health = maxf(1.0, float(details.get("maxHealth", 300.0)))
            nearest_destroyed = bool(details.get("destroyed", false))
    var has_near_vehicle := not nearest_vehicle_id.is_empty()
    var damaged := has_near_vehicle and nearest_health < nearest_max_health
    var items: Dictionary = server_inventory.get("items", {}) if server_inventory.get("items", {}) is Dictionary else {}
    var repair_kits := int(items.get("vehicle_repair_kit", 0))
    vehicle_interact_button.visible = has_near_vehicle
    vehicle_interact_button.disabled = not has_near_vehicle or nearest_destroyed
    vehicle_interact_button.text = "VEHICLE WRECKED" if nearest_destroyed else ("ENTER BUGGY" if nearest_type == "sand_buggy" else "ENTER ROVER")
    vehicle_repair_button.visible = damaged
    vehicle_repair_button.disabled = not damaged or repair_kits < 1
    vehicle_repair_button.text = "REPAIR • %d KIT(S)" % repair_kits if repair_kits > 0 else "NEED REPAIR KIT"
    vehicle_status_label.visible = damaged
    if damaged:
        vehicle_status_label.text = "VEHICLE HP  %.0f / %.0f" % [nearest_health, nearest_max_health]

func _on_vehicle_interact_pressed() -> void:
    if not is_instance_valid(backend_client) or not backend_client.is_match_connected():
        return
    var sent: bool = backend_client.exit_online_vehicle() if player.vehicle_mode_enabled else backend_client.enter_online_vehicle(nearest_vehicle_id)
    if sent:
        pickup_notice.text = "VEHICLE REQUEST SENT…"
        notice_time = 2.0

func _on_vehicle_lights_pressed() -> void:
    if not is_instance_valid(backend_client) or not player.vehicle_mode_enabled or player.vehicle_seat != "driver":
        return
    var desired := not vehicle_lights_enabled
    if backend_client.set_online_vehicle_lights(desired):
        vehicle_lights_enabled = desired
        vehicle_lights_button.text = "LIGHTS • ON" if desired else "LIGHTS • OFF"

func _on_vehicle_horn_pressed() -> void:
    if is_instance_valid(backend_client) and player.vehicle_mode_enabled:
        backend_client.honk_online_vehicle()

func _on_vehicle_horn_received(details: Dictionary) -> void:
    var vehicle_id := str(details.get("vehicleId", ""))
    var visual: Node3D = vehicle_visuals.get(vehicle_id)
    if is_instance_valid(visual) and visual.has_method("play_horn"):
        visual.call("play_horn")

func _on_vehicle_repair_pressed() -> void:
    if nearest_vehicle_id.is_empty() or not is_instance_valid(backend_client):
        return
    if backend_client.repair_online_vehicle(nearest_vehicle_id):
        pickup_notice.text = "VEHICLE REPAIR REQUEST SENT…"
        notice_time = 2.0

func _on_vehicle_action_updated(details: Dictionary) -> void:
    if bool(details.get("ok", false)):
        if str(details.get("action", "")) == "repair":
            pickup_notice.text = "VEHICLE REPAIRED • +%.0f HP" % float(details.get("restored", 0.0))
        else:
            pickup_notice.text = "VEHICLE • %s" % str(details.get("seat", "READY")).replace("_", " ").to_upper()
        notice_time = 2.5
    else:
        pickup_notice.text = "VEHICLE • %s" % str(details.get("code", "ACTION_FAILED")).replace("_", " ")
        notice_time = 3.0

func _on_vehicle_impact_received(details: Dictionary) -> void:
    var damage := int(details.get("damage", 0))
    if damage > 0:
        pickup_notice.text = "VEHICLE IMPACT • -%d HP" % damage
        notice_time = 2.5
    if bool(details.get("destroyed", false)):
        pickup_notice.text = "VEHICLE DISABLED • REPAIR REQUIRED"
        notice_time = 4.0

func _on_airdrop_state_updated(airdrops: Array) -> void:
    active_airdrop_states = airdrops.duplicate(true)
    var seen := {}
    for event in active_airdrop_states:
        if not event is Dictionary:
            continue
        var airdrop_id := str(event.get("airdropId", ""))
        if airdrop_id.is_empty():
            continue
        seen[airdrop_id] = true
        var visual: Node3D = airdrop_visuals.get(airdrop_id)
        if not is_instance_valid(visual):
            visual = Node3D.new()
            visual.name = "AirdropFlyover_" + airdrop_id
            visual.set_script(AIRDROP_VISUAL_SCRIPT)
            add_child(visual)
            airdrop_visuals[airdrop_id] = visual
        visual.call("update_from_server", event)
    for old_id in airdrop_visuals.keys():
        if not seen.has(old_id):
            var old_visual: Node3D = airdrop_visuals[old_id]
            if is_instance_valid(old_visual):
                old_visual.queue_free()
            airdrop_visuals.erase(old_id)
    _refresh_airdrop_map_markers()

func _refresh_airdrop_map_markers() -> void:
    if not is_instance_valid(minimap):
        return
    var markers: Array = landed_airdrop_markers.duplicate(true)
    for event in active_airdrop_states:
        if not event is Dictionary:
            continue
        var landing: Dictionary = event.get("landingPosition", {}) if event.get("landingPosition", {}) is Dictionary else {}
        if not landing.is_empty():
            markers.append({
                "dropId": str(event.get("airdropId", "")),
                "position": landing
            })
    minimap.call("set_airdrops", markers)

func _upsert_online_loot(data: Dictionary, is_crate: bool, seen: Dictionary) -> void:
    var pickup_id := str(data.get("crateId", "") if is_crate else data.get("dropId", ""))
    if pickup_id.is_empty():
        return
    seen[pickup_id] = true
    var pickup: ZeroSurvivorsOnlineLootPickup = online_loot_nodes.get(pickup_id)
    if not is_instance_valid(pickup):
        pickup = ONLINE_LOOT_SCRIPT.new()
        pickup.name = ("EliminationCache_" if is_crate else "ServerLoot_") + pickup_id
        pickup.configure(data)
        pickup.claim_requested.connect(_on_online_loot_claim_requested)
        pickup.add_to_group("server_loot_only")
        add_child(pickup)
        online_loot_nodes[pickup_id] = pickup
    elif is_crate:
        pickup.configure(data)

func _on_online_loot_claim_requested(drop_id: String) -> void:
    var is_crate := drop_id.begins_with("crate_")
    var sent := false
    if is_instance_valid(backend_client):
        sent = backend_client.claim_online_crate(drop_id) if is_crate else backend_client.claim_online_loot(drop_id)
    if not sent:
        var pickup: ZeroSurvivorsOnlineLootPickup = online_loot_nodes.get(drop_id)
        if is_instance_valid(pickup):
            pickup.set_pending(false)
        pickup_notice.text = "LOOT REQUEST UNAVAILABLE"
        notice_time = 2.5

func _on_loot_claim_updated(details: Dictionary) -> void:
    var drop_id := str(details.get("dropId", ""))
    if bool(details.get("ok", false)):
        if str(details.get("kind", "")) == "crate":
            var transferred: Dictionary = details.get("transferred", {}) if details.get("transferred", {}) is Dictionary else {}
            var item_total := 0
            for count in transferred.values():
                item_total += int(count)
            var remaining_count := int(details.get("remainingCount", 0))
            var cache_pickup: ZeroSurvivorsOnlineLootPickup = online_loot_nodes.get(drop_id)
            if remaining_count > 0 and is_instance_valid(cache_pickup):
                cache_pickup.set_pending(false)
            pickup_notice.text = "CACHE COLLECTED  •  %d ITEMS" % item_total
        else:
            pickup_notice.text = "COLLECTED  %s  x%d" % [
                _server_item_name(str(details.get("itemId", ""))),
                int(details.get("amount", 0))
            ]
    else:
        var pickup: ZeroSurvivorsOnlineLootPickup = online_loot_nodes.get(drop_id)
        if is_instance_valid(pickup):
            pickup.set_pending(false)
        pickup_notice.text = "LOOT NOT COLLECTED • %s" % str(details.get("code", "TRY_AGAIN"))
    notice_time = 3.0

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
    _apply_apple_ui_theme()

func _apply_apple_ui_theme() -> void:
    # Original clean, premium glass-inspired visual language; not an Apple UI copy.
    var theme := Theme.new()
    theme.default_font_size = 16
    theme.set_color("font_color", "Label", Color("#F4F7FB"))
    theme.set_color("font_shadow_color", "Label", Color(0.0, 0.0, 0.0, 0.22))
    theme.set_color("font_color", "Button", Color("#F7FAFF"))
    theme.set_color("font_hover_color", "Button", Color("#FFFFFF"))
    theme.set_color("font_pressed_color", "Button", Color("#DDEBFF"))
    theme.set_color("font_disabled_color", "Button", Color("#718096"))
    theme.set_color("font_color", "LineEdit", Color("#F4F7FB"))
    theme.set_color("font_placeholder_color", "LineEdit", Color("#8998AB"))
    theme.set_color("font_color", "OptionButton", Color("#F4F7FB"))
    theme.set_color("font_color", "CheckBox", Color("#E8EEF7"))
    theme.set_color("font_color", "ProgressBar", Color("#FFFFFF"))

    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color("#101B2A", 0.91)
    panel_style.border_color = Color("#91A8C4", 0.20)
    panel_style.set_border_width_all(1)
    panel_style.set_corner_radius_all(18)
    panel_style.content_margin_left = 16
    panel_style.content_margin_right = 16
    panel_style.content_margin_top = 12
    panel_style.content_margin_bottom = 12
    theme.set_stylebox("panel", "PanelContainer", panel_style)

    var button_normal := StyleBoxFlat.new()
    button_normal.bg_color = Color("#24364B", 0.96)
    button_normal.border_color = Color("#7894B5", 0.32)
    button_normal.set_border_width_all(1)
    button_normal.set_corner_radius_all(12)
    button_normal.content_margin_left = 14
    button_normal.content_margin_right = 14
    button_normal.content_margin_top = 9
    button_normal.content_margin_bottom = 9
    var button_hover := button_normal.duplicate() as StyleBoxFlat
    button_hover.bg_color = Color("#314B68", 1.0)
    button_hover.border_color = Color("#83B8F2", 0.78)
    var button_pressed := button_normal.duplicate() as StyleBoxFlat
    button_pressed.bg_color = Color("#182A3D", 1.0)
    var button_disabled := button_normal.duplicate() as StyleBoxFlat
    button_disabled.bg_color = Color("#182331", 0.8)
    button_disabled.border_color = Color("#45566B", 0.25)
    theme.set_stylebox("normal", "Button", button_normal)
    theme.set_stylebox("hover", "Button", button_hover)
    theme.set_stylebox("pressed", "Button", button_pressed)
    theme.set_stylebox("disabled", "Button", button_disabled)
    theme.set_stylebox("focus", "Button", button_hover)

    var input_style := StyleBoxFlat.new()
    input_style.bg_color = Color("#0A1421", 0.96)
    input_style.border_color = Color("#607A98", 0.45)
    input_style.set_border_width_all(1)
    input_style.set_corner_radius_all(10)
    input_style.content_margin_left = 10
    input_style.content_margin_right = 10
    input_style.content_margin_top = 8
    input_style.content_margin_bottom = 8
    theme.set_stylebox("normal", "LineEdit", input_style)
    theme.set_stylebox("focus", "LineEdit", button_hover)

    var progress_bg := StyleBoxFlat.new()
    progress_bg.bg_color = Color("#26384D", 1.0)
    progress_bg.set_corner_radius_all(6)
    var progress_fill := StyleBoxFlat.new()
    progress_fill.bg_color = Color("#54C7A4", 1.0)
    progress_fill.set_corner_radius_all(6)
    theme.set_stylebox("background", "ProgressBar", progress_bg)
    theme.set_stylebox("fill", "ProgressBar", progress_fill)
    hud_layer.theme = theme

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
    timer_label.text = "MATCH  10:00"
    timer_label.add_theme_font_size_override("font_size", 19)
    timer_label.add_theme_color_override("font_color", Color("#FFFFFF"))
    column.add_child(timer_label)

    storm_label = Label.new()
    storm_label.text = "SAFE ZONE  •  STABLE"
    storm_label.add_theme_font_size_override("font_size", 13)
    storm_label.add_theme_color_override("font_color", Color("#8EC7FF"))
    column.add_child(storm_label)

    health_text = Label.new()
    health_text.text = "HP  200 / 200"
    health_text.add_theme_font_size_override("font_size", 13)
    column.add_child(health_text)

    health_bar = ProgressBar.new()
    health_bar.min_value = 0
    health_bar.max_value = 200
    health_bar.value = 200
    health_bar.show_percentage = false
    health_bar.custom_minimum_size = Vector2(250, 12)
    column.add_child(health_bar)
    panel.offset_bottom = 132

    mp_text = Label.new()
    mp_text.text = "MP  0 / 200"
    mp_text.add_theme_font_size_override("font_size", 13)
    column.add_child(mp_text)

    shield_text = Label.new()
    shield_text.text = "SHIELD  0"
    shield_text.add_theme_font_size_override("font_size", 12)
    column.add_child(shield_text)

    mp_bar = ProgressBar.new()
    mp_bar.min_value = 0
    mp_bar.max_value = 200
    mp_bar.value = 0
    mp_bar.show_percentage = false
    mp_bar.custom_minimum_size = Vector2(250, 12)
    column.add_child(mp_bar)
    panel.offset_bottom = 202

    spectator_info_label = Label.new()
    spectator_info_label.name = "SpectatorTargetInfo"
    spectator_info_label.text = "SPECTATOR MODE"
    spectator_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    spectator_info_label.anchor_left = 0.5
    spectator_info_label.anchor_right = 0.5
    spectator_info_label.anchor_top = 1.0
    spectator_info_label.anchor_bottom = 1.0
    spectator_info_label.offset_left = -180
    spectator_info_label.offset_right = 180
    spectator_info_label.offset_top = -142
    spectator_info_label.offset_bottom = -112
    spectator_info_label.add_theme_font_size_override("font_size", 12)
    spectator_info_label.add_theme_color_override("font_color", Color("#B8D8FF"))
    spectator_info_label.visible = false
    spectator_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud_layer.add_child(spectator_info_label)

    spectator_button = Button.new()
    spectator_button.text = "SPECTATE NEXT"
    spectator_button.anchor_left = 0.5
    spectator_button.anchor_right = 0.5
    spectator_button.anchor_top = 1.0
    spectator_button.anchor_bottom = 1.0
    spectator_button.offset_left = -90
    spectator_button.offset_right = 90
    spectator_button.offset_top = -104
    spectator_button.offset_bottom = -58
    spectator_button.visible = false
    spectator_button.pressed.connect(_cycle_spectator_target)
    hud_layer.add_child(spectator_button)
    _build_results_panel()

    minimap = MINIMAP_SCRIPT.new()
    minimap.name = "VeyraMinimap"
    minimap.anchor_left = 1.0
    minimap.anchor_right = 1.0
    minimap.anchor_top = 0.0
    minimap.anchor_bottom = 0.0
    minimap.offset_left = -174
    minimap.offset_right = -14
    minimap.offset_top = 142
    minimap.offset_bottom = 302
    minimap.z_index = 8
    hud_layer.add_child(minimap)
    minimap.ping_requested.connect(_on_minimap_ping_requested)

    var teammate_hud_panel := PanelContainer.new()
    teammate_hud_panel.name = "TeammateQuickStatus"
    teammate_hud_panel.anchor_left = 1.0
    teammate_hud_panel.anchor_right = 1.0
    teammate_hud_panel.anchor_top = 0.0
    teammate_hud_panel.anchor_bottom = 0.0
    teammate_hud_panel.offset_left = -174
    teammate_hud_panel.offset_right = -14
    teammate_hud_panel.offset_top = 308
    teammate_hud_panel.offset_bottom = 408
    teammate_hud_panel.z_index = 8
    teammate_hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud_layer.add_child(teammate_hud_panel)
    teammate_hud_box = VBoxContainer.new()
    teammate_hud_box.add_theme_constant_override("separation", 5)
    teammate_hud_panel.add_child(teammate_hud_box)
    teammate_hud_box.visible = false

    # Compact top-center match strip: always readable in landscape without covering play space.
    var match_strip := PanelContainer.new()
    match_strip.name = "MatchStatusStrip"
    match_strip.anchor_left = 0.5
    match_strip.anchor_right = 0.5
    match_strip.anchor_top = 0.02
    match_strip.anchor_bottom = 0.02
    match_strip.offset_left = -126
    match_strip.offset_right = 126
    match_strip.offset_bottom = 58
    match_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
    match_strip.z_index = 7
    hud_layer.add_child(match_strip)

    network_status_label = Label.new()
    network_status_label.name = "NetworkQualityStatus"
    network_status_label.text = "CONNECTING"
    network_status_label.anchor_left = 0.0
    network_status_label.anchor_right = 0.0
    network_status_label.anchor_top = 0.02
    network_status_label.anchor_bottom = 0.02
    network_status_label.offset_left = 18
    network_status_label.offset_top = 8
    network_status_label.offset_right = 190
    network_status_label.offset_bottom = 34
    network_status_label.add_theme_font_size_override("font_size", 11)
    network_status_label.add_theme_color_override("font_color", Color("#F4C66A"))
    network_status_label.visible = false
    network_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    network_status_label.z_index = 8
    hud_layer.add_child(network_status_label)

    var match_strip_row := HBoxContainer.new()
    match_strip_row.alignment = BoxContainer.ALIGNMENT_CENTER
    match_strip_row.add_theme_constant_override("separation", 18)
    match_strip.add_child(match_strip_row)

    var survivor_column := VBoxContainer.new()
    survivor_column.add_theme_constant_override("separation", 0)
    match_strip_row.add_child(survivor_column)
    var survivor_caption := Label.new()
    survivor_caption.text = "SURVIVORS"
    survivor_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    survivor_caption.add_theme_font_size_override("font_size", 9)
    survivor_caption.add_theme_color_override("font_color", Color("#9EB2C9"))
    survivor_column.add_child(survivor_caption)
    survivor_count_label = Label.new()
    survivor_count_label.text = "50 / 50"
    survivor_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    survivor_count_label.add_theme_font_size_override("font_size", 19)
    survivor_count_label.add_theme_color_override("font_color", Color("#FFFFFF"))
    survivor_column.add_child(survivor_count_label)

    var match_divider := VSeparator.new()
    match_strip_row.add_child(match_divider)
    var mode_column := VBoxContainer.new()
    mode_column.add_theme_constant_override("separation", 0)
    match_strip_row.add_child(mode_column)
    var mode_caption := Label.new()
    mode_caption.text = "MODE"
    mode_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mode_caption.add_theme_font_size_override("font_size", 9)
    mode_caption.add_theme_color_override("font_color", Color("#9EB2C9"))
    mode_column.add_child(mode_caption)
    match_mode_hud_label = Label.new()
    match_mode_hud_label.text = "SOLO"
    match_mode_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    match_mode_hud_label.add_theme_font_size_override("font_size", 16)
    match_mode_hud_label.add_theme_color_override("font_color", Color("#8EC7FF"))
    mode_column.add_child(match_mode_hud_label)

    _create_energy_wall_preview()

    deploy_energy_wall_button = Button.new()
    deploy_energy_wall_button.text = "ENERGY WALL"
    deploy_energy_wall_button.disabled = true
    deploy_energy_wall_button.anchor_left = 1.0
    deploy_energy_wall_button.anchor_right = 1.0
    deploy_energy_wall_button.anchor_top = 1.0
    deploy_energy_wall_button.anchor_bottom = 1.0
    deploy_energy_wall_button.offset_left = -184
    deploy_energy_wall_button.offset_right = -16
    deploy_energy_wall_button.offset_top = -112
    deploy_energy_wall_button.offset_bottom = -62
    deploy_energy_wall_button.z_index = 12
    deploy_energy_wall_button.pressed.connect(_deploy_energy_wall)
    hud_layer.add_child(deploy_energy_wall_button)

    ping_category_button = Button.new()
    ping_category_button.text = "PING: LOCATION"
    ping_category_button.anchor_left = 1.0
    ping_category_button.anchor_right = 1.0
    ping_category_button.anchor_top = 0.0
    ping_category_button.anchor_bottom = 0.0
    ping_category_button.offset_left = -166
    ping_category_button.offset_right = -8
    ping_category_button.offset_top = 306
    ping_category_button.offset_bottom = 342
    ping_category_button.z_index = 9
    ping_category_button.pressed.connect(_cycle_ping_category)
    hud_layer.add_child(ping_category_button)

    ping_compass = Label.new()
    ping_compass.anchor_left = 0.5
    ping_compass.anchor_right = 0.5
    ping_compass.anchor_top = 0.0
    ping_compass.anchor_bottom = 0.0
    ping_compass.offset_left = -230
    ping_compass.offset_right = 230
    ping_compass.offset_top = 52
    ping_compass.offset_bottom = 82
    ping_compass.add_theme_font_size_override("font_size", 12)
    ping_compass.add_theme_color_override("font_color", Color("#DCEBFA"))
    ping_compass.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    ping_compass.z_index = 9
    hud_layer.add_child(ping_compass)

    storm_warning_audio = AudioStreamPlayer.new()
    storm_warning_audio.name = "StormWarningAudio"
    storm_warning_audio.volume_db = -12.0
    storm_warning_audio.stream = _make_storm_warning_tone()
    add_child(storm_warning_audio)

    storm_warning = Label.new()
    storm_warning.name = "StormWarning"
    storm_warning.text = "⚠ OUTSIDE SAFE ZONE • RETURN NOW"
    storm_warning.anchor_left = 0.5
    storm_warning.anchor_right = 0.5
    storm_warning.anchor_top = 0.0
    storm_warning.anchor_bottom = 0.0
    storm_warning.offset_left = -180
    storm_warning.offset_right = 180
    storm_warning.offset_top = 142
    storm_warning.offset_bottom = 178
    storm_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    storm_warning.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    storm_warning.add_theme_font_size_override("font_size", 17)
    storm_warning.add_theme_color_override("font_color", Color(1.0,0.32,0.18,1.0))
    storm_warning.add_theme_color_override("font_shadow_color", Color(0.05,0.01,0.01,1.0))
    storm_warning.add_theme_constant_override("shadow_offset_x", 2)
    storm_warning.add_theme_constant_override("shadow_offset_y", 2)
    storm_warning.visible = false
    storm_warning.z_index = 15
    hud_layer.add_child(storm_warning)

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


func _build_settings_ui() -> void:
    settings_button = Button.new()
    settings_button.name = "SettingsButton"
    settings_button.text = "⚙ SETTINGS"
    settings_button.anchor_left = 0.02
    settings_button.anchor_top = 0.02
    settings_button.anchor_right = 0.02
    settings_button.anchor_bottom = 0.02
    settings_button.offset_left = 300
    settings_button.offset_top = 12
    settings_button.offset_right = 410
    settings_button.offset_bottom = 52
    settings_button.z_index = 20
    settings_button.pressed.connect(_toggle_settings)
    hud_layer.add_child(settings_button)

    settings_menu = SETTINGS_MENU_SCRIPT.new()
    settings_menu.name = "SettingsMenu"
    settings_menu.connect("settings_changed", _apply_game_settings)
    hud_layer.add_child(settings_menu)

func _toggle_settings() -> void:
    if is_instance_valid(settings_menu):
        settings_menu.visible = not settings_menu.visible

func _apply_game_settings(values: Dictionary) -> void:
    if is_instance_valid(player):
        player.set_sensitivity_multiplier(float(values.get("general_sensitivity", 1.0)))
    var fps := int(values.get("fps_limit", 60))
    # The selected FPS is a cap, not a promise. Respect the current display refresh
    # when Godot reports it; V-Sync and Android may impose a lower presentation rate.
    var display_hz := DisplayServer.screen_get_refresh_rate()
    if fps <= 0:
        Engine.max_fps = 0
    elif display_hz > 0.0:
        Engine.max_fps = clampi(mini(fps, int(floor(display_hz))), 30, 240)
    else:
        Engine.max_fps = clampi(fps, 30, 240)
    var preset := int(values.get("graphics_preset", 1))
    var far_distance: float = [100.0, 160.0, 240.0, 320.0][clampi(preset, 0, 3)]
    if is_instance_valid(player) and is_instance_valid(player.camera):
        player.camera.far = far_distance
    var allow_shadows := bool(values.get("shadows", false)) and preset >= 2
    if is_instance_valid(day_night_sun):
        day_night_sun.shadow_enabled = allow_shadows
    if is_instance_valid(day_night_environment) and is_instance_valid(day_night_environment.environment):
        day_night_environment.environment.ambient_light_energy = 0.8 if preset >= 2 else 0.65
        day_night_environment.environment.glow_enabled = preset >= 3
    if is_instance_valid(storm_visual) and storm_visual.material_override is StandardMaterial3D:
        var material: StandardMaterial3D = storm_visual.material_override
        material.emission_energy_multiplier = 2.2 if int(values.get("effects", 1)) >= 2 else (1.5 if int(values.get("effects", 1)) == 1 else 0.8)

func _build_character_ui() -> void:
    character_roster = CHARACTER_ROSTER_SCRIPT.get_all()
    hero_portrait = HERO_PORTRAIT_SCRIPT.new()
    hero_portrait.custom_minimum_size = Vector2(54, 66)
    hero_portrait.anchor_left = 1.0
    hero_portrait.anchor_right = 1.0
    hero_portrait.anchor_top = 0.0
    hero_portrait.anchor_bottom = 0.0
    hero_portrait.offset_left = -292
    hero_portrait.offset_right = -238
    hero_portrait.offset_top = 16
    hero_portrait.offset_bottom = 82
    hud_layer.add_child(hero_portrait)
    character_select = OptionButton.new()
    character_select.anchor_left = 1.0
    character_select.anchor_right = 1.0
    character_select.anchor_top = 0.0
    character_select.anchor_bottom = 0.0
    character_select.offset_left = -230
    character_select.offset_right = -18
    character_select.offset_top = 18
    character_select.offset_bottom = 58
    character_select.add_theme_font_size_override("font_size", 13)
    for character in character_roster:
        character_select.add_item(str(character.name) + " • " + str(character.role))
    hud_layer.add_child(character_select)
    character_select.item_selected.connect(_on_character_selected)

    character_skill_label = Label.new()
    character_skill_label.anchor_left = 1.0
    character_skill_label.anchor_right = 1.0
    character_skill_label.anchor_top = 0.0
    character_skill_label.anchor_bottom = 0.0
    character_skill_label.offset_left = -260
    character_skill_label.offset_right = -18
    character_skill_label.offset_top = 62
    character_skill_label.offset_bottom = 105
    character_skill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    character_skill_label.add_theme_font_size_override("font_size", 11)
    hud_layer.add_child(character_skill_label)

    character_skill_status = Label.new()
    character_skill_status.anchor_left = 1.0
    character_skill_status.anchor_right = 1.0
    character_skill_status.anchor_top = 0.0
    character_skill_status.anchor_bottom = 0.0
    character_skill_status.offset_left = -260
    character_skill_status.offset_right = -18
    character_skill_status.offset_top = 106
    character_skill_status.offset_bottom = 130
    character_skill_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    character_skill_status.add_theme_font_size_override("font_size", 11)
    hud_layer.add_child(character_skill_status)

    mastery_progress_label = Label.new()
    mastery_progress_label.anchor_left = 1.0
    mastery_progress_label.anchor_right = 1.0
    mastery_progress_label.anchor_top = 0.0
    mastery_progress_label.anchor_bottom = 0.0
    mastery_progress_label.offset_left = -280
    mastery_progress_label.offset_right = -18
    mastery_progress_label.offset_top = 132
    mastery_progress_label.offset_bottom = 154
    mastery_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    mastery_progress_label.add_theme_font_size_override("font_size", 10)
    mastery_progress_label.add_theme_color_override("font_color", Color("#9ED8FF"))
    mastery_progress_label.text = "MASTERY • SYNCING"
    hud_layer.add_child(mastery_progress_label)

    mastery_progress_bar = ProgressBar.new()
    mastery_progress_bar.anchor_left = 1.0
    mastery_progress_bar.anchor_right = 1.0
    mastery_progress_bar.anchor_top = 0.0
    mastery_progress_bar.anchor_bottom = 0.0
    mastery_progress_bar.offset_left = -280
    mastery_progress_bar.offset_right = -18
    mastery_progress_bar.offset_top = 156
    mastery_progress_bar.offset_bottom = 164
    mastery_progress_bar.min_value = 0
    mastery_progress_bar.max_value = 500
    mastery_progress_bar.value = 0
    mastery_progress_bar.show_percentage = false
    var mastery_track := StyleBoxFlat.new()
    mastery_track.bg_color = Color("#263447", 0.95)
    mastery_track.set_corner_radius_all(5)
    mastery_progress_bar.add_theme_stylebox_override("background", mastery_track)
    var mastery_fill := StyleBoxFlat.new()
    mastery_fill.bg_color = Color("#63C7FF")
    mastery_fill.set_corner_radius_all(5)
    mastery_progress_bar.add_theme_stylebox_override("fill", mastery_fill)
    hud_layer.add_child(mastery_progress_bar)

    mastery_levelup_notice = Label.new()
    mastery_levelup_notice.anchor_left = 0.5
    mastery_levelup_notice.anchor_right = 0.5
    mastery_levelup_notice.anchor_top = 0.0
    mastery_levelup_notice.anchor_bottom = 0.0
    mastery_levelup_notice.offset_left = -170
    mastery_levelup_notice.offset_right = 170
    mastery_levelup_notice.offset_top = 184
    mastery_levelup_notice.offset_bottom = 214
    mastery_levelup_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mastery_levelup_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    mastery_levelup_notice.add_theme_font_size_override("font_size", 16)
    mastery_levelup_notice.add_theme_color_override("font_color", Color("#FFD166"))
    mastery_levelup_notice.add_theme_color_override("font_shadow_color", Color("#101418"))
    mastery_levelup_notice.add_theme_constant_override("shadow_offset_x", 2)
    mastery_levelup_notice.add_theme_constant_override("shadow_offset_y", 2)
    mastery_levelup_notice.text = ""
    mastery_levelup_notice.visible = false
    hud_layer.add_child(mastery_levelup_notice)

    character_skill_button = Button.new()
    character_skill_button.text = "USE SKILL"
    character_skill_button.anchor_left = 1.0
    character_skill_button.anchor_right = 1.0
    character_skill_button.anchor_top = 1.0
    character_skill_button.anchor_bottom = 1.0
    character_skill_button.offset_left = -250
    character_skill_button.offset_right = -140
    character_skill_button.offset_top = -105
    character_skill_button.offset_bottom = -30
    character_skill_button.add_theme_font_size_override("font_size", 13)
    character_skill_button.pressed.connect(_on_character_skill_pressed)
    hud_layer.add_child(character_skill_button)

    _on_character_selected(0)

func _on_character_selected(index: int) -> void:
    if index < 0 or index >= character_roster.size():
        return
    var character: Dictionary = character_roster[index]
    if is_instance_valid(hero_portrait):
        hero_portrait.set_character(str(character.get("id", "kael_vanguard")))
    player.set_selected_character(character)
    character_skill_label.text = "%s — %s" % [character.skill, character.description]
    character_skill_status.text = "%s • %s" % [character.name, character.passive]
    if is_instance_valid(lobby_hero_portrait):
        lobby_hero_portrait.set_character(str(character.get("id", "kael_vanguard")))
    _set_lobby_3d_hero(str(character.get("id", "kael_vanguard")))
    if is_instance_valid(lobby_hero_title):
        lobby_hero_title.text = str(character.get("name", "HERO")).to_upper()
    if is_instance_valid(lobby_hero_role):
        lobby_hero_role.text = str(character.get("role", "SURVIVOR")).to_upper()
    if is_instance_valid(player) and player.network_mode_enabled and is_instance_valid(backend_client):
        if backend_client.select_online_character(str(character.get("id", ""))):
            character_skill_status.text = "Sending hero selection to server…"

func _on_character_skill_pressed() -> void:
    if not is_instance_valid(player):
        return
    if player.network_mode_enabled:
        if is_instance_valid(backend_client) and backend_client.activate_online_skill():
            character_skill_status.text = "Skill request sent • waiting for server"
        else:
            character_skill_status.text = "Could not send skill request. Check match connection."
        character_notice_time = 3.0
        return
    var result: Dictionary = player.activate_character_skill()
    character_skill_status.text = str(result.get("message", "Skill unavailable"))
    character_notice_time = 3.0
    if result.get("ok", false):
        player.play_visual_action("skill", 0.55)
        health_bar.value = player.authoritative_health
        health_text.text = "HP  %d / %d" % [player.authoritative_health, player.authoritative_max_health]
        mp_bar.value = player.authoritative_mp
        mp_text.text = "MP  %.1f / %.0f" % [player.authoritative_mp, player.authoritative_max_mp]

func _on_character_action_updated(action: String, details: Dictionary) -> void:
    var server_player: Dictionary = details.get("player", {}) if details.get("player", {}) is Dictionary else {}
    if not server_player.is_empty():
        _apply_remote_player_entry(server_player)
    if action == "selected":
        character_skill_status.text = "Hero selected on server: %s" % str(details.get("characterId", ""))
    elif action == "skill_activated":
        player.play_visual_action("skill", 0.55)
        var skill: Dictionary = details.get("skill", {}) if details.get("skill", {}) is Dictionary else {}
        var mastery_effect := str(skill.get("visualEffect", ""))
        if not mastery_effect.is_empty():
            player.play_mastery_skill_visual(mastery_effect)
        var mastery_tier := str(skill.get("masteryTier", "NOVICE"))
        character_skill_status.text = "SERVER SKILL ACTIVE • %s • cooldown %.0fs" % [mastery_tier, maxf(0.0, (float(skill.get("cooldownUntil", 0)) - Time.get_unix_time_from_system() * 1000.0) / 1000.0)]
    character_notice_time = 4.0

func _on_match_scan_results(details: Dictionary) -> void:
    var targets: Array = details.get("targets", []) if details.get("targets", []) is Array else []
    character_skill_status.text = "SCAN • %d nearby player(s) detected" % targets.size()
    character_notice_time = 4.0

func _build_touch_controls() -> void:
    virtual_joystick = JOYSTICK_SCRIPT.new()
    var joystick = virtual_joystick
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

    emote_button = Button.new()
    emote_button.name = "RoyaleEmoteButton"
    emote_button.text = "EMOTE LOCKED"
    emote_button.anchor_left = 0.0
    emote_button.anchor_top = 0.0
    emote_button.anchor_right = 0.0
    emote_button.anchor_bottom = 0.0
    emote_button.offset_left = 20
    emote_button.offset_top = 112
    emote_button.offset_right = 154
    emote_button.offset_bottom = 162
    emote_button.add_theme_font_size_override("font_size", 14)
    emote_button.tooltip_text = "Play the Royale emote equipped on your account."
    emote_button.pressed.connect(_open_royale_emote_wheel)
    emote_button.visible = false
    emote_button.disabled = true
    hud_layer.add_child(emote_button)

    emote_wheel = ROYALE_EMOTE_WHEEL_SCRIPT.new()
    emote_wheel.name = "RoyaleEmoteWheel"
    emote_wheel.connect("slot_selected", Callable(self, "_play_royale_emote_slot"))
    hud_layer.add_child(emote_wheel)

    jump_button = Button.new()
    jump_button.text = "JUMP"
    jump_button.anchor_left = 1.0
    jump_button.anchor_top = 1.0
    jump_button.anchor_right = 1.0
    jump_button.anchor_bottom = 1.0
    jump_button.offset_left = -132
    jump_button.offset_top = -104
    jump_button.offset_right = -24
    jump_button.offset_bottom = -28
    jump_button.add_theme_font_size_override("font_size", 18)
    jump_button.button_down.connect(_set_action.bind("jump", true))
    jump_button.button_up.connect(_set_action.bind("jump", false))
    hud_layer.add_child(jump_button)

    combat_fire_button = Button.new()
    combat_fire_button.text = "PULSE"
    combat_fire_button.anchor_left = 1.0
    combat_fire_button.anchor_top = 1.0
    combat_fire_button.anchor_right = 1.0
    combat_fire_button.anchor_bottom = 1.0
    combat_fire_button.offset_left = -250
    combat_fire_button.offset_top = -116
    combat_fire_button.offset_right = -146
    combat_fire_button.offset_bottom = -48
    combat_fire_button.add_theme_font_size_override("font_size", 16)
    combat_fire_button.pressed.connect(_fire_arc_tool)
    combat_fire_button.disabled = true
    hud_layer.add_child(combat_fire_button)

    combat_reload_button = Button.new()
    combat_reload_button.text = "RELOAD"
    combat_reload_button.anchor_left = 1.0
    combat_reload_button.anchor_top = 1.0
    combat_reload_button.anchor_right = 1.0
    combat_reload_button.anchor_bottom = 1.0
    combat_reload_button.offset_left = -250
    combat_reload_button.offset_top = -42
    combat_reload_button.offset_right = -146
    combat_reload_button.offset_bottom = 20
    combat_reload_button.add_theme_font_size_override("font_size", 13)
    combat_reload_button.pressed.connect(_reload_arc_tool)
    combat_reload_button.disabled = true
    hud_layer.add_child(combat_reload_button)

    vehicle_status_label = Label.new()
    vehicle_status_label.anchor_left = 1.0
    vehicle_status_label.anchor_top = 1.0
    vehicle_status_label.anchor_right = 1.0
    vehicle_status_label.anchor_bottom = 1.0
    vehicle_status_label.offset_left = -220
    vehicle_status_label.offset_top = -224
    vehicle_status_label.offset_right = -16
    vehicle_status_label.offset_bottom = -196
    vehicle_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    vehicle_status_label.add_theme_font_size_override("font_size", 11)
    vehicle_status_label.visible = false
    hud_layer.add_child(vehicle_status_label)

    vehicle_interact_button = Button.new()
    vehicle_interact_button.name = "VehicleInteractButton"
    vehicle_interact_button.text = "ENTER VEHICLE"
    vehicle_interact_button.anchor_left = 1.0
    vehicle_interact_button.anchor_top = 1.0
    vehicle_interact_button.anchor_right = 1.0
    vehicle_interact_button.anchor_bottom = 1.0
    vehicle_interact_button.offset_left = -158
    vehicle_interact_button.offset_top = -190
    vehicle_interact_button.offset_right = -16
    vehicle_interact_button.offset_bottom = -132
    vehicle_interact_button.add_theme_font_size_override("font_size", 13)
    vehicle_interact_button.visible = false
    vehicle_interact_button.pressed.connect(_on_vehicle_interact_pressed)
    hud_layer.add_child(vehicle_interact_button)

    vehicle_lights_button = Button.new()
    vehicle_lights_button.name = "VehicleLightsButton"
    vehicle_lights_button.text = "LIGHTS • OFF"
    vehicle_lights_button.anchor_left = 1.0
    vehicle_lights_button.anchor_top = 1.0
    vehicle_lights_button.anchor_right = 1.0
    vehicle_lights_button.anchor_bottom = 1.0
    vehicle_lights_button.offset_left = -158
    vehicle_lights_button.offset_top = -318
    vehicle_lights_button.offset_right = -16
    vehicle_lights_button.offset_bottom = -266
    vehicle_lights_button.add_theme_font_size_override("font_size", 12)
    vehicle_lights_button.visible = false
    vehicle_lights_button.pressed.connect(_on_vehicle_lights_pressed)
    hud_layer.add_child(vehicle_lights_button)

    vehicle_horn_button = Button.new()
    vehicle_horn_button.name = "VehicleHornButton"
    vehicle_horn_button.text = "HORN"
    vehicle_horn_button.anchor_left = 1.0
    vehicle_horn_button.anchor_top = 1.0
    vehicle_horn_button.anchor_right = 1.0
    vehicle_horn_button.anchor_bottom = 1.0
    vehicle_horn_button.offset_left = -158
    vehicle_horn_button.offset_top = -380
    vehicle_horn_button.offset_right = -16
    vehicle_horn_button.offset_bottom = -326
    vehicle_horn_button.add_theme_font_size_override("font_size", 14)
    vehicle_horn_button.visible = false
    vehicle_horn_button.pressed.connect(_on_vehicle_horn_pressed)
    hud_layer.add_child(vehicle_horn_button)

    vehicle_repair_button = Button.new()
    vehicle_repair_button.name = "VehicleRepairButton"
    vehicle_repair_button.text = "REPAIR VEHICLE"
    vehicle_repair_button.anchor_left = 1.0
    vehicle_repair_button.anchor_top = 1.0
    vehicle_repair_button.anchor_right = 1.0
    vehicle_repair_button.anchor_bottom = 1.0
    vehicle_repair_button.offset_left = -158
    vehicle_repair_button.offset_top = -254
    vehicle_repair_button.offset_right = -16
    vehicle_repair_button.offset_bottom = -198
    vehicle_repair_button.add_theme_font_size_override("font_size", 12)
    vehicle_repair_button.visible = false
    vehicle_repair_button.pressed.connect(_on_vehicle_repair_pressed)
    hud_layer.add_child(vehicle_repair_button)

func _build_hud_layout_editor() -> void:
    hud_layout_editor = HUD_EDITOR_SCRIPT.new()
    hud_layout_editor.name = "HudLayoutEditor"
    add_child(hud_layout_editor)
    var movable_controls: Array[Control] = [
        virtual_joystick,
        jump_button,
        combat_fire_button,
        combat_reload_button,
        character_skill_button,
        minimap,
        ping_category_button,
        settings_button,
        vehicle_interact_button,
        vehicle_lights_button,
        vehicle_horn_button,
        vehicle_repair_button
    ]
    hud_layout_editor.call("setup", hud_layer, movable_controls)

func _fire_arc_tool() -> void:
    if not is_instance_valid(backend_client) or not player.network_mode_enabled:
        pickup_notice.text = "ARC TOOL COMBAT IS ONLINE-MATCH ONLY"
        notice_time = 2.5
        return
    combat_sequence += 1
    if backend_client.fire_online_arc_tool(combat_sequence):
        var equipped: Dictionary = server_inventory.get("equipped", {}) if server_inventory.get("equipped", {}) is Dictionary else {}
        var weapon_id := str(equipped.get("tool", "arc_tool"))
        player.play_weapon_visual_action(weapon_id)
        if is_instance_valid(player.hero_visual):
            combat_feedback.play_shot(player.hero_visual.get_muzzle_position(), -player.global_transform.basis.z, weapon_id)

func _reload_arc_tool() -> void:
    if is_instance_valid(backend_client) and backend_client.reload_online_arc_tool():
        pickup_notice.text = "ARC TOOL RELOADING…"
        notice_time = 2.0

func _build_results_panel() -> void:
    results_panel = PanelContainer.new()
    results_panel.name = "MatchResultsPanel"
    results_panel.anchor_left = 0.06
    results_panel.anchor_right = 0.94
    results_panel.anchor_top = 0.12
    results_panel.anchor_bottom = 0.88
    results_panel.visible = false
    results_panel.z_index = 30
    hud_layer.add_child(results_panel)

    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 10)
    results_panel.add_child(layout)

    results_title = Label.new()
    results_title.text = "ZERO SURVIVORS"
    results_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    results_title.add_theme_font_size_override("font_size", 26)
    layout.add_child(results_title)

    results_subtitle = Label.new()
    results_subtitle.text = "MATCH RESULTS"
    results_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    results_subtitle.add_theme_font_size_override("font_size", 15)
    layout.add_child(results_subtitle)

    results_personal_summary = Label.new()
    results_personal_summary.text = "YOUR PERFORMANCE • WAITING FOR VERIFIED RESULT"
    results_personal_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    results_personal_summary.add_theme_font_size_override("font_size", 13)
    layout.add_child(results_personal_summary)

    var divider := HSeparator.new()
    layout.add_child(divider)

    var header := Label.new()
    header.text = "PLACE     PLAYER             KILLS    DAMAGE    TIME"
    header.add_theme_font_size_override("font_size", 11)
    layout.add_child(header)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    layout.add_child(scroll)

    results_list = VBoxContainer.new()
    results_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(results_list)

    var return_button := Button.new()
    return_button.text = "RETURN TO LOBBY"
    return_button.custom_minimum_size = Vector2(0, 48)
    return_button.pressed.connect(_return_to_lobby_after_match)
    layout.add_child(return_button)

func _cycle_ping_category() -> void:
    ping_category_index = (ping_category_index + 1) % 3
    var names := ["LOCATION", "DANGER", "LOOT"]
    ping_category_button.text = "PING: %s" % names[ping_category_index]

func _on_minimap_ping_requested(world_position: Vector2) -> void:
    if not is_instance_valid(backend_client) or not backend_client.is_match_connected():
        pickup_notice.text = "SQUAD PINGS REQUIRE AN ONLINE MATCH"
        notice_time = 2.5
        return
    var types := ["location", "danger", "loot"]
    if not backend_client.send_squad_ping(world_position, types[ping_category_index]):
        pickup_notice.text = "PING COULD NOT BE SENT"
        notice_time = 2.5

func _on_squad_ping_received(ping: Dictionary) -> void:
    if not is_instance_valid(minimap) or ping.is_empty():
        return
    minimap.call("add_squad_ping", ping)
    active_squad_ping = ping.duplicate(true)
    if str(ping.get("playerRef", "")) != local_player_ref:
        var kind := str(ping.get("pingType", "location")).to_upper()
        pickup_notice.text = "SQUAD %s PING • MARKED LOCATION" % kind
        notice_time = 2.5

func _on_storm_state_received(storm: Dictionary) -> void:
    server_storm_state = storm.duplicate(true)
    if not server_storm_state.has("serverTime"):
        server_storm_state["serverTime"] = int(Time.get_unix_time_from_system() * 1000.0)
    server_storm_received_at_ms = Time.get_ticks_msec()
    var phase_name := str(server_storm_state.get("phaseName", "SIGNAL"))
    var radius := float(server_storm_state.get("radius", 95.0))
    if is_instance_valid(storm_visual):
        storm_visual.scale = Vector3(radius / 95.0, 1.0, radius / 95.0)
    if storm.get("airdrops", []) is Array:
        _on_airdrop_state_updated(storm.get("airdrops", []))
    if is_instance_valid(pickup_notice):
        pickup_notice.text = "NULL STORM • %s • SAFE ZONE %.0f m" % [phase_name, radius]
        notice_time = 3.0

func _on_match_results_received(results: Dictionary) -> void:
    # Pull fresh server-owned career and mission data after the match result arrives.
    if is_instance_valid(backend_client) and backend_client.has_valid_session():
        backend_client.get_player_profile()
        backend_client.get_missions()
    if not is_instance_valid(results_panel):
        return
    for child in results_list.get_children():
        child.queue_free()

    var entries: Array = results.get("players", []) if results.get("players", []) is Array else []
    var winner_ref := ""
    var my_entry: Dictionary = {}
    for entry_value in entries:
        if not entry_value is Dictionary:
            continue
        var entry: Dictionary = entry_value
        if bool(entry.get("winner", false)) and winner_ref.is_empty():
            winner_ref = str(entry.get("playerRef", ""))
        if str(entry.get("playerRef", "")) == local_player_ref:
            my_entry = entry

    if not my_entry.is_empty() and bool(my_entry.get("winner", false)):
        results_title.text = "VICTORY • ZERO SURVIVOR"
    elif not my_entry.is_empty():
        results_title.text = "MATCH COMPLETE"
    else:
        results_title.text = "ZERO SURVIVORS • RESULTS"

    results_subtitle.text = "%d PLAYERS  •  %d TEAMS" % [
        int(results.get("playerCount", entries.size())),
        int(results.get("teamCount", 0))
    ]
    if not my_entry.is_empty():
        results_subtitle.text += "  •  YOUR PLACE #%d" % int(my_entry.get("placement", 0))
        var personal_survival := int(my_entry.get("survivalSeconds", 0))
        var match_kills := maxi(0, int(my_entry.get("kills", 0)))
        var match_won := bool(my_entry.get("winner", false))
        var match_xp := 100 + (match_kills * 25) + (100 if match_won else 0)
        var xp_breakdown := "MATCH +100  •  ELIMINATIONS +%d" % (match_kills * 25)
        if match_won:
            xp_breakdown += "  •  VICTORY +100"
        results_personal_summary.text = "YOUR PERFORMANCE  •  PLACE #%d  •  KILLS %d  •  DAMAGE %.0f  •  SURVIVAL %d:%02d\nXP EARNED  +%d  •  %s" % [
            int(my_entry.get("placement", 0)),
            match_kills,
            float(my_entry.get("damageDealt", 0.0)),
            personal_survival / 60,
            personal_survival % 60,
            match_xp,
            xp_breakdown
        ]
    else:
        results_personal_summary.text = "YOUR PERFORMANCE • PERSONAL RESULT NOT AVAILABLE"

    # Sort a local copy so the results screen always presents best placement first,
    # even if the server response arrives in a different order.
    var sorted_entries: Array = entries.duplicate()
    sorted_entries.sort_custom(func(a: Variant, b: Variant) -> bool:
        if not a is Dictionary or not b is Dictionary:
            return a is Dictionary
        var place_a := int(a.get("placement", 999999))
        var place_b := int(b.get("placement", 999999))
        if place_a != place_b:
            return place_a < place_b
        var kills_a := int(a.get("kills", 0))
        var kills_b := int(b.get("kills", 0))
        if kills_a != kills_b:
            return kills_a > kills_b
        return float(a.get("damageDealt", 0.0)) > float(b.get("damageDealt", 0.0))
    )
    for entry_value in sorted_entries:
        if not entry_value is Dictionary:
            continue
        var entry: Dictionary = entry_value
        var place := int(entry.get("placement", 0))
        var player_ref := str(entry.get("playerRef", "UNKNOWN"))
        var survival := int(entry.get("survivalSeconds", 0))
        var row := Label.new()
        var placement_tag := "#%d" % place
        if place == 1:
            placement_tag = "1ST"
            row.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
        elif place == 2:
            placement_tag = "2ND"
            row.add_theme_color_override("font_color", Color(0.78, 0.86, 0.96))
        elif place == 3:
            placement_tag = "3RD"
            row.add_theme_color_override("font_color", Color(0.88, 0.62, 0.42))
        row.text = "%s   %s   K:%d   DMG:%.0f   %d:%02d" % [
            placement_tag,
            player_ref.left(16),
            int(entry.get("kills", 0)),
            float(entry.get("damageDealt", 0.0)),
            survival / 60,
            survival % 60
        ]
        row.add_theme_font_size_override("font_size", 12)
        if bool(entry.get("winner", false)):
            row.text = "★ " + row.text
        if player_ref == local_player_ref:
            row.text = "▶ " + row.text
        results_list.add_child(row)

    if sorted_entries.is_empty():
        var empty_state := Label.new()
        empty_state.text = "NO VERIFIED PLAYER RESULTS AVAILABLE"
        empty_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        empty_state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        empty_state.add_theme_font_size_override("font_size", 15)
        empty_state.size_flags_vertical = Control.SIZE_EXPAND_FILL
        results_list.add_child(empty_state)

    results_panel.visible = true
    if is_instance_valid(status_label):
        status_label.text = "MATCH COMPLETE • RESULTS"

func _return_to_lobby_after_match() -> void:
    if is_instance_valid(results_panel):
        results_panel.visible = false
    if is_instance_valid(team_status_panel):
        team_status_panel.call("end_match_voice")
    if is_instance_valid(matchmaking_panel):
        matchmaking_panel.call("return_to_lobby")
        matchmaking_panel.visible = true
    elif is_instance_valid(backend_client):
        backend_client.close_match_instance()
    if is_instance_valid(player):
        player.set_spectator_target(null)
        if player.has_method("exit_network_match"):
            player.exit_network_match()
    for remote_value in remote_players.values():
        var remote := remote_value as Node3D
        if is_instance_valid(remote):
            remote.queue_free()
    remote_players.clear()
    elimination_crates.clear()
    spectator_button.visible = false
    spectator_button.disabled = false
    spectator_info_label.visible = false
    spectator_target_ref = ""
    _on_loot_state_updated({"drops": [], "crates": []})
    _on_airdrop_state_updated([])
    _on_energy_wall_state_updated([])
    _on_vehicle_state_updated([])
    active_airdrop_states.clear()
    known_airdrop_ids.clear()
    server_inventory.clear()
    received_first_loot_state = false
    local_player_ref = ""
    local_team_index = -1
    spectator_target_ref = ""
    latest_match_roster.clear()
    if is_instance_valid(network_status_label):
        network_status_label.visible = true
        network_status_label.text = "LOBBY • READY"
        network_status_label.add_theme_color_override("font_color", Color("#65D6A5"))
    _set_status("RETURNED TO LOBBY • READY FOR YOUR NEXT MATCH")

func _get_spectator_candidates() -> Array[String]:
    var candidates: Array[String] = []
    for ref_value in remote_players.keys():
        var ref := str(ref_value)
        var remote: Node3D = remote_players.get(ref)
        if (
            is_instance_valid(remote)
            and remote.visible
            and bool(remote.get_meta("server_connected", false))
            and not bool(remote.get_meta("server_eliminated", false))
        ):
            candidates.append(ref)
    candidates.sort()
    return candidates

func _cycle_spectator_target() -> void:
    var candidates := _get_spectator_candidates()
    if candidates.is_empty():
        spectator_target_ref = ""
        player.set_spectator_target(null)
        spectator_button.visible = true
        spectator_button.text = "NO SURVIVORS TO FOLLOW"
        spectator_button.disabled = true
        spectator_info_label.text = "SPECTATOR MODE • WAITING FOR MATCH RESULTS"
        spectator_info_label.visible = true
        if is_instance_valid(status_label):
            status_label.text = "ELIMINATED • NO SURVIVORS AVAILABLE"
        return
    var current_index := candidates.find(spectator_target_ref)
    var next_index := (current_index + 1) % candidates.size()
    spectator_target_ref = candidates[next_index]
    var target: Node3D = remote_players.get(spectator_target_ref)
    player.set_spectator_target(target)
    spectator_button.visible = true
    _refresh_spectator_hud()

func _refresh_spectator_hud() -> void:
    if not is_instance_valid(spectator_info_label) or not is_instance_valid(spectator_button):
        return
    if not is_instance_valid(player) or not player.network_eliminated:
        spectator_info_label.visible = false
        return
    var candidates := _get_spectator_candidates()
    var target: Node3D = remote_players.get(spectator_target_ref)
    if candidates.is_empty() or spectator_target_ref.is_empty() or not is_instance_valid(target) or not target.visible:
        spectator_info_label.text = "SPECTATOR MODE • NO ACTIVE TARGET"
        spectator_info_label.visible = true
        spectator_button.disabled = true
        spectator_button.text = "NO SURVIVORS TO FOLLOW"
        return
    spectator_button.disabled = candidates.size() <= 1
    spectator_button.text = "NEXT SURVIVOR  •  %d AVAILABLE" % candidates.size()
    var target_health := int(target.get_meta("server_health", 0))
    var target_max_health := maxi(1, int(target.get_meta("server_max_health", 200)))
    var target_team := int(target.get_meta("server_team_index", 0))
    spectator_info_label.text = "SPECTATING  %s  •  TEAM %02d  •  HP %d / %d" % [
        spectator_target_ref, target_team, target_health, target_max_health
    ]
    spectator_info_label.visible = true

func _on_combat_event_received(details: Dictionary) -> void:
    var event_type := str(details.get("event", ""))
    if event_type == "energy_wall_hit" or event_type == "energy_wall_destroyed":
        var wall_id := str(details.get("wallId", ""))
        var wall_visual: Node3D = energy_wall_visuals.get(wall_id)
        if is_instance_valid(wall_visual) and is_instance_valid(combat_feedback):
            combat_feedback.play_energy_wall_impact(
                wall_visual.global_position + Vector3(0.0, 1.4, 0.0),
                event_type == "energy_wall_destroyed"
            )
        return
    if event_type == "damage_state":
        var target_ref := str(details.get("targetRef", ""))
        var target_visual: ZeroSurvivorsHeroVisual
        if target_ref == local_player_ref:
            target_visual = player.hero_visual
        else:
            var damaged_remote: Node3D = remote_players.get(target_ref)
            if is_instance_valid(damaged_remote):
                target_visual = damaged_remote.get_meta("hero_visual")
        if float(details.get("shieldAbsorbed", 0.0)) > 0.0 and float(details.get("shield", 0.0)) <= 0.0:
            if is_instance_valid(target_visual):
                target_visual.play_shield_break()
            if target_ref == local_player_ref:
                pickup_notice.text = "SHIELD BREAK"
                notice_time = 2.5
        if bool(details.get("eliminated", false)) and target_ref == local_player_ref:
            status_label.text = "ELIMINATED • SPECTATING"
            if is_instance_valid(spectator_button):
                spectator_button.visible = true
            _cycle_spectator_target()
        return
    var shooter_ref := str(details.get("shooterRef", ""))
    var weapon_id := str(details.get("weaponId", "arc_tool"))
    var shooter: Node3D = remote_players.get(shooter_ref)
    var shooter_visual: ZeroSurvivorsHeroVisual = shooter.get_meta("hero_visual") if is_instance_valid(shooter) else null
    if event_type == "shot":
        if shooter_ref != local_player_ref and is_instance_valid(shooter_visual):
            shooter_visual.play_weapon_action(weapon_id)
            var origin_data: Dictionary = details.get("origin", {}) if details.get("origin", {}) is Dictionary else {}
            var direction_data: Dictionary = details.get("direction", {}) if details.get("direction", {}) is Dictionary else {}
            var origin := Vector3(float(origin_data.get("x", 0.0)), float(origin_data.get("y", 1.2)), float(origin_data.get("z", 0.0)))
            var direction := Vector3(float(direction_data.get("x", 0.0)), float(direction_data.get("y", 0.0)), float(direction_data.get("z", -1.0)))
            combat_feedback.play_shot(origin, direction, weapon_id)
        var target_ref := str(details.get("targetRef", ""))
        if bool(details.get("hit", false)) and not target_ref.is_empty():
            if target_ref == local_player_ref:
                if is_instance_valid(player.hero_visual):
                    player.hero_visual.play_hit_reaction()
            else:
                var target: Node3D = remote_players.get(target_ref)
                if is_instance_valid(target):
                    var target_visual: ZeroSurvivorsHeroVisual = target.get_meta("hero_visual")
                    if is_instance_valid(target_visual):
                        target_visual.play_hit_reaction()
            var hit_data: Dictionary = details.get("hitPosition", {}) if details.get("hitPosition", {}) is Dictionary else {}
            if not hit_data.is_empty():
                combat_feedback.play_confirmed_hit(Vector3(float(hit_data.get("x", 0.0)), float(hit_data.get("y", 1.0)), float(hit_data.get("z", 0.0))))
    elif event_type == "reload" and shooter_ref != local_player_ref and is_instance_valid(shooter_visual):
        var remaining := maxf(0.35, (float(details.get("reloadUntil", 0)) - float(details.get("serverTime", Time.get_ticks_msec()))) / 1000.0)
        shooter_visual.play_reload_action(weapon_id, remaining)

func _on_combat_action_updated(details: Dictionary) -> void:
    var action_type := str(details.get("type", ""))
    if action_type == "combat_reloading":
        var reload_weapon := str(details.get("weaponId", "arc_tool"))
        pickup_notice.text = "%s RELOADING…" % _server_item_name(reload_weapon).to_upper()
        if is_instance_valid(player.hero_visual):
            var reload_seconds := 1.5 if reload_weapon == "arc_tool" else (1.9 if reload_weapon == "pulse_carbine" else 2.2)
            player.hero_visual.play_reload_action(reload_weapon, reload_seconds)
    else:
        var weapon_id := str(details.get("weaponId", "arc_tool"))
        var ammo := int(details.get("ammo", 0))
        combat_fire_button.text = "%s %d" % [_server_item_name(weapon_id).to_upper(), ammo]
        if bool(details.get("hit", false)):
            pickup_notice.text = "✦ CONFIRMED HIT  •  -%d HP" % int(details.get("damage", 0))
            var target_ref := str(details.get("targetRef", ""))
            var target: Node3D = remote_players.get(target_ref)
            var impact_at := target.global_position + Vector3.UP * 1.1 if is_instance_valid(target) else player.global_position + (-player.global_transform.basis.z * 6.0) + Vector3.UP * 1.2
            combat_feedback.play_confirmed_hit(impact_at)
        else:
            pickup_notice.text = "%s PULSE • NO TARGET" % _server_item_name(weapon_id).to_upper()
    notice_time = 2.0
    var server_player: Dictionary = details.get("player", {}) if details.get("player", {}) is Dictionary else {}
    if not server_player.is_empty():
        var weapon_id := str(details.get("weaponId", server_player.get("equippedWeapon", "arc_tool")))
        combat_fire_button.text = "%s %d" % [_server_item_name(weapon_id).to_upper(), int(details.get("ammo", server_player.get("arcAmmo", 12)))]

func _set_action(action: String, pressed: bool) -> void:
    if not InputMap.has_action(action):
        return
    if pressed:
        Input.action_press(action)
    else:
        Input.action_release(action)

func _set_status(value: String) -> void:
    status_label.text = value
