extends PanelContainer
## Shared local 3D preview for server-owned Royale emotes.
const HERO_VISUAL_SCRIPT := preload("res://scripts/hero_visual.gd")
const ALLOWED_EMOTES := {
    "royale_lucky_wave": "LUCKY WAVE",
    "royale_diamond_salute": "DIAMOND SALUTE"
}

var preview_hero: Node3D
var detail_label: Label

func _ready() -> void:
    custom_minimum_size = Vector2(420, 150)
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#0B1726")
    style.border_color = Color("#36516D")
    style.set_border_width_all(1)
    style.set_corner_radius_all(10)
    style.content_margin_left = 10
    style.content_margin_right = 10
    style.content_margin_top = 8
    style.content_margin_bottom = 8
    add_theme_stylebox_override("panel", style)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    add_child(row)

    var viewport_container := SubViewportContainer.new()
    viewport_container.custom_minimum_size = Vector2(160, 128)
    viewport_container.stretch = true
    row.add_child(viewport_container)

    var viewport := SubViewport.new()
    viewport.size = Vector2i(320, 256)
    viewport.transparent_bg = false
    viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
    viewport_container.add_child(viewport)

    var world := Node3D.new()
    viewport.add_child(world)
    var camera := Camera3D.new()
    camera.position = Vector3(0.0, 1.15, 4.2)
    camera.look_at(Vector3(0.0, 1.0, 0.0))
    camera.current = true
    world.add_child(camera)

    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-32.0, -25.0, 0.0)
    light.light_energy = 1.2
    light.shadow_enabled = false
    world.add_child(light)

    preview_hero = HERO_VISUAL_SCRIPT.new()
    world.add_child(preview_hero)
    preview_hero.call("build", "kael_vanguard")

    var detail_column := VBoxContainer.new()
    detail_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    detail_column.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_child(detail_column)

    var heading := Label.new()
    heading.text = "EMOTE PREVIEW"
    heading.add_theme_font_size_override("font_size", 16)
    detail_column.add_child(heading)

    detail_label = Label.new()
    detail_label.text = "Choose a server-saved emote to preview."
    detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    detail_column.add_child(detail_label)

func show_emote(character_id: String, emote_id: String, player_name: String) -> bool:
    var clean_character := character_id.strip_edges()
    if clean_character.is_empty() or not clean_character.is_valid_identifier():
        return false
    if not ALLOWED_EMOTES.has(emote_id) or not is_instance_valid(preview_hero):
        return false
    preview_hero.call("build", clean_character)
    preview_hero.rotation = Vector3.ZERO
    preview_hero.visible = true
    preview_hero.call("play_emote", emote_id)
    if is_instance_valid(detail_label):
        detail_label.text = "%s  •  %s\nSERVER-SAVED COSMETIC" % [
            player_name.strip_edges().to_upper(),
            str(ALLOWED_EMOTES[emote_id])
        ]
    return true

func _process(delta: float) -> void:
    if is_instance_valid(preview_hero) and is_visible_in_tree():
        preview_hero.call("animate", delta, 0.0)
