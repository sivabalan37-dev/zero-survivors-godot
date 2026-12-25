extends Control
## Player profile populated exclusively from authenticated server statistics.
var backend: Node
var username_label: Label
var mastery_title_label: Label
var mastery_badge_label: Label
var character_label: Label
var pet_label: Label
var mastery_cosmetics_label: Label
var stats_label: Label
var status_label: Label
var refresh_button: Button

const CHARACTER_NAMES := {
    "kael_vanguard": "Kael Vanguard",
    "nyra_flux": "Nyra Flux",
    "orion_spark": "Orion Spark"
}
const PET_NAMES := {
    "emberling": "Emberling",
    "holo_fox": "Holo Fox",
    "skyfinch": "Skyfinch"
}

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_ui()
    if is_instance_valid(backend):
        backend.player_profile_received.connect(_on_profile_received)
        backend.request_failed.connect(_on_request_failed)

func _build_ui() -> void:
    var shade := ColorRect.new()
    shade.color = Color(0.006, 0.014, 0.028, 0.95)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-500, -300)
    panel.size = Vector2(1000, 600)
    add_child(panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 14)
    panel.add_child(column)

    var header := HBoxContainer.new()
    column.add_child(header)
    var title := Label.new()
    title.text = "SURVIVOR PROFILE"
    title.add_theme_font_size_override("font_size", 27)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    refresh_button = Button.new()
    refresh_button.text = "REFRESH"
    refresh_button.pressed.connect(refresh_profile)
    header.add_child(refresh_button)
    var close := Button.new()
    close.text = "CLOSE"
    close.pressed.connect(func(): visible = false)
    header.add_child(close)

    var hero_card := PanelContainer.new()
    column.add_child(hero_card)
    var hero_column := VBoxContainer.new()
    hero_card.add_child(hero_column)
    username_label = Label.new()
    username_label.text = "PLAYER"
    username_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    username_label.add_theme_font_size_override("font_size", 32)
    hero_column.add_child(username_label)
    mastery_title_label = Label.new()
    mastery_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mastery_title_label.add_theme_font_size_override("font_size", 14)
    mastery_title_label.add_theme_color_override("font_color", Color("#FFD166"))
    mastery_title_label.visible = false
    hero_column.add_child(mastery_title_label)
    mastery_badge_label = Label.new()
    mastery_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mastery_badge_label.add_theme_font_size_override("font_size", 11)
    mastery_badge_label.add_theme_color_override("font_color", Color("#B8D8FF"))
    mastery_badge_label.visible = false
    hero_column.add_child(mastery_badge_label)
    var level_note := Label.new()
    level_note.text = "PLAYER LEVEL • PROGRESSION SYSTEM COMING SOON"
    level_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    level_note.add_theme_font_size_override("font_size", 12)
    hero_column.add_child(level_note)

    var stats_title := Label.new()
    stats_title.text = "CAREER STATISTICS"
    stats_title.add_theme_font_size_override("font_size", 17)
    column.add_child(stats_title)

    var grid := GridContainer.new()
    grid.columns = 3
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_theme_constant_override("h_separation", 14)
    grid.add_theme_constant_override("v_separation", 12)
    column.add_child(grid)
    stats_label = Label.new()
    stats_label.text = "Matches: —\nVictories: —\nEliminations: —\nDamage: —\nBest place: —"
    stats_label.add_theme_font_size_override("font_size", 18)
    stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_child(stats_label)

    var loadout_title := Label.new()
    loadout_title.text = "EQUIPPED LOADOUT"
    loadout_title.add_theme_font_size_override("font_size", 17)
    column.add_child(loadout_title)
    character_label = Label.new()
    character_label.text = "CHARACTER • Loading…"
    column.add_child(character_label)
    pet_label = Label.new()
    pet_label.text = "PET • Loading…"
    column.add_child(pet_label)
    mastery_cosmetics_label = Label.new()
    mastery_cosmetics_label.text = "MASTERY COSMETICS • Loading…"
    mastery_cosmetics_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    mastery_cosmetics_label.add_theme_color_override("font_color", Color("#FFD166"))
    column.add_child(mastery_cosmetics_label)

    status_label = Label.new()
    status_label.text = "Sign in to load your server profile."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(status_label)

