extends Node3D
class_name ZeroSurvivorsHeroVisual

# Lightweight original low-poly hero rig built from primitives at runtime.
# No external assets or copyrighted character likenesses are used.
const PALETTES := {
    "kael_vanguard": [Color("#d8e3e8"), Color("#e0a52e"), Color("#263744")],
    "nyra_flux": [Color("#4bc7d8"), Color("#d9fbff"), Color("#17465b")],
    "orion_spark": [Color("#e1a84a"), Color("#fff0a8"), Color("#49351d")],
    "mira_tide": [Color("#67c9d5"), Color("#eaf7f5"), Color("#17647b")],
    "ren_sol": [Color("#f1bb42"), Color("#fff0bd"), Color("#9b4b26")],
    "aya_kestrel": [Color("#bb7bdb"), Color("#f0d8ff"), Color("#39264f")],
    "taro_ember": [Color("#d75a39"), Color("#ffcb69"), Color("#522b27")],
    "sena_void": [Color("#555b85"), Color("#9fa7d5"), Color("#171b35")],
    "dax_storm": [Color("#377fbd"), Color("#9de5ff"), Color("#172d49")],
    "niko_arc": [Color("#41b6a2"), Color("#b9fff0"), Color("#1c514e")],
    "elara_wisp": [Color("#a98ce0"), Color("#f4e9ff"), Color("#45356e")],
    "orion_crest": [Color("#b8a36b"), Color("#f3df9a"), Color("#3d3a32")],
    "lyra_frost": [Color("#a9d9f4"), Color("#f3fbff"), Color("#416b91")],
    "kairo_nova": [Color("#ed7a48"), Color("#ffe0a0"), Color("#713c34")],
    "vesper_quill": [Color("#658a9b"), Color("#c5e7ed"), Color("#253d4d")],
    "bram_iron": [Color("#747f89"), Color("#d5dbe0"), Color("#313b46")],
    "zuri_flash": [Color("#d9bf4e"), Color("#fff4a8"), Color("#655020")],
    "noa_harmony": [Color("#df8aa8"), Color("#ffe4ed"), Color("#663c56")],
    "silas_echo": [Color("#4c9a8a"), Color("#bce7d8"), Color("#24443e")],
    "rhea_comet": [Color("#dc725c"), Color("#ffe0b2"), Color("#63364b")]
}

var body_parts: Array[MeshInstance3D] = []
var animated_limbs: Array[Node3D] = []
var walk_time := 0.0
var base_y := 0.0
var right_arm_pivot: Node3D
var weapon_root: Node3D
var gadget_root: Node3D
var current_equipment: Dictionary = {}
var action_pose_time := 0.0
var animation_state := "idle"
var active_action := ""
var accent_material: StandardMaterial3D
var trim_material: StandardMaterial3D
var dark_material: StandardMaterial3D
var weapon_recoil := 0.0
var active_weapon_id := "arc_tool"
var elimination_active := false

func _ready() -> void:
    base_y = position.y

