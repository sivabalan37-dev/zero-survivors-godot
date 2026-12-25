extends Control
## Lightweight Veyra tactical minimap. World X maps right; world Z maps down.
signal ping_requested(world_position: Vector2)

const MAP_HALF := 110.0
const POIS := [
    {"name":"ZT","pos":Vector2(0,0)},
    {"name":"LAB","pos":Vector2(-62,-48)},
    {"name":"RY","pos":Vector2(55,-58)},
    {"name":"FORT","pos":Vector2(-82,55)},
    {"name":"H7","pos":Vector2(78,55)},
    {"name":"GV","pos":Vector2(-20,76)},
    {"name":"MS","pos":Vector2(20,30)},
    {"name":"AIR","pos":Vector2(72,-4)},
    {"name":"DAM","pos":Vector2(-8,-78)},
    {"name":"QRY","pos":Vector2(-82,-5)},
    {"name":"MARSH","pos":Vector2(40,82)},
    {"name":"LIGHT","pos":Vector2(98,18)}
]
const ROADS := [[0,6],[6,5],[6,7],[7,2],[0,1],[1,9],[0,3],[3,5],[0,8],[8,2],[7,4],[4,11],[11,10],[10,5]]
const ROAD_POINTS := [
    Vector2(0,0),Vector2(-62,-48),Vector2(55,-58),Vector2(-82,55),
    Vector2(78,55),Vector2(-20,76),Vector2(20,30),Vector2(72,-4),
    Vector2(-8,-78),Vector2(-82,-5),Vector2(40,82),Vector2(98,18)
]
var player_world := Vector3.ZERO
var player_yaw := 0.0
var safe_radius := 95.0
var safe_center_world := Vector2.ZERO
var storm_active := false
var outside_zone := false
var teammate_markers: Array = []
var squad_pings: Array = []
var vehicle_markers: Array = []
var airdrop_markers: Array = []

func _ready() -> void:
    custom_minimum_size = Vector2(156,156)
    mouse_filter = Control.MOUSE_FILTER_STOP
    set_process(true)
    queue_redraw()

func set_map_state(world_position: Vector3, yaw: float, radius: float, active: bool, center_world: Vector2 = Vector2.ZERO) -> void:
    player_world = world_position
    player_yaw = yaw
    safe_radius = clampf(radius, 0.0, MAP_HALF)
    safe_center_world = center_world
    storm_active = active
    outside_zone = Vector2(world_position.x, world_position.z).distance_to(safe_center_world) > safe_radius
    queue_redraw()

func set_teammates(teammates: Array) -> void:
    teammate_markers = teammates.duplicate(true)
    queue_redraw()

func set_airdrops(drops: Array) -> void:
    airdrop_markers = drops.duplicate(true)
    queue_redraw()

func set_vehicles(vehicles: Array) -> void:
    vehicle_markers = vehicles.duplicate(true)
    queue_redraw()

func add_squad_ping(ping: Dictionary) -> void:
    if not ping.has("x") or not ping.has("z"):
        return
    squad_pings.append(ping.duplicate(true))
    while squad_pings.size() > 8:
        squad_pings.pop_front()
    queue_redraw()

func _process(_delta: float) -> void:
    var now := int(Time.get_unix_time_from_system() * 1000.0)
    var before := squad_pings.size()
    squad_pings = squad_pings.filter(func(ping): return int(ping.get("expiresAt", 0)) > now)
    if squad_pings.size() != before:
        queue_redraw()

func _gui_input(event: InputEvent) -> void:
    var pressed := false
    var point := Vector2.ZERO
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
        pressed = true
        point = event.position
    elif event is InputEventScreenTouch and event.pressed:
        pressed = true
        point = event.position
    if not pressed:
        return
    var map_size := minf(size.x, size.y) - 16.0
    var center := size * 0.5
    var island_rect := Rect2(center - Vector2(map_size, map_size) * 0.5, Vector2(map_size, map_size))
    if not island_rect.has_point(point):
        return
    var scale_value := map_size / (MAP_HALF * 2.0)
    var world := (point - center) / scale_value
    ping_requested.emit(Vector2(clampf(world.x, -MAP_HALF, MAP_HALF), clampf(world.y, -MAP_HALF, MAP_HALF)))
    accept_event()

