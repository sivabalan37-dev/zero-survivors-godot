extends Node
## Client for the ZERO SURVIVORS Cloudflare API session foundation.
signal session_created(session_token: String, expires_at: int)
signal username_claimed(username: String)
signal matchmaking_ticket_updated(ticket: Dictionary)
signal match_ping_updated(ping_ms: int, quality: String)
signal match_instance_connecting
signal match_instance_connected(details: Dictionary)
signal match_instance_state_updated(state: Dictionary)
signal match_results_received(results: Dictionary)
signal storm_state_received(storm: Dictionary)
signal airdrop_state_updated(airdrops: Array)
signal vehicle_state_updated(vehicles: Array)
signal building_state_updated(state: Dictionary)
signal energy_wall_state_updated(walls: Array)
signal vehicle_action_updated(details: Dictionary)
signal vehicle_impact_received(details: Dictionary)
signal vehicle_horn_received(details: Dictionary)
signal squad_ping_received(ping: Dictionary)
signal team_chat_received(message: Dictionary)
signal match_instance_disconnected(code: int, reason: String)
signal character_action_updated(action: String, details: Dictionary)
signal match_scan_results(details: Dictionary)
signal loot_state_updated(state: Dictionary)
signal inventory_updated(inventory: Dictionary)
signal loot_claim_updated(details: Dictionary)
signal item_use_updated(details: Dictionary)
signal combat_action_updated(details: Dictionary)
signal combat_event_received(details: Dictionary)
signal request_failed(action: String, message: String)
signal currency_wallet_received(wallet: Dictionary)
signal currency_spend_completed(result: Dictionary)
signal collection_received(collection: Dictionary)
signal collection_purchase_completed(result: Dictionary)
signal collection_equip_completed(result: Dictionary)
signal mastery_reward_claim_completed(result: Dictionary)
signal mastery_cosmetic_equip_completed(result: Dictionary)
signal royale_emote_claim_completed(result: Dictionary)
signal royale_emote_equip_completed(result: Dictionary)
signal emote_played_received(details: Dictionary)
signal emote_action_failed_received(details: Dictionary)
signal missions_received(result: Dictionary)
signal mission_claim_completed(result: Dictionary)
signal match_history_received(result: Dictionary)
signal player_profile_received(profile: Dictionary)
signal friends_overview_received(result: Dictionary)
signal friend_search_received(result: Dictionary)
signal friend_action_completed(result: Dictionary)
signal squad_overview_received(result: Dictionary)
signal squad_action_completed(result: Dictionary)
signal squad_live_event_received(event: Dictionary)
signal squad_live_connection_changed(connected: bool)
signal squad_invite_received(event: Dictionary)
signal voice_join_grant_received(grant: Dictionary)

var base_url := ""
var session_token := ""
var session_expires_at := 0
var http: HTTPRequest
var pending_action := ""
var request_active := false
var match_socket: WebSocketPeer
var squad_socket: WebSocketPeer
var squad_live_desired := false
var squad_live_was_open := false
var squad_live_connect_started_at := 0
var squad_live_retry_remaining := 0.0
var squad_live_retry_delay := 1.0
var squad_live_ping_remaining := 25.0
var squad_live_refresh_pending := false
var squad_inbox_socket: WebSocketPeer
var squad_inbox_desired := false
var squad_inbox_was_open := false
var squad_inbox_connect_started_at := 0
var squad_inbox_retry_remaining := 0.0
var squad_inbox_retry_delay := 1.0
var squad_inbox_ping_remaining := 25.0
var socket_connect_started_at := 0
var socket_was_open := false
var match_input_sequence := 0
var vehicle_input_sequence := 0
var match_instance_info: Dictionary = {}
var pending_loot_drop_id := ""
var pending_loot_kind := "drop"
var server_time_offset_ms := 0
var presence_heartbeat_remaining := 1.0
var match_ping_ms := -1
var match_ping_sent_at_ms := 0
var match_ping_timer := 0.0
var equipped_royale_emote_id := ""

func _ready() -> void:
    base_url = str(ProjectSettings.get_setting("zero_survivors/api_base_url", "")).strip_edges().trim_suffix("/")
    http = HTTPRequest.new()
    http.timeout = 20.0
    add_child(http)
    http.request_completed.connect(_on_request_completed)

func is_configured() -> bool:
    return base_url.begins_with("https://")

func is_busy() -> bool:
    return request_active

func has_valid_session() -> bool:
    return not session_token.is_empty() and Time.get_unix_time_from_system() < session_expires_at - 30

func get_server_time_ms() -> int:
    return int(Time.get_unix_time_from_system() * 1000.0) + server_time_offset_ms

func _sync_server_time(server_time: Variant) -> void:
    if typeof(server_time) == TYPE_INT or typeof(server_time) == TYPE_FLOAT:
        server_time_offset_ms = int(server_time) - int(Time.get_unix_time_from_system() * 1000.0)

func create_session(firebase_id_token: String) -> void:
    if firebase_id_token.strip_edges().is_empty():
        request_failed.emit("session", "Sign in to Firebase before connecting to the game server.")
        return
    _send_request("session", "/v1/sessions", {}, firebase_id_token)

