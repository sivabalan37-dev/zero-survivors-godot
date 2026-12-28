extends Node3D
## Veyra Island greybox. One world unit is approximately 5.45 metres.

const ISLAND_SIZE := 220.0
const POIS := [
    {"name":"ZERO TOWER","pos":Vector2(0, 0),"kind":"tower","color":Color(0.05,0.72,0.86)},
    {"name":"RESEARCH LAB","pos":Vector2(-62,-48),"kind":"lab","color":Color(0.35,0.75,0.9)},
    {"name":"RUSTYARD","pos":Vector2(55,-58),"kind":"yard","color":Color(0.9,0.42,0.18)},
    {"name":"CLIFFTOP FORT","pos":Vector2(-82,55),"kind":"fort","color":Color(0.82,0.78,0.55)},
    {"name":"HARBOR 7","pos":Vector2(78,55),"kind":"harbor","color":Color(0.25,0.65,0.9)},
    {"name":"GREENFALL VILLAGE","pos":Vector2(-20,76),"kind":"village","color":Color(0.35,0.78,0.38)},
    {"name":"MARKET SQUARE","pos":Vector2(20,30),"kind":"market","color":Color(0.95,0.72,0.25)},
    {"name":"AIRSTRIP","pos":Vector2(72,-4),"kind":"airstrip","color":Color(0.72,0.78,0.82)},
    {"name":"DAM GATE","pos":Vector2(-8,-78),"kind":"dam","color":Color(0.25,0.68,0.8)},
    {"name":"OLD QUARRY","pos":Vector2(-82,-5),"kind":"quarry","color":Color(0.68,0.63,0.54)},
    {"name":"MONSOON MARSH","pos":Vector2(40,82),"kind":"marsh","color":Color(0.38,0.7,0.55)},
    {"name":"LIGHTHOUSE POINT","pos":Vector2(98,18),"kind":"lighthouse","color":Color(0.9,0.86,0.65)}
]
const ROAD_LINKS := [[0,6],[6,5],[6,7],[7,2],[0,1],[1,9],[0,3],[3,5],[0,8],[8,2],[7,4],[4,11],[11,10],[10,5]]
const BEACONS := [Vector2(-42,-12),Vector2(42,-18),Vector2(-40,48),Vector2(52,48),Vector2(0,-48)]

const TREE_POSITIONS := [
    Vector2(80.95, 34.41),
    Vector2(-52.32, 19.43),
    Vector2(-16.14, -36.4),
    Vector2(93.19, 15.07),
    Vector2(-42.59, 27.57),
    Vector2(-1.98, -44.12),
    Vector2(-8.28, -90.59),
    Vector2(-87.02, 21.71),
    Vector2(1.81, 50.56),
    Vector2(-83.6, -20.34),
    Vector2(-71.08, 28.2),
    Vector2(-34.09, -9.64),
    Vector2(49.33, 81.66),
    Vector2(0.62, 56.54),
    Vector2(48.31, -86.82),
    Vector2(-4.11, 58.67),
    Vector2(-15.55, -26.86),
    Vector2(-23.23, -63.04),
    Vector2(6.21, -27.42),
    Vector2(53.18, -78.91),
    Vector2(-73.7, 39.71),
    Vector2(56.44, -35.57),
    Vector2(36.96, 22.9),
    Vector2(14.29, 75.11),
    Vector2(-31.87, 14.09),
    Vector2(-34.05, 84.37),
    Vector2(-20.13, 50.14),
    Vector2(47.98, -20.19),
    Vector2(68.02, 29.9),
    Vector2(27.83, -68.82),
    Vector2(38.95, -9.89),
    Vector2(-18.78, -102.91),
    Vector2(-38.63, 54.72),
    Vector2(48.44, 77.28),
    Vector2(49.92, -67.8),
    Vector2(12.42, -28.83),
    Vector2(62.93, -42.72),
    Vector2(75.01, -69.88),
    Vector2(-25.2, 16.64),
    Vector2(-76.53, -30.21),
    Vector2(83.37, -29.39),
    Vector2(-39.22, -61.29),
    Vector2(-37.41, -75.88),
    Vector2(32.31, 11.28),
    Vector2(-18.12, -58.41),
    Vector2(72.39, -56.51),
    Vector2(-33.46, 18.4),
    Vector2(51.95, 7.29),
    Vector2(43.9, -69.68),
    Vector2(69.65, -48.58),
    Vector2(95.42, -35.35),
    Vector2(29.18, 82.53),
    Vector2(26.26, -77.88),
    Vector2(-1.46, 62.28),
    Vector2(-8.16, 40.11),
    Vector2(32.33, -33.78),
    Vector2(-47.26, 55.4),
    Vector2(50.41, -47.63),
    Vector2(-43.44, 45.34),
    Vector2(22.84, 4.5),
    Vector2(31.86, 67.27),
    Vector2(-4.95, 45.02),
    Vector2(-20.89, 67.37),
    Vector2(-32.12, 53.39),
    Vector2(46.04, 14.29),
    Vector2(-2.23, 14.74),
    Vector2(0.29, -25.79),
    Vector2(-72.04, 11.63),
    Vector2(70.91, 73.98),
    Vector2(-40.92, -52.26),
    Vector2(-89.35, 32.56),
    Vector2(9.01, 26.94),
    Vector2(-40.65, 5.56),
    Vector2(-52.7, -73.12),
    Vector2(53.52, -57.94),
    Vector2(39.97, 94.65),
    Vector2(87.79, -45),
    Vector2(56.59, -11.49),
    Vector2(61.54, 11.24),
    Vector2(-81.41, 42.78),
    Vector2(87.33, -32.37),
    Vector2(4.84, 73.03),
    Vector2(-79.15, -2.22),
    Vector2(-44.57, -32.57),
    Vector2(15.7, -36.48),
    Vector2(-78.31, 69.49),
    Vector2(-0.08, 19.99),
    Vector2(-15.28, -99.85),
    Vector2(9.06, 69.61),
    Vector2(93.32, -19.62)
]