func _map_point(world: Vector2, center: Vector2, scale_value: float) -> Vector2:
    return center + Vector2(world.x, world.y) * scale_value

func _draw() -> void:
    var rect := Rect2(Vector2.ZERO, size)
    draw_rect(rect, Color(0.015,0.055,0.075,0.94), true)
    draw_rect(rect, Color(0.15,0.78,0.88,0.95), false, 2.0)
    var inset := 8.0
    var map_size := minf(size.x, size.y) - inset * 2.0
    var center := size * 0.5
    var scale_value := map_size / (MAP_HALF * 2.0)
    var island_rect := Rect2(center - Vector2(map_size, map_size) * 0.5, Vector2(map_size, map_size))
    draw_rect(island_rect, Color(0.12,0.25,0.22,0.96), true)
    draw_rect(island_rect, Color(0.34,0.54,0.43,0.9), false, 1.0)

    for road in ROADS:
        var a := _map_point(ROAD_POINTS[road[0]], center, scale_value)
        var b := _map_point(ROAD_POINTS[road[1]], center, scale_value)
        draw_line(a, b, Color(0.64,0.57,0.39,0.8), 1.4, true)

    draw_line(_map_point(Vector2(-23,-110),center,scale_value),_map_point(Vector2(-8,110),center,scale_value),Color(0.12,0.55,0.72,0.8),2.0,true)
    draw_line(_map_point(Vector2(110,-30),center,scale_value),_map_point(Vector2(45,35),center,scale_value),Color(0.12,0.55,0.72,0.8),1.6,true)

    for poi in POIS:
        var point := _map_point(poi.pos, center, scale_value)
        draw_circle(point, 2.2, Color(0.93,0.85,0.59,0.95))

    for vehicle in vehicle_markers:
        if not vehicle is Dictionary:
            continue
        var vehicle_position: Dictionary = vehicle.get("position", {}) if vehicle.get("position", {}) is Dictionary else {}
        var vehicle_point := _map_point(
            Vector2(float(vehicle_position.get("x", 0.0)), float(vehicle_position.get("z", 0.0))),
            center, scale_value
        )
        var occupied := not str(vehicle.get("driverRef", "")).is_empty() or not str(vehicle.get("passengerRef", "")).is_empty()
        var vehicle_color := Color(1.0,0.66,0.22,1.0) if occupied else Color(0.48,0.86,0.96,1.0)
        draw_rect(Rect2(vehicle_point - Vector2(3.2,3.2), Vector2(6.4,6.4)), vehicle_color, true)
        var vehicle_label := "B" if str(vehicle.get("vehicleType", "")) == "sand_buggy" else "R"
        draw_string(get_theme_default_font(), vehicle_point + Vector2(4,-3), vehicle_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, vehicle_color)

    if storm_active:
        var storm_px := safe_radius * scale_value
        var safe_center_screen := _map_point(safe_center_world, center, scale_value)
        draw_arc(safe_center_screen, storm_px, 0.0, TAU, 72, Color(0.12,0.88,1.0,0.95), 2.0, true)
        draw_circle(safe_center_screen, 2.0, Color(0.12,0.88,1.0,1.0))

    for airdrop in airdrop_markers:
        if not airdrop is Dictionary:
            continue
        var pos: Dictionary = airdrop.get("position", {}) if airdrop.get("position", {}) is Dictionary else {}
        var marker := _map_point(Vector2(float(pos.get("x", 0.0)), float(pos.get("z", 0.0))), center, scale_value)
        var pulse := 1.0 + 0.18 * absf(sin(Time.get_ticks_msec() / 210.0))
        draw_circle(marker, 5.5 * pulse, Color(1.0,0.48,0.08,0.28))
        draw_colored_polygon(PackedVector2Array([marker + Vector2(0,-5), marker + Vector2(5,0), marker + Vector2(0,5), marker + Vector2(-5,0)]), Color(1.0,0.66,0.18,1.0))
        draw_string(get_theme_default_font(), marker + Vector2(7,-5), "AIRDROP", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0,0.82,0.52,1.0))

    var now_ms := int(Time.get_unix_time_from_system() * 1000.0)
    for ping in squad_pings:
        if int(ping.get("expiresAt", 0)) <= now_ms:
            continue
        var ping_point := _map_point(Vector2(float(ping.get("x", 0.0)), float(ping.get("z", 0.0))), center, scale_value)
        var ping_type := str(ping.get("pingType", "location"))
        var ping_color := Color(1.0,0.72,0.24,1.0)
        var ping_label := "GO"
        if ping_type == "danger":
            ping_color = Color(1.0,0.28,0.22,1.0)
            ping_label = "!"
        elif ping_type == "loot":
            ping_color = Color(0.28,0.92,1.0,1.0)
            ping_label = "$"
        var pulse := 1.0 + 0.22 * absf(sin(Time.get_ticks_msec() / 180.0))
        draw_circle(ping_point, 6.0 * pulse, Color(ping_color.r,ping_color.g,ping_color.b,0.24))
        draw_arc(ping_point, 7.0 * pulse, 0.0, TAU, 24, ping_color, 2.0, true)
        draw_line(ping_point + Vector2(-4,0), ping_point + Vector2(4,0), ping_color, 1.5, true)
        draw_line(ping_point + Vector2(0,-4), ping_point + Vector2(0,4), ping_color, 1.5, true)
        draw_string(get_theme_default_font(), ping_point + Vector2(8,-6), ping_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ping_color)

    var teammate_count := 0
    for teammate in teammate_markers:
        if not teammate is Dictionary:
            continue
        var teammate_position: Vector3 = teammate.get("position", Vector3.ZERO)
        var teammate_point := _map_point(Vector2(teammate_position.x, teammate_position.z), center, scale_value)
        var marker_label := str(teammate.get("label", "S"))
        var marker_color := Color(0.18,0.92,0.72,1.0)
        draw_circle(teammate_point, 5.0, Color(0.02,0.10,0.10,0.96))
        draw_circle(teammate_point, 3.8, marker_color)
        draw_string(get_theme_default_font(), teammate_point + Vector2(6,-5), marker_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.82,1.0,0.94,1.0))
        teammate_count += 1

    var player_point := _map_point(Vector2(player_world.x,player_world.z),center,scale_value)
    var heading := Vector2(sin(player_yaw),cos(player_yaw))
    draw_line(player_point, player_point + heading * 8.0, Color(1.0,1.0,1.0,1.0), 2.0, true)
    draw_circle(player_point, 4.0, Color(1.0,0.84,0.2,1.0))
    draw_arc(player_point, 5.5, 0.0, TAU, 20, Color(0.05,0.05,0.05,1.0), 1.0, true)

    if outside_zone:
        draw_rect(Rect2(Vector2(2,2),size-Vector2(4,4)),Color(1.0,0.24,0.12,0.9),false,3.0)
    draw_string(get_theme_default_font(),Vector2(7,13),"VEYRA",HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color(0.88,0.96,0.98,0.95))
    if teammate_count > 0:
        draw_string(get_theme_default_font(),Vector2(size.x-78,13),"TEAM +%d" % teammate_count,HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color(0.32,1.0,0.78,1.0))
    draw_string(get_theme_default_font(),Vector2(7,size.y-6),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color(0.88,0.96,0.98,0.9))