func get_currency_wallet() -> void:
    if not has_valid_session():
        request_failed.emit("currency_wallet", "Sign in to your game account to view your wallet.")
        return
    _send_request("currency_wallet", "/v1/wallet", {}, session_token, HTTPClient.METHOD_GET)

func spend_currency_item(item_id: String) -> void:
    if not has_valid_session():
        request_failed.emit("currency_spend", "Your game session expired. Sign in again.")
        return
    if not _is_valid_currency_item_id(item_id):
        request_failed.emit("currency_spend", "That shop item is invalid.")
        return
    var crypto := Crypto.new()
    var request_id := crypto.generate_random_bytes(16).hex_encode()
    _send_request("currency_spend", "/v1/wallet/spend", {
        "itemId": item_id,
        "idempotencyKey": request_id
    }, session_token)

func get_friends() -> void:
    if not has_valid_session():
        request_failed.emit("friends", "Sign in to view your friends.")
        return
    _send_request("friends", "/v1/friends", {}, session_token, HTTPClient.METHOD_GET)

func search_friends(query: String) -> void:
    if not has_valid_session():
        request_failed.emit("friend_search", "Sign in to search players.")
        return
    var clean := query.strip_edges()
    if clean.length() < 3 or clean.length() > 20:
        request_failed.emit("friend_search", "Enter at least 3 characters.")
        return
    _send_request("friend_search", "/v1/friends?q=" + clean.uri_encode(), {}, session_token, HTTPClient.METHOD_GET)

func send_friend_request(username: String) -> void:
    if not has_valid_session():
        request_failed.emit("friend_action", "Sign in to send friend requests.")
        return
    _send_request("friend_action", "/v1/friends/request", {"username": username}, session_token)

func respond_friend_request(request_id: String, accept: bool) -> void:
    if not has_valid_session():
        request_failed.emit("friend_action", "Sign in to respond to friend requests.")
        return
    _send_request("friend_action", "/v1/friends/respond", {"requestId": request_id, "accept": accept}, session_token)

func get_squad() -> void:
    if not has_valid_session():
        close_squad_connections()
        request_failed.emit("squad", "Sign in to open your squad.")
        return
    _send_request("squad", "/v1/squad", {}, session_token, HTTPClient.METHOD_GET)

func connect_squad_live() -> void:
    if not has_valid_session() or not is_configured():
        return
    squad_live_desired = true
    squad_live_retry_remaining = 0.0
    _open_squad_live_socket()

func close_squad_live() -> void:
    squad_live_desired = false
    squad_live_retry_remaining = 0.0
    squad_live_refresh_pending = false
    if is_instance_valid(squad_socket):
        squad_socket.close(1000, "Squad panel closed")
    squad_socket = null
    if squad_live_was_open:
        squad_live_connection_changed.emit(false)
    squad_live_was_open = false

func close_squad_connections() -> void:
    close_squad_live()
    close_squad_inbox()

func connect_squad_inbox() -> void:
    if not has_valid_session() or not is_configured():
        return
    squad_inbox_desired = true
    squad_inbox_retry_remaining = 0.0
    _open_squad_inbox_socket()

func close_squad_inbox() -> void:
    squad_inbox_desired = false
    squad_inbox_retry_remaining = 0.0
    if is_instance_valid(squad_inbox_socket):
        squad_inbox_socket.close(1000, "Squad panel closed")
    squad_inbox_socket = null
    squad_inbox_was_open = false

func _open_squad_inbox_socket() -> void:
    if not squad_inbox_desired or not has_valid_session() or is_instance_valid(squad_inbox_socket):
        return
    var socket_url := base_url.replace("https://", "wss://") + "/v1/squad/invitations/live"
    squad_inbox_socket = WebSocketPeer.new()
    var headers := PackedStringArray(["Authorization: Bearer " + session_token])
    squad_inbox_socket.handshake_headers = headers
    var error := squad_inbox_socket.connect_to_url(socket_url, TLSOptions.client())
    if error != OK:
        squad_inbox_socket = null
        squad_inbox_retry_remaining = squad_inbox_retry_delay
        squad_inbox_retry_delay = minf(15.0, squad_inbox_retry_delay * 2.0)
        return
    squad_inbox_connect_started_at = Time.get_ticks_msec()
    squad_inbox_was_open = false
    squad_inbox_ping_remaining = 25.0

func _handle_squad_inbox_message(raw: String) -> void:
    var parsed = JSON.parse_string(raw)
    if not parsed is Dictionary:
        return
    _sync_server_time(parsed.get("serverTime", null))
    var event_type := str(parsed.get("type", ""))
    if event_type == "squad.inbox.connected":
        squad_inbox_was_open = true
        squad_inbox_retry_delay = 1.0
        squad_inbox_retry_remaining = 0.0
        # Re-fetch durable invitations after initial sign-in and every reconnect.
        squad_live_refresh_pending = true
    elif event_type == "pong":
        pass
    elif event_type == "squad.invite":
        squad_invite_received.emit(parsed)
        squad_live_refresh_pending = true

func is_squad_live_connected() -> bool:
    return is_instance_valid(squad_socket) and squad_socket.get_ready_state() == WebSocketPeer.STATE_OPEN

