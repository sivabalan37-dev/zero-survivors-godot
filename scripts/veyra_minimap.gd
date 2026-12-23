extends Control
## Lightweight Veyra tactical minimap. World X maps right; world Z maps down.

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
var storm_active := false
var outside_zone := false
var teammate_markers: Array = []

func _ready() -> void:
    custom_minimum_size = Vector2(156,156)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    queue_redraw()

func set_map_state(world_position: Vector3, yaw: float, radius: float, active: bool) -> void:
    player_world = world_position
    player_yaw = yaw
    safe_radius = clampf(radius, 0.0, MAP_HALF)
    storm_active = active
    outside_zone = Vector2(world_position.x, world_position.z).length() > safe_radius
    queue_redraw()

func set_teammates(teammates: Array) -> void:
    teammate_markers = teammates.duplicate(true)
    queue_redraw()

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

    if storm_active:
        var storm_px := safe_radius * scale_value
        draw_arc(center, storm_px, 0.0, TAU, 72, Color(0.12,0.88,1.0,0.95), 2.0, true)
        draw_circle(center, 2.0, Color(0.12,0.88,1.0,1.0))

    var teammate_count := 0
    for teammate in teammate_markers:
        if not teammate is Dictionary:
            continue
        var teammate_position: Vector3 = teammate.get("position", Vector3.ZERO)
        var teammate_point := _map_point(Vector2(teammate_position.x, teammate_position.z), center, scale_value)
        draw_circle(teammate_point, 4.0, Color(0.18,0.92,0.72,1.0))
        draw_arc(teammate_point, 5.8, 0.0, TAU, 20, Color(0.02,0.10,0.10,1.0), 1.2, true)
        draw_string(get_theme_default_font(), teammate_point + Vector2(6,-4), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.72,1.0,0.91,1.0))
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
