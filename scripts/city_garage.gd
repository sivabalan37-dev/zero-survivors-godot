extends Node3D

const PICKUP_SCRIPT := preload("res://scripts/item_pickup.gd")
## Two-level walkable Rustyard garage blockout with workshop, office, stairs and touch shutter.

var shutter_root: Node3D
var shutter_open := false
var shutter_tween: Tween
var player_near := false
var panel: PanelContainer
var action_button: Button
var status_label: Label

func _ready() -> void:
	name = "RustyardCityGarage"
	add_to_group("network_building_doors")
	_build_garage()
	_build_touch_ui()

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.88
	return m

func _box(parent: Node, label: String, at: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.position = at
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = _mat(color)
	body.add_child(visual)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	return body

func _build_garage() -> void:
	var shell := Node3D.new()
	shell.name = "GarageStructure"
	add_child(shell)
	_box(shell, "Foundation", Vector3(0,-0.2,0), Vector3(18.5,0.4,16.5), Color("#555E61"))
	_box(shell, "GroundFloor", Vector3(0,0.03,0), Vector3(18,0.16,16), Color("#9A9C96"))
	_box(shell, "RearWall", Vector3(0,2,-8), Vector3(18,4,0.3), Color("#68777A"))
	_box(shell, "LeftWall", Vector3(-9,2,0), Vector3(0.3,4,16), Color("#788487"))
	_box(shell, "RightWall", Vector3(9,2,0), Vector3(0.3,4,16), Color("#788487"))
	_box(shell, "FrontLeftPier", Vector3(-7.2,2,8), Vector3(3.6,4,0.3), Color("#68777A"))
	_box(shell, "FrontRightPier", Vector3(7.2,2,8), Vector3(3.6,4,0.3), Color("#68777A"))
	_box(shell, "FrontHeader", Vector3(0,3.55,8), Vector3(10.8,0.9,0.3), Color("#68777A"))

	# Upper level is a walkable office deck with three-sided walls and a roof.
	_box(shell, "UpperFloor", Vector3(0,4,-2), Vector3(18,0.3,12), Color("#737B7B"))
	_box(shell, "UpperRearWall", Vector3(0,6,-8), Vector3(18,4,0.3), Color("#59696D"))
	_box(shell, "UpperLeftWall", Vector3(-9,6,-2), Vector3(0.3,4,12), Color("#59696D"))
	# Leave a doorway in the upper-right wall so the outside stair landing is reachable.
	_box(shell, "UpperRightWallFront", Vector3(9,6,1.5), Vector3(0.3,4,5), Color("#59696D"))
	_box(shell, "UpperRightWallRear", Vector3(9,6,-7), Vector3(0.3,4,2), Color("#59696D"))
	_box(shell, "Roof", Vector3(0,8.15,-2), Vector3(18.5,0.3,12.5), Color("#3D4A4D"))

	# Broad external steps on the right connect the ground to the upper deck.
	for i in range(10):
		_box(shell, "AccessStep_%02d" % i,
			Vector3(9.6,0.22 + float(i)*0.4,5.2 - float(i)*1.0),
			Vector3(2.8,0.44,1.35), Color("#A4A7A1"))
	_box(shell, "UpperLanding", Vector3(9.6,4.1,-5.0), Vector3(2.8,0.3,2.4), Color("#A4A7A1"))

	# Sliding shutter body and collider move together when the player taps the UI.
	shutter_root = Node3D.new()
	shutter_root.name = "AnimatedGarageShutter"
	shutter_root.position = Vector3(0,1.8,7.8)
	shell.add_child(shutter_root)
	var door := AnimatableBody3D.new()
	door.name = "ShutterBody"
	shutter_root.add_child(door)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(10.6,3.2,0.18)
	visual.mesh = mesh
	visual.material_override = _mat(Color("#B2B9B7"))
	door.add_child(visual)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	collision.shape = shape
	door.add_child(collision)

	# Ground-floor workshop equipment.
	_box(shell, "MechanicWorkbench", Vector3(-6.2,0.65,-4.8), Vector3(3,1.3,1), Color("#B16B36"))
	_box(shell, "ToolCabinet", Vector3(7,1.1,-5.2), Vector3(1.2,2.2,1), Color("#315C70"))
	_box(shell, "ServiceLift", Vector3(0,0.25,-1), Vector3(5.2,0.25,5), Color("#D2A83D"))
	_box(shell, "PartsStorage", Vector3(-6.7,1,1.8), Vector3(1.4,2,2.2), Color("#647A60"))
	# Upper office furniture and a partition.
	_box(shell, "OfficePartition", Vector3(0,5.5,-3.2), Vector3(0.16,3,5), Color("#A7B3B0"))
	_box(shell, "OfficeDesk", Vector3(-4.8,4.75,-5.5), Vector3(3,0.2,1.4), Color("#76583F"))
	_box(shell, "OfficeCabinet", Vector3(6.2,5, -6.2), Vector3(1.2,2,0.8), Color("#52666D"))
	_box(shell, "OfficeConsole", Vector3(3,4.7,-1), Vector3(2,0.9,0.8), Color("#354C59"))

	# Local-training loot in the workshop and the upper office.
	_spawn_building_loot(shell, "energy_cell", 24, Vector3(-4.0,0.25,4.5))
	_spawn_building_loot(shell, "armor_plate", 1, Vector3(5.0,0.25,-2.5))
	_spawn_building_loot(shell, "nova_repeater", 1, Vector3(5.0,0.25,4.5))

	var sign := Label3D.new()
	sign.text = "RUSTYARD • CITY GARAGE"
	sign.position = Vector3(0,4.5,8.25)
	sign.font_size = 34
	sign.outline_size = 6
	sign.modulate = Color("#F4C85B")
	add_child(sign)

func _spawn_building_loot(parent: Node, item_id: String, item_amount: int, at: Vector3) -> void:
	var pickup: Area3D = PICKUP_SCRIPT.new()
	pickup.name = "GarageLoot_" + item_id
	pickup.item_id = item_id
	pickup.amount = item_amount
	pickup.position = at
	pickup.add_to_group("local_training_only")
	parent.add_child(pickup)

func _build_touch_ui() -> void:
	var area := Area3D.new()
	area.name = "GarageEntranceRange"
	var range_collision := CollisionShape3D.new()
	var range_shape := BoxShape3D.new()
	range_shape.size = Vector3(13,3,4)
	range_collision.shape = range_shape
	range_collision.position = Vector3(0,1.4,9.2)
	area.add_child(range_collision)
	add_child(area)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)

	var layer := CanvasLayer.new()
	layer.name = "GarageTouchControls"
	add_child(layer)
	panel = PanelContainer.new()
	panel.visible = false
	panel.anchor_left = 1.0
	panel.anchor_top = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -230
	panel.offset_top = -118
	panel.offset_right = -20
	panel.offset_bottom = -20
	layer.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	status_label = Label.new()
	status_label.text = "CITY GARAGE"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(status_label)
	action_button = Button.new()
	action_button.text = "OPEN SHUTTER"
	action_button.custom_minimum_size = Vector2(190,50)
	action_button.pressed.connect(_toggle_shutter)
	column.add_child(action_button)

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		player_near = true
		panel.visible = true

