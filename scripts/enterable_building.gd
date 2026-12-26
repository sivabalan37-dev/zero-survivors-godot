extends Node3D
## First playable modular building for ZERO SURVIVORS.
## Procedural meshes are a temporary production-safe blockout; replace materials/art later.

const WALL_HEIGHT := 3.2
const HOUSE_WIDTH := 12.0
const HOUSE_DEPTH := 10.0
const DOOR_WIDTH := 2.0
const DOOR_HEIGHT := 2.35

const PICKUP_SCRIPT := preload("res://scripts/item_pickup.gd")

var door_pivot: Node3D
var door_is_open := false
var door_tween: Tween
var player_in_range := false
var interact_button: Button
var interaction_panel: PanelContainer
var status_label: Label

func _ready() -> void:
	name = "GreenfallEnterableHouse"
	add_to_group("network_building_doors")
	_build_house()
	_build_interaction_ui()

func _material(color: Color, roughness := 0.88) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _add_box(parent: Node, node_name: String, position: Vector3, size: Vector3, color: Color, collision := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = position
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = _material(color)
	body.add_child(visual)
	if collision:
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		body.add_child(collider)
	parent.add_child(body)
	return body

func _build_house() -> void:
	var shell := Node3D.new()
	shell.name = "BuildingShell"
	add_child(shell)

	# Concrete foundation and walkable interior floor.
	_add_box(shell, "Foundation", Vector3(0, -0.18, 0), Vector3(HOUSE_WIDTH + 0.5, 0.36, HOUSE_DEPTH + 0.5), Color("#777D7B"))
	_add_box(shell, "InteriorFloor", Vector3(0, 0.015, 0), Vector3(HOUSE_WIDTH - 0.24, 0.12, HOUSE_DEPTH - 0.24), Color("#B7A98E"))

	# Back and side walls.
	_add_box(shell, "BackWall", Vector3(0, WALL_HEIGHT * 0.5, -HOUSE_DEPTH * 0.5), Vector3(HOUSE_WIDTH, WALL_HEIGHT, 0.28), Color("#D7C8A9"))
	_add_box(shell, "LeftWall", Vector3(-HOUSE_WIDTH * 0.5, WALL_HEIGHT * 0.5, 0), Vector3(0.28, WALL_HEIGHT, HOUSE_DEPTH), Color("#C9B99B"))
	_add_box(shell, "RightWall", Vector3(HOUSE_WIDTH * 0.5, WALL_HEIGHT * 0.5, 0), Vector3(0.28, WALL_HEIGHT, HOUSE_DEPTH), Color("#C9B99B"))

	# Front wall is split around a real doorway opening.
	var side_width := (HOUSE_WIDTH - DOOR_WIDTH) * 0.5
	_add_box(shell, "FrontWallLeft", Vector3(-(DOOR_WIDTH + side_width) * 0.5, WALL_HEIGHT * 0.5, HOUSE_DEPTH * 0.5), Vector3(side_width, WALL_HEIGHT, 0.28), Color("#D7C8A9"))
	_add_box(shell, "FrontWallRight", Vector3((DOOR_WIDTH + side_width) * 0.5, WALL_HEIGHT * 0.5, HOUSE_DEPTH * 0.5), Vector3(side_width, WALL_HEIGHT, 0.28), Color("#D7C8A9"))
	_add_box(shell, "DoorHeader", Vector3(0, (WALL_HEIGHT + DOOR_HEIGHT) * 0.5, HOUSE_DEPTH * 0.5), Vector3(DOOR_WIDTH, WALL_HEIGHT - DOOR_HEIGHT, 0.28), Color("#D7C8A9"))

	# Hinged door with a matching physical collider.
	door_pivot = Node3D.new()
	door_pivot.name = "DoorHinge"
	door_pivot.position = Vector3(-DOOR_WIDTH * 0.5, 0.0, HOUSE_DEPTH * 0.5 - 0.08)
	shell.add_child(door_pivot)
	var door_body := AnimatableBody3D.new()
	door_body.name = "AnimatedDoorBody"
	door_body.position = Vector3(DOOR_WIDTH * 0.5, DOOR_HEIGHT * 0.5, 0)
	door_pivot.add_child(door_body)
	var door_mesh := MeshInstance3D.new()
	var door_box := BoxMesh.new()
	door_box.size = Vector3(DOOR_WIDTH, DOOR_HEIGHT, 0.16)
	door_mesh.mesh = door_box
	door_mesh.material_override = _material(Color("#65442D"))
	door_body.add_child(door_mesh)
	var door_collision := CollisionShape3D.new()
	var door_shape := BoxShape3D.new()
	door_shape.size = door_box.size
	door_collision.shape = door_shape
	door_body.add_child(door_collision)

	# Interior partition creates two connected rooms without blocking traversal.
	_add_box(shell, "InteriorPartitionLeft", Vector3(-3.0, 1.45, 0.5), Vector3(0.16, 2.9, 3.8), Color("#C8B99D"))
	_add_box(shell, "InteriorPartitionRight", Vector3(3.0, 1.45, -1.2), Vector3(0.16, 2.9, 2.5), Color("#C8B99D"))

	# Windows are visibly framed; openings are reserved in the wall layout for a later art pass.
	_add_window_frame(shell, Vector3(-HOUSE_WIDTH * 0.5 + 0.16, 1.9, -1.0), Vector2(1.8, 1.2))
	_add_window_frame(shell, Vector3(HOUSE_WIDTH * 0.5 - 0.16, 1.9, -1.0), Vector2(1.8, 1.2))
	_add_window_frame(shell, Vector3(2.8, 1.9, -HOUSE_DEPTH * 0.5 + 0.16), Vector2(1.8, 1.2))

	# Roof panels and a small front awning.
	_add_box(shell, "RoofSlab", Vector3(0, WALL_HEIGHT + 0.18, 0), Vector3(HOUSE_WIDTH + 0.6, 0.36, HOUSE_DEPTH + 0.6), Color("#59483B"))
	_add_box(shell, "FrontAwning", Vector3(0, 2.85, HOUSE_DEPTH * 0.5 + 0.65), Vector3(3.4, 0.18, 1.4), Color("#8C4D36"))

	# Simple interior props give the room scale and cover.
	_add_box(shell, "KitchenCounter", Vector3(-3.8, 0.55, -2.7), Vector3(2.6, 1.1, 0.75), Color("#77624B"))
	_add_box(shell, "DiningTable", Vector3(2.8, 0.65, 1.0), Vector3(2.2, 0.16, 1.2), Color("#76543A"))
	_add_box(shell, "StorageCabinet", Vector3(4.6, 1.0, -3.1), Vector3(1.0, 2.0, 0.65), Color("#806B53"))

	# Small local-training loot set, placed clear of furniture and doorways.
	_spawn_building_loot(shell, "pulse_cell", 36, Vector3(-1.3, 0.25, -3.1))
	_spawn_building_loot(shell, "field_kit", 1, Vector3(1.5, 0.25, -3.3))
	_spawn_building_loot(shell, "barrier_pod", 1, Vector3(-1.2, 0.25, 3.1))

	var sign := Label3D.new()
	sign.text = "GREENFALL RESIDENCE"
	sign.position = Vector3(0, 3.45, HOUSE_DEPTH * 0.5 + 0.25)
	sign.font_size = 30
	sign.outline_size = 5
	sign.modulate = Color("#F5D58A")
	add_child(sign)

func _spawn_building_loot(parent: Node, item_id: String, item_amount: int, at: Vector3) -> void:
	var pickup: Area3D = PICKUP_SCRIPT.new()
	pickup.name = "BuildingLoot_" + item_id
	pickup.item_id = item_id
	pickup.amount = item_amount
	pickup.position = at
	pickup.add_to_group("local_training_only")
	parent.add_child(pickup)

func _add_window_frame(parent: Node, center: Vector3, dimensions: Vector2) -> void:
	var glass := MeshInstance3D.new()
	var pane := BoxMesh.new()
	pane.size = Vector3(dimensions.x, dimensions.y, 0.08)
	glass.mesh = pane
	glass.position = center
	var glass_material := StandardMaterial3D.new()
	glass_material.albedo_color = Color(0.25, 0.62, 0.78, 0.48)
	glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_material.roughness = 0.2
	glass.material_override = glass_material
	parent.add_child(glass)
	var frame_color := Color("#493D31")
	_add_box(parent, "WindowFrameTop", center + Vector3(0, dimensions.y * 0.5, 0), Vector3(dimensions.x + 0.16, 0.12, 0.16), frame_color, false)
	_add_box(parent, "WindowFrameBottom", center - Vector3(0, dimensions.y * 0.5, 0), Vector3(dimensions.x + 0.16, 0.12, 0.16), frame_color, false)
	_add_box(parent, "WindowFrameLeft", center - Vector3(dimensions.x * 0.5, 0, 0), Vector3(0.12, dimensions.y, 0.16), frame_color, false)
	_add_box(parent, "WindowFrameRight", center + Vector3(dimensions.x * 0.5, 0, 0), Vector3(0.12, dimensions.y, 0.16), frame_color, false)

func _build_interaction_ui() -> void:
	var doorway_area := Area3D.new()
	doorway_area.name = "DoorwayInteractionArea"
	var area_shape := CollisionShape3D.new()
	var range_shape := BoxShape3D.new()
	range_shape.size = Vector3(4.2, 2.8, 3.0)
	area_shape.shape = range_shape
	area_shape.position = Vector3(0, 1.2, HOUSE_DEPTH * 0.5 + 1.0)
	doorway_area.add_child(area_shape)
	add_child(doorway_area)
	doorway_area.body_entered.connect(_on_doorway_body_entered)
	doorway_area.body_exited.connect(_on_doorway_body_exited)

	var layer := CanvasLayer.new()
	layer.name = "BuildingInteractionUI"
	add_child(layer)
	interaction_panel = PanelContainer.new()
	interaction_panel.visible = false
	interaction_panel.anchor_left = 1.0
	interaction_panel.anchor_top = 1.0
	interaction_panel.anchor_right = 1.0
	interaction_panel.anchor_bottom = 1.0
	interaction_panel.offset_left = -210
	interaction_panel.offset_top = -112
	interaction_panel.offset_right = -24
	interaction_panel.offset_bottom = -24
	layer.add_child(interaction_panel)
	var column := VBoxContainer.new()
	interaction_panel.add_child(column)
	status_label = Label.new()
	status_label.text = "GREENFALL HOUSE"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(status_label)
	interact_button = Button.new()
	interact_button.text = "OPEN DOOR"
	interact_button.custom_minimum_size = Vector2(170, 48)
	interact_button.pressed.connect(_toggle_door)
	column.add_child(interact_button)

func _on_doorway_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		player_in_range = true
		interaction_panel.visible = true

func _on_doorway_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D:
		player_in_range = false
		interaction_panel.visible = false

func _toggle_door() -> void:
	if not player_in_range or not is_instance_valid(door_pivot):
		return
	var requested_open := not door_is_open
	var backend := get_tree().get_first_node_in_group("game_backend")
	if is_instance_valid(backend) and backend.has_method("is_match_connected") and bool(backend.call("is_match_connected")):
		if bool(backend.call("request_online_building_state", "greenfall_house", requested_open)):
			interact_button.disabled = true
			status_label.text = "WAITING FOR SERVER..."
		else:
			status_label.text = "SERVER NOT READY"
		return
	_set_door_state(requested_open)

func apply_server_state(state: Dictionary) -> void:
	if str(state.get("buildingId", "")) != "greenfall_house":
		return
	_set_door_state(bool(state.get("isOpen", false)))

func _set_door_state(open: bool) -> void:
	door_is_open = open
	if is_instance_valid(interact_button):
		interact_button.disabled = false
		interact_button.text = "CLOSE DOOR" if door_is_open else "OPEN DOOR"
	if is_instance_valid(status_label):
		status_label.text = "DOOR OPEN" if door_is_open else "DOOR CLOSED"
	if not is_instance_valid(door_pivot):
		return
	if is_instance_valid(door_tween) and door_tween.is_running():
		door_tween.kill()
	door_tween = create_tween()
	door_tween.set_trans(Tween.TRANS_SINE)
	door_tween.set_ease(Tween.EASE_IN_OUT)
	var target_angle := -PI * 0.48 if door_is_open else 0.0
	door_tween.tween_property(door_pivot, "rotation:y", target_angle, 0.32)