func _open_squad_live_socket() -> void:
    if not squad_live_desired or not has_valid_session() or is_instance_valid(squad_socket):
        return
    var socket_url := base_url.replace("https://", "wss://") + "/v1/squad/live"
    squad_socket = WebSocketPeer.new()
    var headers := PackedStringArray(["Authorization: Bearer " + session_token])
    squad_socket.handshake_headers = headers
    var error := squad_socket.connect_to_url(socket_url, TLSOptions.client())
    if error != OK:
        squad_socket = null
        squad_live_retry_remaining = squad_live_retry_delay
        squad_live_retry_delay = minf(15.0, squad_live_retry_delay * 2.0)
        return
    squad_live_connect_started_at = Time.get_ticks_msec()
    squad_live_was_open = false
    squad_live_ping_remaining = 25.0

func _handle_squad_live_message(raw: String) -> void:
    var parsed = JSON.parse_string(raw)
    if not parsed is Dictionary:
        return
    _sync_server_time(parsed.get("serverTime", null))
    var event_type := str(parsed.get("type", ""))
    if event_type == "squad.connected":
        squad_live_was_open = true
        squad_live_retry_delay = 1.0
        squad_live_retry_remaining = 0.0
        squad_live_connection_changed.emit(true)
    elif event_type == "pong":
        pass
    elif event_type == "squad.refresh":
        squad_live_event_received.emit(parsed)
        squad_live_refresh_pending = true

func create_squad() -> void:
    _send_squad_action("/v1/squad/create", {})

func invite_squad_friend(username: String) -> void:
    _send_squad_action("/v1/squad/invite", {"username": username})

func respond_squad_invite(invite_id: String, accept: bool) -> void:
    _send_squad_action("/v1/squad/respond", {"inviteId": invite_id, "accept": accept})

func set_squad_ready(ready: bool) -> void:
    _send_squad_action("/v1/squad/ready", {"ready": ready})

func remove_squad_member(username: String) -> void:
    _send_squad_action("/v1/squad/remove", {"username": username})

func leave_squad() -> void:
    _send_squad_action("/v1/squad/leave", {})

func _send_squad_action(path: String, payload: Dictionary) -> void:
    if not has_valid_session():
        request_failed.emit("squad_action", "Sign in to manage your squad.")
        return
    _send_request("squad_action", path, payload, session_token)

func request_team_voice_join(match_id: String, mode: String, region: String) -> void:
    if not has_valid_session():
        request_failed.emit("voice_join", "Sign in before joining team voice.")
        return
    if mode not in ["duo", "squad"] or region not in ["asia", "europe", "north-america"] or not match_id.begins_with("zs_"):
        request_failed.emit("voice_join", "A valid team match is required.")
        return
    _send_request("voice_join", "/v1/voice/join", {
        "matchId": match_id,
        "mode": mode,
        "region": region
    }, session_token)

func get_player_profile() -> void:
    if not has_valid_session():
        request_failed.emit("player_profile", "Sign in to view your player profile.")
        return
    _send_request("player_profile", "/v1/profile", {}, session_token, HTTPClient.METHOD_GET)

func get_match_history() -> void:
    if not has_valid_session():
        request_failed.emit("match_history", "Sign in to view your match history.")
        return
    _send_request("match_history", "/v1/matches/history?limit=25", {}, session_token, HTTPClient.METHOD_GET)

func get_missions() -> void:
    if not has_valid_session():
        request_failed.emit("missions", "Sign in to your game account to view missions.")
        return
    _send_request("missions", "/v1/missions", {}, session_token, HTTPClient.METHOD_GET)

func claim_mission_reward(mission_id: String) -> void:
    if not has_valid_session():
        request_failed.emit("mission_claim", "Sign in to claim mission rewards.")
        return
    if mission_id.is_empty() or not mission_id.is_valid_identifier():
        request_failed.emit("mission_claim", "That mission is invalid.")
        return
    _send_request("mission_claim", "/v1/missions/claim", {"missionId": mission_id}, session_token)

func get_collection() -> void:
    if not has_valid_session():
        request_failed.emit("collection", "Sign in to your game account to view characters and pets.")
        return
    _send_request("collection", "/v1/collection", {}, session_token, HTTPClient.METHOD_GET)

func claim_royale_emote(track_id: String) -> void:
    if not has_valid_session():
        request_failed.emit("royale_emote_claim", "Sign in to claim Royale emotes.")
        return
    if track_id not in ["lucky_royale", "diamond_royale"]:
        request_failed.emit("royale_emote_claim", "That Royale reward track is invalid.")
        return
    _send_request("royale_emote_claim", "/v1/royale/emotes/claim", {"trackId": track_id}, session_token)

func equip_royale_emote(emote_id: String, slot: int = 1) -> void:
    if not has_valid_session():
        request_failed.emit("royale_emote_equip", "Sign in to equip Royale emotes.")
        return
    if emote_id not in ["royale_lucky_wave", "royale_diamond_salute"] or slot < 1 or slot > 4:
        request_failed.emit("royale_emote_equip", "That emote or slot is invalid.")
        return
    _send_request("royale_emote_equip", "/v1/royale/emotes/equip", {"emoteId": emote_id, "slot": slot}, session_token)