var poi_root: Node3D

func _ready() -> void:
    _build_ocean_and_land()
    _build_island_boundary()
    _build_rivers()
    _build_roads()
    _build_locations()
    _build_cover()
    _build_grass_detail()
    _build_reboot_beacons()

func _material(color: Color, roughness := 0.9) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = roughness
    return mat

func _build_ocean_and_land() -> void:
    var ocean := MeshInstance3D.new()
    var sea := PlaneMesh.new()
    sea.size = Vector2(340,340)
    ocean.mesh = sea
    ocean.position.y = -1.4
    ocean.material_override = _material(Color(0.025,0.18,0.27))
    add_child(ocean)

    var land := StaticBody3D.new()
    land.name = "VeyraIslandGround"
    var ground_mesh := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(ISLAND_SIZE,ISLAND_SIZE)
    ground_mesh.mesh = plane
    ground_mesh.material_override = _material(Color(0.22,0.34,0.23))
    land.add_child(ground_mesh)
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(ISLAND_SIZE,1.0,ISLAND_SIZE)
    collider.shape = shape
    collider.position.y = -0.5
    land.add_child(collider)
    add_child(land)

    for i in range(18):
        var angle := TAU * float(i) / 18.0
        var reef := MeshInstance3D.new()
        var rock := SphereMesh.new()
        rock.radius = randf_range(3.0,7.0)
        rock.height = rock.radius * 1.1
        reef.mesh = rock
        reef.position = Vector3(cos(angle)*116.0,-0.3,sin(angle)*116.0)
        reef.material_override = _material(Color(0.16,0.29,0.25))
        add_child(reef)

func _build_rivers() -> void:
    _add_water_channel(
        "NorthRiver",Vector3(-35,0.04,-110),Vector3(-8,0.04,110),7.0,
        Vector3(-23,0,-12),10.0,Color(0.08,0.36,0.48)
    )
    _add_water_channel(
        "EastChannel",Vector3(110,0.05,-30),Vector3(45,0.05,35),5.0,
        Vector3(90,0,-10),10.0,Color(0.08,0.36,0.48)
    )
    _add_water_channel(
        "SouthInlet",Vector3(-8,0.05,-110),Vector3(20,0.05,-70),4.0,
        Vector3(6,0,-91),10.0,Color(0.08,0.36,0.48)
    )

    # Bridge decks sit across the channel and align with the collision cut-outs.
    _add_bridge(Vector3(-23,0.3,-12),Vector3(0.9926,0,-0.1218),18.0)
    _add_bridge(Vector3(90,0.3,-10),Vector3(0.70710678,0,0.70710678),16.0)
    _add_bridge(Vector3(6,0.3,-91),Vector3(0.8192,0,-0.5735),18.0)

func _add_strip(label: String, start: Vector3, finish: Vector3, width: float, color: Color) -> void:
    var delta := finish - start
    var mesh_node := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = Vector3(width,0.08,delta.length())
    mesh_node.mesh = box
    mesh_node.position = (start+finish)*0.5
    mesh_node.rotation.y = atan2(delta.x,delta.z)
    mesh_node.material_override = _material(color)
    mesh_node.name = label
    add_child(mesh_node)