func _on_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D:
		player_near = false
		panel.visible = false

func _toggle_shutter() -> void:
	if not player_near or not is_instance_valid(shutter_root):
		return
	var requested_open := not shutter_open
	var backend := get_tree().get_first_node_in_group("game_backend")
	if is_instance_valid(backend) and backend.has_method("is_match_connected") and bool(backend.call("is_match_connected")):
		if bool(backend.call("request_online_building_state", "rustyard_garage", requested_open)):
			action_button.disabled = true
			status_label.text = "WAITING FOR SERVER..."
		else:
			status_label.text = "SERVER NOT READY"
		return
	_set_shutter_state(requested_open)

func apply_server_state(state: Dictionary) -> void:
	if str(state.get("buildingId", "")) != "rustyard_garage":
		return
	_set_shutter_state(bool(state.get("isOpen", false)))

func _set_shutter_state(open: bool) -> void:
	shutter_open = open
	if is_instance_valid(action_button):
		action_button.disabled = false
		action_button.text = "CLOSE SHUTTER" if shutter_open else "OPEN SHUTTER"
	if is_instance_valid(status_label):
		status_label.text = "GARAGE OPEN" if shutter_open else "GARAGE CLOSED"
	if not is_instance_valid(shutter_root):
		return
	if is_instance_valid(shutter_tween) and shutter_tween.is_running():
		shutter_tween.kill()
	shutter_tween = create_tween()
	shutter_tween.set_trans(Tween.TRANS_SINE)
	shutter_tween.set_ease(Tween.EASE_IN_OUT)
	var target_y := 4.2 if shutter_open else 1.8
	shutter_tween.tween_property(shutter_root, "position:y", target_y, 0.55)