func equip_mastery_cosmetic(reward_id: String) -> void:
    if not has_valid_session():
        request_failed.emit("mastery_cosmetic_equip", "Sign in to equip mastery gifts.")
        return
    if not reward_id.begins_with("mastery_") or reward_id.length() > 64:
        request_failed.emit("mastery_cosmetic_equip", "That mastery gift is invalid.")
        return
    _send_request("mastery_cosmetic_equip", "/v1/collection/mastery/equip", {
        "rewardId": reward_id
    }, session_token)

func claim_mastery_milestone_reward(character_id: String, milestone_level: int) -> void:
    if not has_valid_session():
        request_failed.emit("mastery_reward_claim", "Sign in to claim mastery gifts.")
        return
    if not _is_valid_currency_item_id(character_id) or milestone_level < 5 or milestone_level > 100 or milestone_level % 5 != 0:
        request_failed.emit("mastery_reward_claim", "That mastery milestone is invalid.")
        return
    _send_request("mastery_reward_claim", "/v1/collection/mastery/claim", {
        "characterId": character_id,
        "milestoneLevel": milestone_level
    }, session_token)

func purchase_collection_asset(asset_id: String) -> void:
    if not has_valid_session():
        request_failed.emit("collection_purchase", "Your game session expired. Sign in again.")
        return
    if not _is_valid_currency_item_id(asset_id):
        request_failed.emit("collection_purchase", "That collection item is invalid.")
        return
    var crypto := Crypto.new()
    _send_request("collection_purchase", "/v1/collection/purchase", {
        "assetId": asset_id,
        "idempotencyKey": crypto.generate_random_bytes(16).hex_encode()
    }, session_token)

func equip_collection_asset(asset_id: String) -> void:
    if not has_valid_session():
        request_failed.emit("collection_equip", "Your game session expired. Sign in again.")
        return
    if not _is_valid_currency_item_id(asset_id):
        request_failed.emit("collection_equip", "That collection item is invalid.")
        return
    _send_request("collection_equip", "/v1/collection/equip", {"assetId": asset_id}, session_token)

func _is_valid_currency_item_id(value: String) -> bool:
    var validator := RegEx.new()
    if validator.compile("^[a-z0-9_]{2,48}$") != OK:
        return false
    return validator.search(value) != null

func claim_username(username: String) -> void:
    if not has_valid_session():
        request_failed.emit("username", "Your game session expired. Sign in again.")
        return
    _send_request("username", "/v1/usernames/claim", {"username": username}, session_token)

func join_matchmaking(mode: String, region: String = "asia") -> void:
    if not _validate_queue_options(mode, region):
        request_failed.emit("matchmaking", "Choose Solo, Duo or Squad and a supported region.")
        return
    if not has_valid_session():
        request_failed.emit("matchmaking", "Your game session expired. Sign in again.")
        return
    _send_request("matchmaking", "/v1/matchmaking/queue", {"mode": mode, "region": region}, session_token)

func get_matchmaking_status(mode: String, region: String = "asia") -> void:
    if not _validate_queue_options(mode, region):
        request_failed.emit("matchmaking", "Choose Solo, Duo or Squad and a supported region.")
        return
    if not has_valid_session():
        request_failed.emit("matchmaking", "Your game session expired. Sign in again.")
        return
    var path := "/v1/matchmaking/status?mode=%s&region=%s" % [mode, region]
    _send_request("matchmaking", path, {}, session_token, HTTPClient.METHOD_GET)

func leave_matchmaking(mode: String, region: String = "asia") -> void:
    if not _validate_queue_options(mode, region):
        request_failed.emit("matchmaking", "Choose Solo, Duo or Squad and a supported region.")
        return
    if not has_valid_session():
        request_failed.emit("matchmaking", "Your game session expired. Sign in again.")
        return
    _send_request("matchmaking", "/v1/matchmaking/leave", {"mode": mode, "region": region}, session_token)

func request_match_connection(match_id: String, mode: String, region: String = "asia") -> void:
    if not _validate_queue_options(mode, region) or not match_id.begins_with("zs_") or match_id.length() > 48:
        request_failed.emit("match_connect", "The match assignment is invalid.")
        return
    if not has_valid_session():
        request_failed.emit("match_connect", "Your game session expired. Sign in again.")
        return
    if not is_configured():
        request_failed.emit("match_connect", "The HTTPS game server URL is not configured.")
        return
    _send_request("match_connect", "/v1/matches/%s/connect" % match_id, {
        "mode": mode,
        "region": region
    }, session_token)

func is_match_connected() -> bool:
    return is_instance_valid(match_socket) and match_socket.get_ready_state() == WebSocketPeer.STATE_OPEN

func is_match_connecting() -> bool:
    return is_instance_valid(match_socket) and match_socket.get_ready_state() == WebSocketPeer.STATE_CONNECTING

func get_match_ping_ms() -> int:
    return match_ping_ms

func select_online_character(character_id: String) -> bool:
    if not is_match_connected() or character_id.is_empty():
        return false
    return match_socket.send_text(JSON.stringify({
        "type": "character_select",
        "characterId": character_id
    })) == OK

func activate_online_skill() -> bool:
    if not is_match_connected():
        return false
    return match_socket.send_text(JSON.stringify({"type": "skill_activate"})) == OK