func _add_water_channel(
    label: String,
    start: Vector3,
    finish: Vector3,
    width: float,
    bridge_center: Vector3,
    bridge_opening_width: float,
    color: Color
) -> void:
    _add_strip(label,start,finish,width,color)

    var delta := finish-start
    var length := Vector2(delta.x,delta.z).length()
    var tangent := Vector3(delta.x,0,delta.z).normalized()
    var center_offset := (bridge_center-start).dot(tangent)
    var gap_start := clampf(center_offset-bridge_opening_width*0.5,0.0,length)
    var gap_end := clampf(center_offset+bridge_opening_width*0.5,0.0,length)

    if gap_start > 0.1:
        _add_water_collision_segment(
            label+"_Block_A",start,start+tangent*gap_start,width
        )
    if length-gap_end > 0.1:
        _add_water_collision_segment(
            label+"_Block_B",start+tangent*gap_end,finish,width
        )

func _add_water_collision_segment(label: String, start: Vector3, finish: Vector3, width: float) -> void:
    var delta := finish-start
    var segment_length := Vector2(delta.x,delta.z).length()
    if segment_length <= 0.1:
        return
    var body := StaticBody3D.new()
    body.name = label
    body.position = (start+finish)*0.5 + Vector3(0,2.0,0)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(width,4.0,segment_length)
    collision.shape = shape
    body.add_child(collision)
    body.rotation.y = atan2(delta.x,delta.z)
    add_child(body)

func _add_bridge(at: Vector3, direction: Vector3, length: float) -> void:
    var body := StaticBody3D.new()
    body.position = at
    var deck := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(10.0,0.5,length)
    deck.mesh = mesh
    deck.material_override = _material(Color(0.43,0.42,0.36))
    body.add_child(deck)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = mesh.size
    collision.shape = shape
    body.add_child(collision)
    body.rotation.y = atan2(direction.x,direction.z)
    add_child(body)

func _build_roads() -> void:
    for link in ROAD_LINKS:
        var a: Vector2 = POIS[link[0]].pos
        var b: Vector2 = POIS[link[1]].pos
        var delta := b-a
        var road := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(4.0,0.06,delta.length())
        road.mesh = mesh
        road.position = Vector3((a.x+b.x)*0.5,0.06,(a.y+b.y)*0.5)
        road.rotation.y = atan2(delta.x,delta.y)
        road.material_override = _material(Color(0.27,0.29,0.27))
        add_child(road)
        for t in range(1,4):
            var p := a.lerp(b,float(t)/4.0)
            _add_road_cover(Vector3(p.x,0.0,p.y))

func _add_road_cover(at: Vector3) -> void:
    var marker := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.5,0.05,0.5)
    marker.mesh = mesh
    marker.position = at + Vector3(0,0.08,0)
    marker.material_override = _material(Color(0.85,0.72,0.36))
    add_child(marker)

func _build_locations() -> void:
    for i in range(POIS.size()):
        var poi: Dictionary = POIS[i]
        var center: Vector2 = poi.pos
        var root := Node3D.new()
        root.name = str(poi.name).replace(" ","")
        root.position = Vector3(center.x,0,center.y)
        add_child(root)
        _build_landmark(root, str(poi.kind), poi.color)
        _add_location_label(root, str(poi.name), poi.color)
        _add_location_buildings(root, str(poi.kind), poi.color)
        if str(poi.kind) == "village":
            var enterable_house: Node3D = load("res://scripts/enterable_building.gd").new()
            enterable_house.name = "GreenfallEnterableHouse"
            enterable_house.position = Vector3(17.0, 0.0, -7.0)
            root.add_child(enterable_house)
        if str(poi.kind) == "yard":
            var city_garage: Node3D = load("res://scripts/city_garage.gd").new()
            city_garage.name = "RustyardCityGarage"
            city_garage.position = Vector3(15.0, 0.0, -12.0)
            root.add_child(city_garage)