func build(character_id: String) -> void:
    var saved_equipment := current_equipment.duplicate(true)
    for child in get_children():
        child.queue_free()
    body_parts.clear()
    animated_limbs.clear()
    weapon_root = null
    gadget_root = null
    var palette: Array = PALETTES.get(character_id, PALETTES["kael_vanguard"])
    var primary := _material(palette[0])
    accent_material = _material(palette[1], true)
    dark_material = _material(palette[2])
    trim_material = _material(Color("#d7e5e8"), true)

    _part("Head", SphereMesh.new(), Vector3(0, 1.57, 0), Vector3(0.48, 0.52, 0.46), accent_material)
    _part("Face visor", BoxMesh.new(), Vector3(0, 1.60, -0.205), Vector3(0.34, 0.12, 0.045), trim_material)
    _part("Chest plate", BoxMesh.new(), Vector3(0, 1.02, -0.29), Vector3(0.53, 0.48, 0.13), accent_material)
    _part("Chest core", SphereMesh.new(), Vector3(0, 1.05, -0.37), Vector3(0.13, 0.13, 0.07), trim_material)
    _part("Backpack", BoxMesh.new(), Vector3(0, 1.12, 0.32), Vector3(0.42, 0.56, 0.24), dark_material)
    _part("Left shoulder", SphereMesh.new(), Vector3(-0.43, 1.30, 0), Vector3(0.33, 0.28, 0.34), primary)
    _part("Right shoulder", SphereMesh.new(), Vector3(0.43, 1.30, 0), Vector3(0.33, 0.28, 0.34), primary)
    _make_limb("Left arm", Vector3(-0.48, 1.00, 0), 0.13, 0.67, primary)
    right_arm_pivot = _make_limb("Right arm", Vector3(0.48, 1.00, 0), 0.13, 0.67, primary)
    _make_limb("Left leg", Vector3(-0.19, 0.43, 0), 0.17, 0.78, dark_material)
    _make_limb("Right leg", Vector3(0.19, 0.43, 0), 0.17, 0.78, dark_material)
    _build_energy_tool(primary)
    _part("Left boot", BoxMesh.new(), Vector3(-0.19, 0.10, -0.07), Vector3(0.34, 0.20, 0.48), accent_material)
    _part("Right boot", BoxMesh.new(), Vector3(0.19, 0.10, -0.07), Vector3(0.34, 0.20, 0.48), accent_material)

    # Small silhouette details keep the collection heroes recognizable at mobile scale.
    match character_id:
        "nyra_flux":
            _part("Flux crest", BoxMesh.new(), Vector3(0, 1.98, 0.02), Vector3(0.13, 0.34, 0.18), trim_material)
            _part("Flux left fin", BoxMesh.new(), Vector3(-0.56, 1.28, 0.08), Vector3(0.22, 0.48, 0.16), primary)
            _part("Flux right fin", BoxMesh.new(), Vector3(0.56, 1.28, 0.08), Vector3(0.22, 0.48, 0.16), primary)
            _part("Flux belt core", SphereMesh.new(), Vector3(0, 0.70, -0.30), Vector3(0.18, 0.18, 0.10), trim_material)
        "orion_spark":
            _part("Spark crown", BoxMesh.new(), Vector3(0, 1.94, 0), Vector3(0.48, 0.12, 0.20), trim_material)
            _part("Spark shoulder left", BoxMesh.new(), Vector3(-0.47, 1.38, 0.02), Vector3(0.38, 0.18, 0.38), accent_material)
            _part("Spark shoulder right", BoxMesh.new(), Vector3(0.47, 1.38, 0.02), Vector3(0.38, 0.18, 0.38), accent_material)
            _part("Spark back mantle", BoxMesh.new(), Vector3(0, 0.96, 0.42), Vector3(0.72, 0.82, 0.12), dark_material)
    set_equipment(saved_equipment)

func set_equipment(equipment: Dictionary) -> void:
    current_equipment = equipment.duplicate(true)
    active_weapon_id = str(current_equipment.get("tool", current_equipment.get("equippedWeapon", active_weapon_id)))
    var gadget_id := str(current_equipment.get("gadget", ""))
    if gadget_id == "barrier_pod":
        if is_instance_valid(gadget_root):
            return
        gadget_root = Node3D.new()
        gadget_root.name = "EquippedBarrierPod"
        gadget_root.position = Vector3(-0.34, 1.12, 0.28)
        add_child(gadget_root)
        var shell := MeshInstance3D.new()
        var shell_mesh := BoxMesh.new()
        shell_mesh.size = Vector3(0.28, 0.42, 0.20)
        shell.mesh = shell_mesh
        shell.material_override = _material(Color("#39cfd0"), true)
        gadget_root.add_child(shell)
        var core := MeshInstance3D.new()
        var core_mesh := SphereMesh.new()
        core_mesh.radius = 0.10
        core_mesh.height = 0.20
        core.mesh = core_mesh
        core.position.z = -0.11
        core.material_override = _material(Color("#d7ffff"), true)
        gadget_root.add_child(core)
    elif is_instance_valid(gadget_root):
        gadget_root.queue_free()
        gadget_root = null