func fire_online_arc_tool(sequence: int) -> bool:
    if not is_match_connected() or sequence < 1:
        return false
    return match_socket.send_text(JSON.stringify({
        "type": "combat_fire",
        "seq": sequence
    })) == OK

func reload_online_arc_tool() -> bool:
    if not is_match_connected():
        return false
    return match_socket.send_text(JSON.stringify({"type": "combat_reload"})) == OK

func claim_online_loot(drop_id: String) -> bool:
    if not is_match_connected() or pending_loot_drop_id != "" or not drop_id.begins_with("loot_"):
        return false
    var error := match_socket.send_text(JSON.stringify({
        "type": "loot_claim",
        "dropId": drop_id
    }))
    if error == OK:
        pending_loot_drop_id = drop_id
        pending_loot_kind = "drop"
        return true
    return false

func claim_online_crate(crate_id: String) -> bool:
    if not is_match_connected() or pending_loot_drop_id != "" or not crate_id.begins_with("crate_"):
        return false
    var error := match_socket.send_text(JSON.stringify({
        "type": "crate_claim",
        "crateId": crate_id
    }))
    if error == OK:
        pending_loot_drop_id = crate_id
        pending_loot_kind = "crate"
        return true
    return false

func deploy_online_energy_wall() -> bool:
    if not is_match_connected():
        return false
    return match_socket.send_text(JSON.stringify({"type": "energy_wall_deploy"})) == OK

func use_online_item(item_id: String) -> bool:
    if not is_match_connected() or item_id not in ["field_kit", "energy_cell"]:
        return false
    return match_socket.send_text(JSON.stringify({
        "type": "use_item",
        "itemId": item_id
    })) == OK

func equip_online_item(item_id: String) -> bool:
    if not is_match_connected() or item_id.is_empty():
        return false
    return match_socket.send_text(JSON.stringify({
        "type": "equip_item",
        "itemId": item_id
    })) == OK

func send_team_chat_message(message: String) -> bool:
    var clean := message.strip_edges()
    if not is_match_connected() or clean.is_empty() or clean.length() > 120:
        return false
    return match_socket.send_text(JSON.stringify({
        "type": "team_chat",
        "text": clean
    })) == OK

func send_squad_ping(world_position: Vector2, ping_type: String = "location") -> bool:
    if not is_match_connected():
        return false
    if absf(world_position.x) > 110.0 or absf(world_position.y) > 110.0:
        return false
    if not ["location", "danger", "loot"].has(ping_type):
        return false
    return match_socket.send_text(JSON.stringify({
        "type": "squad_ping",
        "pingType": ping_type,
        "x": world_position.x,
        "z": world_position.y
    })) == OK

func enter_online_vehicle(vehicle_id: String) -> bool:
    if not is_match_connected() or vehicle_id.is_empty():
        return false
    return match_socket.send_text(JSON.stringify({
        "type": "vehicle_enter",
        "vehicleId": vehicle_id
    })) == OK

func exit_online_vehicle() -> bool:
    if not is_match_connected():
        return false
    return match_socket.send_text(JSON.stringify({"type": "vehicle_exit"})) == OK

func repair_online_vehicle(vehicle_id: String) -> bool:
    if not is_match_connected() or vehicle_id.is_empty():
        return false
    return match_socket.send_text(JSON.stringify({
        "type": "vehicle_repair",
        "vehicleId": vehicle_id
    })) == OK

func set_online_vehicle_lights(enabled: bool) -> bool:
    if not is_match_connected():
        return false
    return match_socket.send_text(JSON.stringify({"type": "vehicle_lights", "enabled": enabled})) == OK

func honk_online_vehicle() -> bool:
    if not is_match_connected():
        return false
    return match_socket.send_text(JSON.stringify({"type": "vehicle_horn"})) == OK

func send_vehicle_input(steer: float, throttle: float) -> bool:
    if not is_match_connected():
        return false
    vehicle_input_sequence += 1
    return match_socket.send_text(JSON.stringify({
        "type": "vehicle_input",
        "seq": vehicle_input_sequence,
        "steer": clampf(steer, -1.0, 1.0),
        "throttle": clampf(throttle, -1.0, 1.0)
    })) == OK

func request_online_building_state(building_id: String, is_open: bool) -> bool:
    if not is_match_connected() or building_id not in ["greenfall_house", "rustyard_garage"]:
        return false
    return match_socket.send_text(JSON.stringify({
        "type": "building_interact",
        "buildingId": building_id,
        "isOpen": is_open
    })) == OK

func play_equipped_royale_emote(slot: int = 1) -> bool:
    if not is_match_connected() or slot < 1 or slot > 4:
        return false
    return match_socket.send_text(JSON.stringify({"type": "emote_play", "slot": slot})) == OK

func send_movement_input(move: Vector2, yaw: float = 0.0, jump: bool = false) -> bool:
    if not is_match_connected():
        return false
    match_input_sequence += 1
    var payload := {
        "type": "input",
        "seq": match_input_sequence,
        "moveX": clampf(move.x, -1.0, 1.0),
        "moveZ": clampf(move.y, -1.0, 1.0),
        "yaw": yaw,
        "jump": jump
    }
    return match_socket.send_text(JSON.stringify(payload)) == OK