func _build_landmark(root: Node3D, kind: String, color: Color) -> void:
    if kind == "tower" or kind == "lighthouse":
        _add_box_building(root,Vector3(0,5,0),Vector3(8,10,8),color)
        for y in range(1,4):
            _add_box_building(root,Vector3(0,10.0+float(y)*5.0,0),Vector3(5,3,5),Color(0.12,0.2,0.24))
    elif kind == "airstrip":
        _add_box_building(root,Vector3(0,0.12,0),Vector3(12,0.12,65),Color(0.31,0.33,0.34))
        _add_box_building(root,Vector3(-12,2,-18),Vector3(16,4,12),color)
    elif kind == "dam":
        _add_box_building(root,Vector3(0,3,0),Vector3(34,6,5),color)
    elif kind == "harbor":
        for i in range(3):
            _add_box_building(root,Vector3(-12.0+float(i)*12.0,0.5,-5),Vector3(9,1,22),Color(0.35,0.3,0.22))
    elif kind == "quarry" or kind == "fort":
        for i in range(4):
            var rock_body := StaticBody3D.new()
            rock_body.position = Vector3(-12.0+float(i%2)*24.0,0,-8.0+float(i/2)*16.0)
            var rock := MeshInstance3D.new()
            var mesh := BoxMesh.new()
            mesh.size = Vector3(9,randf_range(4,10),8)
            rock.mesh = mesh
            rock.position.y = mesh.size.y * 0.5
            rock.material_override = _material(color.darkened(0.2))
            rock_body.add_child(rock)

            var rock_collider := CollisionShape3D.new()
            var rock_shape := BoxShape3D.new()
            rock_shape.size = mesh.size
            rock_collider.shape = rock_shape
            rock_collider.position.y = mesh.size.y * 0.5
            rock_body.add_child(rock_collider)
            root.add_child(rock_body)

func _add_location_buildings(root: Node3D, kind: String, color: Color) -> void:
    var count := 3
    if kind == "village" or kind == "market":
        count = 6
    elif kind == "lab":
        count = 4
    for i in range(count):
        var x := float(i%3)*9.0-9.0
        var z := float(i/3)*10.0+8.0
        var height := 3.5 if kind == "marsh" else 5.0
        var building_color := color.darkened(0.15+float(i%3)*0.08)
        _add_box_building(root,Vector3(x,height*0.5,z),Vector3(7,height,7),building_color)

