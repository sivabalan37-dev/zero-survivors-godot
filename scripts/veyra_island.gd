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

var poi_root: Node3D

func _ready() -> void:
    _build_ocean_and_land()
    _build_rivers()
    _build_roads()
    _build_locations()
    _build_cover()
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
    _add_strip("NorthRiver",Vector3(-35,0.04,-110),Vector3(-8,0.04,110),7.0,Color(0.08,0.36,0.48))
    _add_strip("EastChannel",Vector3(110,0.05,-30),Vector3(45,0.05,35),5.0,Color(0.08,0.36,0.48))
    _add_strip("SouthInlet",Vector3(-8,0.05,-110),Vector3(20,0.05,-70),4.0,Color(0.08,0.36,0.48))

    _add_bridge(Vector3(-22,0.3,-12),Vector3(0,0,1),18.0)
    _add_bridge(Vector3(60,0.3,12),Vector3(0,0,1),16.0)
    _add_bridge(Vector3(5,0.3,-78),Vector3(1,0,0),18.0)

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

func _add_bridge(at: Vector3, direction: Vector3, length: float) -> void:
    var body := StaticBody3D.new()
    body.position = at
    var deck := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(8.0,0.5,length)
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
    for i in range(90):
        var x := randf_range(-104,104)
        var z := randf_range(-104,104)
        if Vector2(x,z).length() > 108:
            continue
        var tree := Node3D.new()
        tree.position = Vector3(x,0,z)
        var trunk := MeshInstance3D.new()
        var trunk_mesh := CylinderMesh.new()
        trunk_mesh.top_radius = 0.25
        trunk_mesh.bottom_radius = 0.4
        trunk_mesh.height = 2.2
        trunk.mesh = trunk_mesh
        trunk.position.y = 1.1
        trunk.material_override = _material(Color(0.25,0.17,0.1))
        tree.add_child(trunk)
        var crown := MeshInstance3D.new()
        var crown_mesh := SphereMesh.new()
        crown_mesh.radius = randf_range(1.6,2.8)
        crown_mesh.height = crown_mesh.radius*2.0
        crown.mesh = crown_mesh
        crown.position.y = 3.2
        crown.material_override = _material(Color(0.12,0.3,0.18))
        tree.add_child(crown)
        add_child(tree)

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