func close_match_instance() -> void:
    pending_loot_drop_id = ""
    pending_loot_kind = "drop"
    if is_instance_valid(match_socket):
        match_socket.close(1000, "Leaving match")
    match_socket = null
    socket_was_open = false
    match_input_sequence = 0
    server_time_offset_ms = 0
    match_ping_ms = -1
    match_ping_sent_at_ms = 0
    match_ping_timer = 0.0
    match_ping_updated.emit(-1, "unknown")

func _open_match_socket(connect_url: String) -> void:
    if not connect_url.begins_with("wss://"):
        request_failed.emit("match_connect", "The server returned an insecure match connection URL.")
        return
    close_match_instance()
    match_socket = WebSocketPeer.new()
    var error := match_socket.connect_to_url(connect_url)
    if error != OK:
        match_socket = null
        request_failed.emit("match_connect", "Could not open the match connection.")
        return
    socket_connect_started_at = Time.get_ticks_msec()
    socket_was_open = false
    match_instance_connecting.emit()

func _process(delta: float) -> void:
    if has_valid_session():
        presence_heartbeat_remaining -= delta
        if presence_heartbeat_remaining <= 0.0 and not request_active:
            presence_heartbeat_remaining = 25.0
            _send_request("presence", "/v1/presence/heartbeat", {}, session_token)
    else:
        presence_heartbeat_remaining = 1.0
        close_squad_connections()

    if is_instance_valid(match_socket):
        match_socket.poll()
        var socket_state := match_socket.get_ready_state()
        if socket_state == WebSocketPeer.STATE_OPEN:
            socket_was_open = true
            match_ping_timer -= delta
            var now_ms := Time.get_ticks_msec()
            if match_ping_timer <= 0.0 and match_ping_sent_at_ms == 0:
                if match_socket.send_text(JSON.stringify({"type": "ping"})) == OK:
                    match_ping_sent_at_ms = now_ms
                    match_ping_timer = 2.0
            elif match_ping_sent_at_ms > 0 and now_ms - match_ping_sent_at_ms > 10000:
                match_ping_sent_at_ms = 0
                match_ping_ms = -1
                match_ping_updated.emit(-1, "timeout")
                match_ping_timer = 0.0
            while match_socket.get_available_packet_count() > 0:
                var packet := match_socket.get_packet()
                _handle_match_socket_message(packet.get_string_from_utf8())
        elif socket_state == WebSocketPeer.STATE_CLOSED:
            if socket_was_open:
                var close_code := match_socket.get_close_code()
                var close_reason := match_socket.get_close_reason()
                match_socket = null
                socket_was_open = false
                match_instance_disconnected.emit(close_code, close_reason)
            elif Time.get_ticks_msec() - socket_connect_started_at > 10000:
                match_socket = null
                request_failed.emit("match_connect", "The match server connection timed out.")

    if squad_live_desired and has_valid_session():
        if is_instance_valid(squad_socket):
            squad_socket.poll()
            var squad_state := squad_socket.get_ready_state()
            if squad_state == WebSocketPeer.STATE_OPEN:
                squad_live_ping_remaining -= delta
                if squad_live_ping_remaining <= 0.0:
                    squad_socket.send_text("ping")
                    squad_live_ping_remaining = 25.0
                while squad_socket.get_available_packet_count() > 0:
                    _handle_squad_live_message(squad_socket.get_packet().get_string_from_utf8())
            elif squad_state == WebSocketPeer.STATE_CLOSED:
                if squad_live_was_open:
                    squad_socket = null
                    squad_live_was_open = false
                    squad_live_connection_changed.emit(false)
                    squad_live_retry_remaining = squad_live_retry_delay
                    squad_live_retry_delay = minf(15.0, squad_live_retry_delay * 2.0)
                elif Time.get_ticks_msec() - squad_live_connect_started_at > 10000:
                    squad_socket = null
                    squad_live_retry_remaining = squad_live_retry_delay
                    squad_live_retry_delay = minf(15.0, squad_live_retry_delay * 2.0)
        else:
            squad_live_retry_remaining -= delta
            if squad_live_retry_remaining <= 0.0:
                _open_squad_live_socket()

    if squad_inbox_desired and has_valid_session():
        if is_instance_valid(squad_inbox_socket):
            squad_inbox_socket.poll()
            var inbox_state := squad_inbox_socket.get_ready_state()
            if inbox_state == WebSocketPeer.STATE_OPEN:
                squad_inbox_ping_remaining -= delta
                if squad_inbox_ping_remaining <= 0.0:
                    squad_inbox_socket.send_text("ping")
                    squad_inbox_ping_remaining = 25.0
                while squad_inbox_socket.get_available_packet_count() > 0:
                    _handle_squad_inbox_message(squad_inbox_socket.get_packet().get_string_from_utf8())
            elif inbox_state == WebSocketPeer.STATE_CLOSED:
                if squad_inbox_was_open:
                    squad_inbox_socket = null
                    squad_inbox_was_open = false
                    squad_inbox_retry_remaining = squad_inbox_retry_delay
                    squad_inbox_retry_delay = minf(15.0, squad_inbox_retry_delay * 2.0)
                elif Time.get_ticks_msec() - squad_inbox_connect_started_at > 10000:
                    squad_inbox_socket = null
                    squad_inbox_retry_remaining = squad_inbox_retry_delay
                    squad_inbox_retry_delay = minf(15.0, squad_inbox_retry_delay * 2.0)
        else:
            squad_inbox_retry_remaining -= delta
            if squad_inbox_retry_remaining <= 0.0:
                _open_squad_inbox_socket()
    if squad_live_refresh_pending and not request_active and has_valid_session():
        squad_live_refresh_pending = false
        get_squad()