func animate(delta: float, horizontal_speed: float, vertical_speed: float = 0.0, action_state: String = "") -> void:
    walk_time += delta * clampf(horizontal_speed, 0.0, 8.0) * 1.5
    if action_pose_time > 0.0:
        action_pose_time = maxf(0.0, action_pose_time - delta)
        if action_pose_time <= 0.0:
            active_action = ""
            if elimination_active:
                visible = false
    var moving := horizontal_speed > 0.15
    animation_state = "jump" if vertical_speed > 0.8 else ("fall" if vertical_speed < -0.8 else ("walk" if moving else "idle"))
    if not action_state.is_empty():
        animation_state = action_state
    elif action_pose_time > 0.0:
        animation_state = active_action
    if elimination_active and action_pose_time > 0.0:
        var collapse := clampf(action_pose_time / 0.65, 0.0, 1.0)
        scale = Vector3.ONE * (0.35 + collapse * 0.65)
    else:
        scale = Vector3.ONE
    position.y = base_y + (sin(walk_time * 2.0) * 0.035 if moving else sin(Time.get_ticks_msec() * 0.002) * 0.012)
    for index in animated_limbs.size():
        var phase := walk_time if index % 2 == 0 else walk_time + PI
        var swing := sin(phase) * (0.48 if moving else 0.025)
        if animation_state == "jump":
            swing = -0.32 if index >= 2 else 0.18
        elif animation_state == "fall":
            swing = 0.22 if index >= 2 else -0.12
        elif animation_state in ["skill", "emote_wave", "emote_salute"]:
            swing = 0.0
        animated_limbs[index].rotation.x = swing
    weapon_recoil = move_toward(weapon_recoil, 0.0, delta * 5.5)
    if is_instance_valid(right_arm_pivot):
        var aim_pose := -0.58 if animation_state in ["idle", "skill", "attack", "reload"] else animated_limbs[1].rotation.x
        if animation_state == "reload":
            aim_pose = -0.12 + sin(Time.get_ticks_msec() * 0.018) * 0.18
        if animation_state == "emote_wave":
            aim_pose = -1.08 + sin(Time.get_ticks_msec() * 0.014) * 0.25
            right_arm_pivot.rotation.z = -0.62
        elif animation_state == "emote_salute":
            aim_pose = -1.20
            right_arm_pivot.rotation.z = 0.52
        else:
            right_arm_pivot.rotation.z = -0.12
        right_arm_pivot.rotation.x = aim_pose
    if animation_state == "hit":
        rotation.z = sin(Time.get_ticks_msec() * 0.035) * 0.08
    else:
        rotation.z = move_toward(rotation.z, 0.0, delta * 0.8)
    if is_instance_valid(weapon_root):
        weapon_root.position = Vector3(0.10, -0.24 + weapon_recoil * 0.025, -0.22 + weapon_recoil * 0.12)
        weapon_root.rotation.x = -weapon_recoil * (0.55 if active_weapon_id == "nova_repeater" else 0.28)

func play_action(action_name: String, duration: float = 0.35) -> void:
    active_action = action_name
    animation_state = action_name
    action_pose_time = maxf(0.0, duration)

func play_emote(emote_id: String) -> void:
    match emote_id:
        "royale_lucky_wave":
            play_action("emote_wave", 1.8)
        "royale_diamond_salute":
            play_action("emote_salute", 1.55)
            _play_diamond_salute_spark()
        _:
            return

func _play_diamond_salute_spark() -> void:
    var ring := MeshInstance3D.new()
    ring.name = "DiamondSaluteSpark"
    var mesh := TorusMesh.new()
    mesh.inner_radius = 0.10
    mesh.outer_radius = 0.18
    ring.mesh = mesh
    ring.position = Vector3(0.0, 2.05, 0.0)
    ring.rotation.x = PI * 0.5
    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#9CCBFF", 0.95)
    material.emission_enabled = true
    material.emission = Color("#79B8FF")
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    ring.material_override = material
    add_child(ring)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(ring, "scale", Vector3.ONE * 3.0, 0.55)
    tween.tween_property(material, "albedo_color:a", 0.0, 0.55)
    tween.chain().tween_callback(ring.queue_free)

func play_weapon_action(weapon_id: String) -> void:
    active_weapon_id = weapon_id if weapon_id in ["arc_tool", "pulse_carbine", "nova_repeater"] else "arc_tool"
    weapon_recoil = 1.0 if active_weapon_id == "nova_repeater" else (0.72 if active_weapon_id == "pulse_carbine" else 0.48)
    play_action("attack", 0.22 if active_weapon_id == "pulse_carbine" else 0.32)

func play_reload_action(weapon_id: String, duration: float = 1.0) -> void:
    active_weapon_id = weapon_id
    play_action("reload", clampf(duration, 0.35, 3.0))

func play_hit_reaction() -> void:
    play_action("hit", 0.28)