func _add_box_building(root: Node3D, at: Vector3, dimensions: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.position = at
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    visual.mesh = mesh
    visual.material_override = _material(color)
    body.add_child(visual)
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = dimensions
    collider.shape = shape
    body.add_child(collider)
    root.add_child(body)

func _add_location_label(root: Node3D, label_text: String, color: Color) -> void:
    var label := Label3D.new()
    label.text = label_text
    label.position = Vector3(0,12,0)
    label.font_size = 44
    label.outline_size = 8
    label.modulate = color
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    root.add_child(label)


func _build_cover() -> void:
    for i in range(TREE_POSITIONS.size()):
        var tree := Node3D.new()
        tree.name = "Tree_%02d" % (i + 1)
        tree.position = Vector3(TREE_POSITIONS[i].x,0,TREE_POSITIONS[i].y)

        var trunk := MeshInstance3D.new()
        var trunk_mesh := CylinderMesh.new()
        trunk_mesh.top_radius = 0.25
        trunk_mesh.bottom_radius = 0.4
        trunk_mesh.height = 2.2
        trunk.mesh = trunk_mesh
        trunk.position.y = 1.1
        trunk.material_override = _material(Color(0.25,0.17,0.1))
        tree.add_child(trunk)

        var trunk_body := StaticBody3D.new()
        trunk_body.name = "TreeTrunkCollider"
        var trunk_collision := CollisionShape3D.new()
        var trunk_shape := CylinderShape3D.new()
        trunk_shape.radius = 0.4
        trunk_shape.height = 2.2
        trunk_collision.shape = trunk_shape
        trunk_collision.position.y = 1.1
        trunk_body.add_child(trunk_collision)
        tree.add_child(trunk_body)

        var crown := MeshInstance3D.new()
        var crown_mesh := SphereMesh.new()
        crown_mesh.radius = randf_range(1.6,2.8)
        crown_mesh.height = crown_mesh.radius*2.0
        crown.mesh = crown_mesh
        crown.position.y = 3.2
        crown.material_override = _material(Color(0.12,0.3,0.18))
        tree.add_child(crown)
        add_child(tree)

func _build_grass_detail() -> void:
    # One MultiMesh draw call for lightweight ground detail; grass is decorative
    # and deliberately has no collision or gameplay effect.
    var grass_mesh := BoxMesh.new()
    grass_mesh.size = Vector3(0.10, 0.34, 0.045)
    var grass_material := _material(Color(0.31, 0.48, 0.25))
    grass_mesh.material = grass_material

    var multimesh := MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = grass_mesh
    multimesh.instance_count = 420

    var rng := RandomNumberGenerator.new()
    rng.seed = 2049
    var placed := 0
    var attempts := 0
    while placed < multimesh.instance_count and attempts < 3000:
        attempts += 1
        var x := rng.randf_range(-101.0, 101.0)
        var z := rng.randf_range(-101.0, 101.0)
        var point := Vector2(x, z)
        var blocked := false
        for poi in POIS:
            if point.distance_to(poi.pos) < 15.0:
                blocked = true
                break
        if blocked:
            continue
        for tree_position in TREE_POSITIONS:
            if point.distance_to(tree_position) < 3.0:
                blocked = true
                break
        if blocked:
            continue
        for link in ROAD_LINKS:
            var a: Vector2 = POIS[link[0]].pos
            var b: Vector2 = POIS[link[1]].pos
            if _distance_to_segment(point, a, b) < 3.2:
                blocked = true
                break
        if blocked:
            continue
        var rotation := rng.randf_range(0.0, TAU)
        var scale := rng.randf_range(0.65, 1.35)
        var basis := Basis(Vector3.UP, rotation).scaled(Vector3(scale, scale, scale))
        multimesh.set_instance_transform(placed, Transform3D(basis, Vector3(x, 0.17 * scale, z)))
        placed += 1

    multimesh.instance_count = placed
    var grass := MultiMeshInstance3D.new()
    grass.name = "LowCostGrassDetail"
    grass.multimesh = multimesh
    grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(grass)

func _distance_to_segment(point: Vector2, start: Vector2, finish: Vector2) -> float:
    var segment := finish - start
    var length_squared := segment.length_squared()
    if length_squared <= 0.0001:
        return point.distance_to(start)
    var t := clampf((point - start).dot(segment) / length_squared, 0.0, 1.0)
    return point.distance_to(start + segment * t)

func _build_reboot_beacons() -> void:
    for i in range(BEACONS.size()):
        var beacon := Node3D.new()
        beacon.name = "RebootBeacon_%02d" % (i+1)
        beacon.position = Vector3(BEACONS[i].x,0,BEACONS[i].y)
        var base := MeshInstance3D.new()
        var base_mesh := CylinderMesh.new()
        base_mesh.top_radius = 1.8
        base_mesh.bottom_radius = 2.2
        base_mesh.height = 0.7
        base.mesh = base_mesh
        base.position.y = 0.35
        base.material_override = _material(Color(0.05,0.55,0.68))
        beacon.add_child(base)
        var mast := MeshInstance3D.new()
        var mast_mesh := CylinderMesh.new()
        mast_mesh.top_radius = 0.25
        mast_mesh.bottom_radius = 0.4
        mast_mesh.height = 5.0
        mast.mesh = mast_mesh
        mast.position.y = 3.0
        mast.material_override = _material(Color(0.1,0.85,0.95))
        beacon.add_child(mast)
        add_child(beacon)

func _build_island_boundary() -> void:
    # Keep players inside the 220 x 220 playable island. The low dark-rock
    # perimeter is visible from the ground and also provides solid collision.
    var wall_material := _material(Color(0.12, 0.19, 0.20))
    var wall_height := 7.0
    var wall_thickness := 3.0
    var half_size := ISLAND_SIZE * 0.5
    var segments := 12
    var segment_length := ISLAND_SIZE / float(segments)

    for side in range(4):
        for index in range(segments):
            var body := StaticBody3D.new()
            body.name = "CoastBoundary_%d_%02d" % [side, index]

            var center := -half_size + segment_length * (float(index) + 0.5)
            var dimensions := Vector3(wall_thickness, wall_height, segment_length + 0.5)
            var position := Vector3.ZERO

            if side == 0:
                position = Vector3(-half_size, wall_height * 0.5 - 1.0, center)
            elif side == 1:
                position = Vector3(half_size, wall_height * 0.5 - 1.0, center)
            elif side == 2:
                position = Vector3(center, wall_height * 0.5 - 1.0, -half_size)
                dimensions = Vector3(segment_length + 0.5, wall_height, wall_thickness)
            else:
                position = Vector3(center, wall_height * 0.5 - 1.0, half_size)
                dimensions = Vector3(segment_length + 0.5, wall_height, wall_thickness)

            body.position = position

            var visual := MeshInstance3D.new()
            var mesh := BoxMesh.new()
            mesh.size = dimensions
            visual.mesh = mesh
            visual.material_override = wall_material
            body.add_child(visual)

            var collision := CollisionShape3D.new()
            var shape := BoxShape3D.new()
            shape.size = dimensions
            collision.shape = shape
            body.add_child(collision)
            add_child(body)