func _handle_match_socket_message(raw: String) -> void:
    var parsed = JSON.parse_string(raw)
    if not parsed is Dictionary:
        request_failed.emit("match_connect", "The match server sent an unreadable packet.")
        return
    _sync_server_time(parsed.get("serverTime", null))
    match str(parsed.get("type", "")):
        "pong":
            if match_ping_sent_at_ms > 0:
                match_ping_ms = maxi(0, Time.get_ticks_msec() - match_ping_sent_at_ms)
                match_ping_sent_at_ms = 0
                var quality := "good" if match_ping_ms <= 80 else ("fair" if match_ping_ms <= 150 else "poor")
                match_ping_updated.emit(match_ping_ms, quality)
        "welcome":
            match_instance_info = parsed
            if parsed.get("storm", {}) is Dictionary:
                var welcome_storm: Dictionary = parsed.get("storm", {})
                _sync_server_time(welcome_storm.get("serverTime", null))
                storm_state_received.emit(welcome_storm)
            if parsed.get("airdrops", []) is Array:
                airdrop_state_updated.emit(parsed.get("airdrops", []))
            if parsed.get("vehicles", []) is Array:
                vehicle_state_updated.emit(parsed.get("vehicles", []))
            if parsed.get("buildingStates", []) is Array:
                for building_state in parsed.get("buildingStates", []):
                    if building_state is Dictionary:
                        building_state_updated.emit(building_state)
            if parsed.get("energyWalls", []) is Array:
                energy_wall_state_updated.emit(parsed.get("energyWalls", []))
            if parsed.get("inventory", {}) is Dictionary:
                inventory_updated.emit(parsed.get("inventory", {}))
            if parsed.get("loot", []) is Array or parsed.get("crates", []) is Array:
                loot_state_updated.emit({"drops": parsed.get("loot", []), "crates": parsed.get("crates", [])})
            match_instance_connected.emit(parsed)
        "state":
            match_instance_state_updated.emit(parsed)
        "vehicle_state":
            vehicle_state_updated.emit(parsed.get("vehicles", []))
        "building_state":
            if parsed.get("state", {}) is Dictionary:
                building_state_updated.emit(parsed.get("state", {}))
        "emote_played":
            emote_played_received.emit(parsed)
        "emote_action_error":
            emote_action_failed_received.emit(parsed)
        "energy_wall_state":
            energy_wall_state_updated.emit(parsed.get("walls", []))
        "energy_wall_deployed":
            energy_wall_state_updated.emit([parsed.get("wall", {})])
            inventory_updated.emit(parsed.get("inventory", {}))
        "vehicle_action", "vehicle_repaired":
            vehicle_action_updated.emit(parsed)
            if parsed.get("inventory", {}) is Dictionary:
                inventory_updated.emit(parsed.get("inventory", {}))
        "vehicle_impact":
            vehicle_impact_received.emit(parsed)
        "vehicle_horn":
            vehicle_horn_received.emit(parsed)
        "match_results":
            match_results_received.emit(parsed.get("results", {}))
        "storm_state":
            storm_state_received.emit(parsed)
            if parsed.get("airdrops", []) is Array:
                airdrop_state_updated.emit(parsed.get("airdrops", []))
        "squad_ping":
            squad_ping_received.emit(parsed.get("ping", {}))
        "team_chat":
            team_chat_received.emit(parsed.get("message", {}))
        "player_update":
            match_instance_state_updated.emit(parsed)
        "character_selected":
            character_action_updated.emit("selected", parsed)
        "skill_activated":
            character_action_updated.emit("skill_activated", parsed)
        "scan_results":
            match_scan_results.emit(parsed)
        "combat_result", "combat_reloading":
            combat_action_updated.emit(parsed)
        "combat_event":
            combat_event_received.emit(parsed)
        "loot_state":
            loot_state_updated.emit(parsed)
        "crate_claimed":
            pending_loot_drop_id = ""
            pending_loot_kind = "drop"
            inventory_updated.emit(parsed.get("inventory", {}))
            loot_claim_updated.emit({
                "ok": true,
                "kind": "crate",
                "dropId": str(parsed.get("crateId", "")),
                "remainingCount": int(parsed.get("remainingCount", 0)),
                "transferred": parsed.get("transferred", {})
            })
        "loot_claimed":
            pending_loot_drop_id = ""
            inventory_updated.emit(parsed.get("inventory", {}))
            loot_claim_updated.emit({"ok": true, "dropId": str(parsed.get("dropId", "")), "itemId": str(parsed.get("itemId", "")), "amount": int(parsed.get("amount", 0))})
        "equipment_updated":
            inventory_updated.emit(parsed.get("inventory", {}))
        "item_used":
            inventory_updated.emit(parsed.get("inventory", {}))
            item_use_updated.emit(parsed)
        "error":
            var code := str(parsed.get("code", "UNKNOWN"))
            if pending_loot_drop_id != "":
                loot_claim_updated.emit({"ok": false, "kind": pending_loot_kind, "dropId": pending_loot_drop_id, "code": code})
                pending_loot_drop_id = ""
                pending_loot_kind = "drop"
            request_failed.emit("match_connect", "The match server rejected a message: %s" % code)