func play_mastery_skill_visual(effect_id: String) -> void:
    # Server-provided visual IDs affect cosmetics only; reject unknown variants.
    var accent := Color("#72eaff")
    if effect_id.ends_with("_bright"):
        accent = Color("#8dffcf")
    elif effect_id.ends_with("_radiant"):
        accent = Color("#c69aff")
    elif effect_id.ends_with("_prismatic"):
        accent = Color("#ffe58a")
    elif not effect_id.ends_with("_standard"):
        return
    var ring := MeshInstance3D.new()
    ring.name = "MasterySkillVisual"
    var mesh := TorusMesh.new()
    mesh.inner_radius = 0.52
    mesh.outer_radius = 0.68
    ring.mesh = mesh
    ring.position = Vector3(0.0, 0.88, 0.0)
    ring.rotation.x = PI * 0.5
    ring.scale = Vector3.ONE * 0.45
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(accent, 0.92)
    material.emission_enabled = true
    material.emission = accent
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    ring.material_override = material
    add_child(ring)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(ring, "scale", Vector3.ONE * 1.9, 0.48)
    tween.tween_property(material, "albedo_color:a", 0.0, 0.48)
    tween.chain().tween_callback(ring.queue_free)

func play_shield_break() -> void:
    var ring := MeshInstance3D.new()
    ring.name = "ShieldBreakFlash"
    var mesh := TorusMesh.new()
    mesh.inner_radius = 0.62
    mesh.outer_radius = 0.76
    ring.mesh = mesh
    ring.position = Vector3(0.0, 0.92, 0.0)
    ring.rotation.x = PI * 0.5
    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#72eaff", 0.92)
    material.emission_enabled = true
    material.emission = Color("#72eaff")
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    ring.material_override = material
    add_child(ring)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(ring, "scale", Vector3.ONE * 1.8, 0.28)
    tween.tween_property(material, "albedo_color:a", 0.0, 0.28)
    tween.chain().tween_callback(ring.queue_free)

func play_elimination() -> void:
    if elimination_active:
        return
    elimination_active = true
    visible = true
    play_action("eliminate", 0.65)

func is_elimination_playing() -> bool:
    return elimination_active and action_pose_time > 0.0

func get_muzzle_position() -> Vector3:
    if is_instance_valid(weapon_root):
        return weapon_root.global_position + (-global_transform.basis.z * 0.34)
    return global_position + Vector3.UP * 1.2 + (-global_transform.basis.z * 0.5)

func _build_energy_tool(primary: Material) -> void:
    weapon_root = Node3D.new()
    weapon_root.name = "ArcTool"
    weapon_root.position = Vector3(0.10, -0.24, -0.22)
    if is_instance_valid(right_arm_pivot):
        right_arm_pivot.add_child(weapon_root)
    else:
        add_child(weapon_root)
    var grip := MeshInstance3D.new()
    var grip_mesh := BoxMesh.new()
    grip_mesh.size = Vector3(0.13, 0.30, 0.14)
    grip.mesh = grip_mesh
    grip.material_override = primary
    weapon_root.add_child(grip)
    var emitter := MeshInstance3D.new()
    var emitter_mesh := CylinderMesh.new()
    emitter_mesh.top_radius = 0.055
    emitter_mesh.bottom_radius = 0.09
    emitter_mesh.height = 0.34
    emitter.mesh = emitter_mesh
    emitter.rotation.x = PI * 0.5
    emitter.position.z = -0.20
    var glow := _material(Color("#54e8ff"), true)
    emitter.material_override = glow
    weapon_root.add_child(emitter)

func _make_limb(label: String, at: Vector3, radius: float, height: float, material: Material) -> Node3D:
    var pivot := Node3D.new()
    pivot.name = label + " pivot"
    pivot.position = at
    add_child(pivot)
    var mesh_instance := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = radius
    capsule.height = height
    mesh_instance.mesh = capsule
    mesh_instance.material_override = material
    mesh_instance.position.y = -height * 0.22
    pivot.add_child(mesh_instance)
    animated_limbs.append(pivot)
    body_parts.append(mesh_instance)
    return pivot

func _part(label: String, mesh: PrimitiveMesh, at: Vector3, dimensions: Vector3, material: Material) -> void:
    var instance := MeshInstance3D.new()
    instance.name = label
    if mesh is BoxMesh:
        (mesh as BoxMesh).size = dimensions
    if mesh is SphereMesh:
        (mesh as SphereMesh).radius = 0.5
        (mesh as SphereMesh).height = 1.0
    instance.mesh = mesh
    instance.scale = dimensions if mesh is SphereMesh else Vector3.ONE
    instance.position = at
    instance.material_override = material
    add_child(instance)
    body_parts.append(instance)

func _material(color: Color, glow: bool = false) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    if glow:
        material.emission_enabled = true
        material.emission = color * 0.22
    return material