func refresh_profile() -> void:
    if not is_instance_valid(backend):
        status_label.text = "Game server is unavailable."
        return
    refresh_button.disabled = true
    status_label.text = "Loading your verified profile…"
    backend.get_player_profile()

func _on_profile_received(profile: Dictionary) -> void:
    refresh_button.disabled = false
    var stats: Dictionary = profile.get("stats", {}) if profile.get("stats", {}) is Dictionary else {}
    var equipped: Dictionary = profile.get("equipped", {}) if profile.get("equipped", {}) is Dictionary else {}
    username_label.text = str(profile.get("username", "PLAYER")).to_upper()
    stats_label.text = "MATCHES PLAYED     %d\nVICTORIES                 %d\nELIMINATIONS           %d\nTOTAL DAMAGE         %d\nBEST PLACEMENT      %s" % [
        int(stats.get("matchesPlayed", 0)),
        int(stats.get("victories", 0)),
        int(stats.get("totalKills", 0)),
        int(stats.get("totalDamage", 0)),
        ("#%d" % int(stats.get("bestPlacement", 0))) if int(stats.get("bestPlacement", 0)) > 0 else "—"
    ]
    var character_id := str(equipped.get("characterId", "kael_vanguard"))
    var pet_id := str(equipped.get("petId", ""))
    character_label.text = "CHARACTER  •  " + str(CHARACTER_NAMES.get(character_id, "Kael Vanguard"))
    pet_label.text = "PET  •  " + (str(PET_NAMES.get(pet_id, "Unequipped")) if not pet_id.is_empty() else "Unequipped")
    var cosmetic_labels := {
        "profile_frame": "Profile Frame",
        "profile_title": "Profile Title",
        "profile_badge": "Mastery Badge",
        "skill_aura": "Skill Aura"
    }
    var equipped_cosmetics: Variant = profile.get("equippedMasteryCosmetics", [])
    var cosmetic_lines: Array[String] = []
    if equipped_cosmetics is Array:
        for cosmetic in equipped_cosmetics:
            if cosmetic is Dictionary:
                var slot := str(cosmetic.get("slot", ""))
                var reward_id := str(cosmetic.get("rewardId", ""))
                if not reward_id.is_empty():
                    cosmetic_lines.append("%s: %s" % [
                        str(cosmetic_labels.get(slot, slot.capitalize())),
                        reward_id.replace("mastery_", "LV ").replace("_", " ").to_upper()
                    ])
    mastery_cosmetics_label.text = "MASTERY COSMETICS  •  " + ("\n".join(cosmetic_lines) if not cosmetic_lines.is_empty() else "None equipped")
    _apply_profile_mastery_identity(equipped_cosmetics, hero_card)
    status_label.text = "Statistics and equipped cosmetics from your server account."


func _apply_profile_mastery_identity(cosmetics: Variant, hero_card: PanelContainer) -> void:
    var title_level := 0
    var badge_level := 0
    var frame_level := 0
    if cosmetics is Array:
        for cosmetic in cosmetics:
            if not cosmetic is Dictionary:
                continue
            var slot := str(cosmetic.get("slot", ""))
            var reward_id := str(cosmetic.get("rewardId", ""))
            var parts := reward_id.split("_")
            if parts.size() < 3 or parts[0] != "mastery":
                continue
            var level := int(parts[1])
            match slot:
                "profile_title":
                    title_level = level
                "profile_badge":
                    badge_level = level
                "profile_frame":
                    frame_level = level
    mastery_title_label.visible = title_level > 0
    mastery_title_label.text = "MASTERY TITLE  •  LEVEL %d" % title_level if title_level > 0 else ""
    mastery_badge_label.visible = badge_level > 0
    mastery_badge_label.text = "✦ MASTERY BADGE  •  M%d" % badge_level if badge_level > 0 else ""
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#102235")
    style.border_color = Color("#FFD166") if frame_level >= 40 else (Color("#B58BFF") if frame_level >= 20 else Color("#38516A"))
    style.set_border_width_all(3 if frame_level > 0 else 1)
    style.set_corner_radius_all(10)
    hero_card.add_theme_stylebox_override("panel", style)

func _on_request_failed(action: String, message: String) -> void:
    if action == "player_profile":
        refresh_button.disabled = false
        status_label.text = message