func _validate_queue_options(mode: String, region: String) -> bool:
    return mode in ["solo", "duo", "squad"] and region in ["asia", "europe", "north-america"]

func _send_request(action: String, path: String, payload: Dictionary, bearer: String, method: int = HTTPClient.METHOD_POST) -> void:
    if not is_configured():
        request_failed.emit(action, "Add the HTTPS API URL in Project Settings: zero_survivors/api_base_url.")
        return
    if request_active:
        request_failed.emit(action, "Another server request is still running. Try again shortly.")
        return

    pending_action = action
    var headers := PackedStringArray([
        "Content-Type: application/json",
        "Authorization: Bearer " + bearer
    ])
    var request_body := JSON.stringify(payload) if method != HTTPClient.METHOD_GET else ""
    var error := http.request(base_url + path, headers, method, request_body)
    if error != OK:
        pending_action = ""
        request_failed.emit(action, "Could not start the server request. Check your connection.")
        return
    request_active = true

func _on_request_completed(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    request_active = false
    var action := pending_action
    pending_action = ""
    var parsed = JSON.parse_string(body.get_string_from_utf8())
    if response_code < 200 or response_code >= 300:
        var message := "Server request failed (HTTP %d)." % response_code
        if parsed is Dictionary:
            var error_code := str(parsed.get("code", "")).strip_edges()
            var error_message := str(parsed.get("message", message))
            message = (error_code + ": " + error_message) if not error_code.is_empty() else error_message
        request_failed.emit(action, message)
        return
    if not parsed is Dictionary:
        request_failed.emit(action, "The game server returned an unreadable response.")
        return

    match action:
        "session":
            session_token = str(parsed.get("sessionToken", ""))
            session_expires_at = int(parsed.get("expiresAt", 0))
            if session_token.is_empty() or session_expires_at <= 0:
                session_token = ""
                session_expires_at = 0
                request_failed.emit(action, "The server did not return a valid game session.")
            else:
                connect_squad_inbox()
                session_created.emit(session_token, session_expires_at)
        "username":
            username_claimed.emit(str(parsed.get("username", "")))
        "currency_wallet":
            var wallet: Dictionary = parsed.get("wallet", {}) if parsed.get("wallet", {}) is Dictionary else {}
            currency_wallet_received.emit(wallet)
        "currency_spend":
            currency_spend_completed.emit(parsed)
        "missions":
            missions_received.emit(parsed)
            get_currency_wallet()
        "match_history":
            match_history_received.emit(parsed)
        "player_profile":
            var profile: Dictionary = parsed.get("profile", {}) if parsed.get("profile", {}) is Dictionary else {}
            player_profile_received.emit(profile)
        "presence":
            pass
        "friends":
            friends_overview_received.emit(parsed)
        "squad":
            connect_squad_inbox()
            var squad_data: Dictionary = parsed.get("squad", {}) if parsed.get("squad", {}) is Dictionary else {}
            if squad_data.is_empty():
                close_squad_live()
            else:
                connect_squad_live()
            squad_overview_received.emit(parsed)
        "squad_action":
            squad_action_completed.emit(parsed)
            get_squad()
        "friend_search":
            friend_search_received.emit(parsed)
        "friend_action":
            friend_action_completed.emit(parsed)
            get_friends()
        "mission_claim":
            mission_claim_completed.emit(parsed)
            get_missions()
        "collection":
            var collection: Dictionary = parsed.get("collection", {}) if parsed.get("collection", {}) is Dictionary else {}
            var royale: Dictionary = collection.get("royaleEmotes", {}) if collection.get("royaleEmotes", {}) is Dictionary else {}
            equipped_royale_emote_id = str(royale.get("equippedEmoteId", ""))
            collection_received.emit(collection)
        "collection_purchase":
            collection_purchase_completed.emit(parsed)
        "collection_equip":
            collection_equip_completed.emit(parsed)
        "mastery_reward_claim":
            mastery_reward_claim_completed.emit(parsed)
            get_collection()
        "mastery_cosmetic_equip":
            mastery_cosmetic_equip_completed.emit(parsed)
            get_collection()
        "royale_emote_claim":
            royale_emote_claim_completed.emit(parsed)
            get_collection()
        "royale_emote_equip":
            royale_emote_equip_completed.emit(parsed)
            get_collection()
        "matchmaking":
            var ticket = parsed.get("ticket", {})
            matchmaking_ticket_updated.emit(ticket if ticket is Dictionary else {})
        "voice_join":
            voice_join_grant_received.emit(parsed)
        "match_connect":
            var connect_url := str(parsed.get("connectUrl", ""))
            if connect_url.is_empty():
                request_failed.emit(action, "The server did not return a match connection URL.")
            else:
                _open_match_socket(connect_url)
        _:
            request_failed.emit(action, "Unknown server response.")
