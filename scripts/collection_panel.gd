extends Control
## Landscape lobby collection: server-authoritative character and cosmetic pet ownership.
signal loadout_visual_updated(character_id: String, pet_id: String)
const HERO_PORTRAIT_SCRIPT := preload("res://scripts/hero_portrait.gd")
const HERO_VISUAL_SCRIPT := preload("res://scripts/hero_visual.gd")
const PET_VISUAL_SCRIPT := preload("res://scripts/pet_companion_visual.gd")

var backend: Node
var balance_label: Label
var status_label: Label
var assets_list: VBoxContainer
var category := "character"
var ownership_filter := "all"
var catalog_assets: Array = []
var filter_buttons: Array[Button] = []
var gallery_summary: Label
var equipped_label: Label
var wallet_label: Label
var pending_asset_id := ""
var action_buttons: Array[Button] = []
var preview_viewport: SubViewport
var preview_hero: Node3D
var preview_pet: Node3D
var preview_name_label: Label
var detail_label: Label
var mastery_label: Label
var mastery_bar: ProgressBar
var mastery_rewards_label: VBoxContainer
var mastery_title_preview_label: Label
var mastery_title_card: PanelContainer
var mastery_title_card_badge: Label
var mastery_claimed_local: Dictionary = {}
var mastery_claim_history: Array = []
var equipped_mastery_cosmetics: Dictionary = {}
var claimed_gifts_list: VBoxContainer
var pending_mastery_level := 0
var compare_character_ids: Array[String] = []
var equipped_pet_id := ""
var equipped_character_id := "kael_vanguard"
var previewing_asset_id := "kael_vanguard"
var unlock_notice: PanelContainer
var collection_refresh_button: Button
var collection_refresh_pending := false
var mastery_equip_sync_pending := false
var mastery_claim_sync_pending := false
var pending_mastery_claim_key := ""

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_ui()
    set_process(true)
    if is_instance_valid(backend):
        backend.collection_received.connect(_on_collection_received)
        backend.currency_wallet_received.connect(_on_wallet_received)
        backend.collection_purchase_completed.connect(_on_purchase_completed)
        backend.collection_equip_completed.connect(_on_equip_completed)
        backend.mastery_reward_claim_completed.connect(_on_mastery_reward_claim_completed)
        backend.mastery_cosmetic_equip_completed.connect(_on_mastery_cosmetic_equip_completed)
        backend.request_failed.connect(_on_request_failed)

func _build_ui() -> void:
    var shade := ColorRect.new()
    shade.color = Color(0.008, 0.018, 0.032, 0.90)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    panel.offset_left = 18
    panel.offset_right = -18
    panel.offset_top = 14
    panel.offset_bottom = -14
    add_child(panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    panel.add_child(column)

    var header := HBoxContainer.new()
    column.add_child(header)
    var title := Label.new()
    title.text = "ZERO SURVIVORS  •  COLLECTION"
    title.add_theme_font_size_override("font_size", 25)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    var close := Button.new()
    close.text = "CLOSE"
    close.pressed.connect(func(): visible = false)
    header.add_child(close)

    balance_label = Label.new()
    balance_label.text = "YOUR EQUIPPED LOADOUT"
    balance_label.add_theme_font_size_override("font_size", 18)
    column.add_child(balance_label)
    wallet_label = Label.new()
    wallet_label.text = "GOLD COINS  —"
    column.add_child(wallet_label)

    var preview_row := HBoxContainer.new()
    preview_row.add_theme_constant_override("separation", 16)
    preview_row.custom_minimum_size.y = 174
    column.add_child(preview_row)
    var preview_container := SubViewportContainer.new()
    preview_container.custom_minimum_size = Vector2(190, 168)
    preview_container.stretch = true
    preview_row.add_child(preview_container)
    preview_viewport = SubViewport.new()
    preview_viewport.size = Vector2i(320, 280)
    preview_viewport.transparent_bg = false
    preview_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
    preview_container.add_child(preview_viewport)
    var preview_world := Node3D.new()
    preview_world.name = "CollectionPreviewWorld"
    preview_viewport.add_child(preview_world)
    var preview_camera := Camera3D.new()
    preview_camera.position = Vector3(0.0, 1.12, 4.4)
    preview_camera.look_at(Vector3(0.0, 1.0, 0.0))
    preview_camera.current = true
    preview_world.add_child(preview_camera)
    var preview_light := DirectionalLight3D.new()
    preview_light.rotation_degrees = Vector3(-32.0, -25.0, 0.0)
    preview_light.light_energy = 1.25
    preview_light.shadow_enabled = false
    preview_world.add_child(preview_light)
    var fill_light := OmniLight3D.new()
    fill_light.position = Vector3(2.0, 1.5, 2.0)
    fill_light.light_energy = 0.45
    fill_light.omni_range = 6.0
    preview_world.add_child(fill_light)
    preview_hero = HERO_VISUAL_SCRIPT.new()
    preview_hero.name = "CollectionHeroPreview"
    preview_world.add_child(preview_hero)
    preview_hero.call("build", "kael_vanguard")
    preview_pet = PET_VISUAL_SCRIPT.new()
    preview_pet.name = "CollectionPetPreview"
    preview_world.add_child(preview_pet)
    preview_pet.set("base_offset", Vector3(0.0, 0.38, 0.15))
    preview_pet.call("build", "")
    preview_pet.visible = false
    var preview_details := VBoxContainer.new()
    preview_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    preview_details.alignment = BoxContainer.ALIGNMENT_CENTER
    preview_row.add_child(preview_details)
    preview_name_label = Label.new()
    preview_name_label.text = "KAEL VANGUARD  •  3D PREVIEW"
    preview_name_label.add_theme_font_size_override("font_size", 19)
    preview_details.add_child(preview_name_label)
    var preview_hint := Label.new()
    preview_hint.text = "Choose PREVIEW on any character card to inspect its original 3D model."
    preview_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    preview_details.add_child(preview_hint)
    detail_label = Label.new()
    detail_label.text = "Select a character or pet to view its details."
    detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    detail_label.add_theme_font_size_override("font_size", 14)
    preview_details.add_child(detail_label)
    mastery_label = Label.new()
    mastery_label.text = "ABILITY MASTERY  •  SERVER DATA NOT AVAILABLE"
    mastery_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    preview_details.add_child(mastery_label)
    mastery_bar = ProgressBar.new()
    mastery_bar.min_value = 0
    mastery_bar.max_value = 100
    mastery_bar.value = 0
    mastery_bar.show_percentage = false
    mastery_bar.custom_minimum_size.y = 8
    mastery_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    preview_details.add_child(mastery_bar)
    mastery_rewards_label = VBoxContainer.new()
    mastery_rewards_label.add_theme_constant_override("separation", 4)
    preview_details.add_child(mastery_rewards_label)
    mastery_title_preview_label = Label.new()
    mastery_title_preview_label.text = "TITLE PREVIEW  •  NO TITLE SELECTED"
    mastery_title_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    mastery_title_preview_label.add_theme_color_override("font_color", Color("#FFD166"))
    preview_details.add_child(mastery_title_preview_label)

    mastery_title_card = PanelContainer.new()
    mastery_title_card.custom_minimum_size = Vector2(0, 62)
    var title_card_style := StyleBoxFlat.new()
    title_card_style.bg_color = Color("#111A24")
    title_card_style.border_color = Color("#80652E")
    title_card_style.set_border_width_all(1)
    title_card_style.set_corner_radius_all(10)
    title_card_style.content_margin_left = 12
    title_card_style.content_margin_right = 12
    title_card_style.content_margin_top = 7
    title_card_style.content_margin_bottom = 7
    mastery_title_card.add_theme_stylebox_override("panel", title_card_style)
    preview_details.add_child(mastery_title_card)
    var title_card_content := VBoxContainer.new()
    title_card_content.add_theme_constant_override("separation", 2)
    mastery_title_card.add_child(title_card_content)
    var title_card_player := Label.new()
    title_card_player.text = "SURVIVOR  •  PLAYER CARD PREVIEW"
    title_card_player.add_theme_font_size_override("font_size", 11)
    title_card_player.add_theme_color_override("font_color", Color("#AAB4C0"))
    title_card_content.add_child(title_card_player)
    mastery_title_card_badge = Label.new()
    mastery_title_card_badge.text = "NO MASTERY TITLE SELECTED"
    mastery_title_card_badge.add_theme_font_size_override("font_size", 15)
    mastery_title_card_badge.add_theme_color_override("font_color", Color("#FFD166"))
    title_card_content.add_child(mastery_title_card_badge)

    var tabs := HBoxContainer.new()
    column.add_child(tabs)
    var characters := Button.new()
    characters.text = "CHARACTERS"
    characters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    characters.pressed.connect(func():
        category = "character"
        _render_assets(catalog_assets)
    )
    tabs.add_child(characters)
    var pets := Button.new()
    pets.text = "PETS"
    pets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    pets.pressed.connect(func():
        category = "pet"
        _set_preview_pet(equipped_pet_id)
        _render_assets(catalog_assets)
    )
    tabs.add_child(pets)
    collection_refresh_button = Button.new()
    collection_refresh_button.text = "↻  REFRESH"
    collection_refresh_button.tooltip_text = "Reload saved loadout and equipped mastery cosmetics from the server"
    collection_refresh_button.pressed.connect(refresh_collection)
    tabs.add_child(collection_refresh_button)

    var filter_row := HBoxContainer.new()
    filter_row.add_theme_constant_override("separation", 8)
    column.add_child(filter_row)
    filter_buttons.clear()
    for filter_data in [
        {"id": "all", "label": "ALL"},
        {"id": "owned", "label": "OWNED"},
        {"id": "locked", "label": "LOCKED"}
    ]:
        var filter_button := Button.new()
        filter_button.name = str(filter_data.id)
        filter_button.text = str(filter_data.label)
        filter_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        filter_button.pressed.connect(_set_ownership_filter.bind(str(filter_data.id)))
        filter_row.add_child(filter_button)
        filter_buttons.append(filter_button)
    gallery_summary = Label.new()
    gallery_summary.text = "YOUR COLLECTION"
    column.add_child(gallery_summary)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(scroll)
    assets_list = VBoxContainer.new()
    assets_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(assets_list)

    var gifts_panel := PanelContainer.new()
    gifts_panel.custom_minimum_size.y = 86
    column.add_child(gifts_panel)
    var gifts_column := VBoxContainer.new()
    gifts_column.add_theme_constant_override("separation", 5)
    gifts_panel.add_child(gifts_column)
    var gifts_heading := Label.new()
    gifts_heading.text = "MY MASTERY GIFTS"
    gifts_heading.add_theme_font_size_override("font_size", 17)
    gifts_column.add_child(gifts_heading)
    var gifts_hint := Label.new()
    gifts_hint.text = "Your server-saved milestone claim history"
    gifts_hint.add_theme_font_size_override("font_size", 11)
    gifts_column.add_child(gifts_hint)
    claimed_gifts_list = VBoxContainer.new()
    claimed_gifts_list.add_theme_constant_override("separation", 3)
    gifts_column.add_child(claimed_gifts_list)
    _render_claimed_gifts()

    status_label = Label.new()
    status_label.text = "Sign in, then refresh to load your collection."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(status_label)

func refresh_collection() -> void:
    if not is_instance_valid(backend):
        status_label.text = "Game server is unavailable."
        return
    if collection_refresh_pending:
        return
    collection_refresh_pending = true
    if is_instance_valid(collection_refresh_button):
        collection_refresh_button.disabled = true
        collection_refresh_button.text = "SYNCING…"
    status_label.text = "Syncing your saved loadout and mastery titles from the server…"
    backend.get_collection()

func _on_collection_received(collection: Dictionary) -> void:
    collection_refresh_pending = false
    if is_instance_valid(collection_refresh_button):
        collection_refresh_button.disabled = false
        collection_refresh_button.text = "↻  REFRESH"
    var equipped: Dictionary = collection.get("equipped", {}) if collection.get("equipped", {}) is Dictionary else {}
    var equipped_character := str(equipped.get("characterId", "kael_vanguard"))
    var equipped_pet := str(equipped.get("petId", ""))
    loadout_visual_updated.emit(equipped_character, equipped_pet)
    _set_preview_character(equipped_character)
    equipped_pet_id = equipped_pet
    equipped_character_id = equipped_character
    balance_label.text = "EQUIPPED  •  %s  |  PET  •  %s" % [
        str(equipped.get("characterId", "kael_vanguard")).replace("_", " ").capitalize(),
        str(equipped.get("petId", "None")).replace("_", " ").capitalize()
    ]
    catalog_assets = collection.get("assets", []) if collection.get("assets", []) is Array else []
    mastery_claimed_local.clear()
    mastery_claim_history.clear()
    equipped_mastery_cosmetics.clear()
    var equipped_gifts: Variant = collection.get("equippedMasteryCosmetics", [])
    if equipped_gifts is Array:
        for equipped_reward in equipped_gifts:
            if equipped_reward is Dictionary:
                equipped_mastery_cosmetics[str(equipped_reward.get("slot", ""))] = str(equipped_reward.get("rewardId", ""))
    var saved_title_id := str(equipped_mastery_cosmetics.get("profile_title", ""))
    if not saved_title_id.is_empty():
        _preview_mastery_title(saved_title_id)
    else:
        mastery_title_preview_label.text = "TITLE PREVIEW  •  NO TITLE EQUIPPED"
        if is_instance_valid(mastery_title_card_badge):
            mastery_title_card_badge.text = "NO MASTERY TITLE EQUIPPED"
    var claimed_rewards: Variant = collection.get("masteryClaimedRewards", [])
    if claimed_rewards is Array:
        mastery_claim_history = claimed_rewards.duplicate(true)
        for reward in mastery_claim_history:
            if reward is Dictionary:
                var reward_character := str(reward.get("characterId", ""))
                var reward_level := int(reward.get("milestoneLevel", 0))
                if not reward_character.is_empty() and reward_level >= 5:
                    mastery_claimed_local[reward_character + ":" + str(reward_level)] = true
    _render_claimed_gifts()
    _render_assets(catalog_assets)
    var refreshed_at := Time.get_time_string_from_system()
    if mastery_claim_sync_pending:
        var claim_confirmed := mastery_claimed_local.has(pending_mastery_claim_key)
        if claim_confirmed:
            status_label.text = "Mastery gift claim confirmed in your account  •  DEVICE TIME %s" % refreshed_at
        else:
            status_label.text = "Collection refreshed, but the claimed gift is not visible yet. Press REFRESH to check again."
        mastery_claim_sync_pending = false
        pending_mastery_claim_key = ""
        _update_mastery_rewards(_selected_character_mastery_level())
    elif mastery_equip_sync_pending:
        status_label.text = "Mastery cosmetic confirmed in your account  •  DEVICE TIME %s" % refreshed_at
        mastery_equip_sync_pending = false
    else:
        status_label.text = "Collection synced with your game account  •  DEVICE TIME %s" % refreshed_at
    if is_instance_valid(backend):
        backend.get_currency_wallet()

func _render_claimed_gifts() -> void:
    if not is_instance_valid(claimed_gifts_list):
        return
    for child in claimed_gifts_list.get_children():
        child.queue_free()
    if mastery_claim_history.is_empty():
        var empty := Label.new()
        empty.text = "No mastery gifts claimed yet. Reach a milestone and press CLAIM."
        empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        claimed_gifts_list.add_child(empty)
        return
    var sorted_history := mastery_claim_history.duplicate(true)
    sorted_history.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if str(a.get("characterId", "")) == str(b.get("characterId", "")):
            return int(a.get("milestoneLevel", 0)) < int(b.get("milestoneLevel", 0))
        return str(a.get("characterId", "")) < str(b.get("characterId", ""))
    )
    for reward in sorted_history:
        if not reward is Dictionary:
            continue
        var level := int(reward.get("milestoneLevel", 0))
        var character := str(reward.get("characterId", "UNKNOWN")).replace("_", " ").to_upper()
        var reward_name := "MASTERY PROFILE BADGE"
        if level == 5:
            reward_name = "BRIGHT SKILL AURA"
        elif level == 10:
            reward_name = "RADIANT SKILL AURA"
        elif level == 15:
            reward_name = "PRISMATIC SKILL AURA"
        elif level % 20 == 0:
            reward_name = "SPECIAL PROFILE FRAME"
        elif level % 10 == 0:
            reward_name = "RARE PROFILE TITLE"
        var row := HBoxContainer.new()
        claimed_gifts_list.add_child(row)
        var item := Label.new()
        item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        item.text = "✓  %s  •  LV %d  •  %s" % [reward_name, level, character]
        item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        item.add_theme_color_override("font_color", Color("#FFD166"))
        row.add_child(item)
        var reward_id := str(reward.get("rewardId", ""))
        var reward_type := ""
        if level == 5:
            reward_type = "skill_aura_bright"
        elif level == 10:
            reward_type = "skill_aura_radiant"
        elif level == 15:
            reward_type = "skill_aura_prismatic"
        elif level % 20 == 0:
            reward_type = "profile_frame"
        elif level % 10 == 0:
            reward_type = "profile_title"
        else:
            reward_type = "profile_badge"
        var slot := "skill_aura" if reward_type.begins_with("skill_aura_") else reward_type
        if slot == "profile_title" and equipped_mastery_cosmetics.get(slot, "") == reward_id:
            var equipped_style := StyleBoxFlat.new()
            equipped_style.bg_color = Color("#171A20")
            equipped_style.border_color = Color("#FFD166")
            equipped_style.set_border_width_all(2)
            equipped_style.set_corner_radius_all(8)
            equipped_style.content_margin_left = 6
            equipped_style.content_margin_right = 6
            equipped_style.content_margin_top = 4
            equipped_style.content_margin_bottom = 4
            row.add_theme_stylebox_override("panel", equipped_style)
            item.add_theme_color_override("font_color", Color("#FFE6A3"))
            item.text = "★  EQUIPPED  •  %s  •  LV %d  •  %s" % [reward_name, level, character]
        if reward_type == "profile_title":
            var preview_title := Button.new()
            preview_title.text = "PREVIEW TITLE"
            preview_title.custom_minimum_size = Vector2(120, 32)
            preview_title.pressed.connect(_preview_mastery_title.bind(reward_id))
            row.add_child(preview_title)
        var equip := Button.new()
        equip.custom_minimum_size = Vector2(96, 32)
        if equipped_mastery_cosmetics.get(slot, "") == reward_id:
            equip.text = "EQUIPPED"
            equip.disabled = true
        else:
            equip.text = "EQUIP"
            equip.pressed.connect(_equip_mastery_gift.bind(reward_id))
        row.add_child(equip)

func _set_ownership_filter(filter_id: String) -> void:
    if filter_id not in ["all", "owned", "locked"]:
        return
    ownership_filter = filter_id
    _render_assets(catalog_assets)

func _render_assets(assets: Array) -> void:
    for child in assets_list.get_children():
        child.queue_free()
    action_buttons.clear()
    var total := 0
    var owned_count := 0
    var locked_count := 0
    var visible_count := 0
    for value in assets:
        if not value is Dictionary or str(value.get("type", "")) != category:
            continue
        var asset: Dictionary = value
        var asset_id := str(asset.get("id", ""))
        if not _valid_id(asset_id):
            continue
        total += 1
        var owned := bool(asset.get("owned", false))
        if owned:
            owned_count += 1
        else:
            locked_count += 1
    for button in filter_buttons:
        if is_instance_valid(button):
            button.disabled = button.name == ownership_filter
    if is_instance_valid(gallery_summary):
        gallery_summary.text = "%s  •  %d OWNED  •  %d LOCKED" % [
            category.to_upper() + " GALLERY", owned_count, locked_count
        ]
    for value in assets:
        if not value is Dictionary or str(value.get("type", "")) != category:
            continue
        var asset: Dictionary = value
        var asset_id := str(asset.get("id", ""))
        if not _valid_id(asset_id):
            continue
        var owned := bool(asset.get("owned", false))
        if ownership_filter == "owned" and not owned:
            continue
        if ownership_filter == "locked" and owned:
            continue
        visible_count += 1
        var price := int(asset.get("price", 0))
        var rarity := str(asset.get("rarity", "common")).to_lower()
        var rarity_color := _rarity_color(rarity)
        var row := PanelContainer.new()
        row.custom_minimum_size.y = 126
        var card_style := StyleBoxFlat.new()
        card_style.bg_color = Color(0.025, 0.045, 0.075, 0.96)
        card_style.border_color = rarity_color
        card_style.set_border_width_all(2)
        card_style.set_corner_radius_all(10)
        card_style.content_margin_left = 10
        card_style.content_margin_right = 10
        card_style.content_margin_top = 7
        card_style.content_margin_bottom = 7
        row.add_theme_stylebox_override("panel", card_style)
        assets_list.add_child(row)
        var line := HBoxContainer.new()
        line.add_theme_constant_override("separation", 14)
        row.add_child(line)
        var portrait := HERO_PORTRAIT_SCRIPT.new()
        portrait.custom_minimum_size = Vector2(104, 112)
        portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        portrait.set_character(asset_id)
        line.add_child(portrait)
        var details := VBoxContainer.new()
        details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        line.add_child(details)
        var is_equipped := asset_id == (equipped_character_id if category == "character" else equipped_pet_id)
        var is_previewing := asset_id == previewing_asset_id
        var name := Label.new()
        name.text = "%s  •  %s" % [str(asset.get("name", asset_id)), rarity.to_upper()]
        name.add_theme_font_size_override("font_size", 18)
        name.add_theme_color_override("font_color", rarity_color)
        details.add_child(name)
        var description := Label.new()
        var state_text := "EQUIPPED" if is_equipped else ("OWNED" if owned else ("%s GOLD COINS" % _format_amount(price)))
        if is_previewing:
            state_text += "  •  PREVIEWING"
        description.text = "%s  •  %s" % [
            str(asset.get("description", "")),
            state_text
        ]
        description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        details.add_child(description)
        if category == "character":
            var compare_action := Button.new()
            compare_action.text = "SELECTED FOR COMPARE" if asset_id in compare_character_ids else "COMPARE"
            compare_action.custom_minimum_size = Vector2(150, 38)
            compare_action.pressed.connect(_select_compare_character.bind(asset_id))
            details.add_child(compare_action)
        var action := Button.new()
        action.custom_minimum_size = Vector2(150, 48)
        if is_equipped:
            action.text = "EQUIPPED"
            action.disabled = true
        elif owned:
            action.text = "EQUIP"
            action.pressed.connect(_equip.bind(asset_id))
        else:
            action.text = "UNLOCK"
            action.pressed.connect(_purchase.bind(asset_id))
        line.add_child(action)
        action_buttons.append(action)
        var preview_action := Button.new()
        preview_action.text = "VIEWING" if is_previewing else "PREVIEW"
        preview_action.custom_minimum_size = Vector2(118, 48)
        preview_action.disabled = is_previewing
        if category == "character":
            preview_action.pressed.connect(_set_preview_character.bind(asset_id))
        else:
            preview_action.pressed.connect(_set_preview_pet.bind(asset_id))
        line.add_child(preview_action)
    if visible_count == 0:
        var empty := Label.new()
        if total == 0:
            empty.text = "No %s are configured yet." % ("characters" if category == "character" else "pets")
        else:
            empty.text = "No %s %s items yet." % [
                ownership_filter,
                "character" if category == "character" else "pet"
            ]
        assets_list.add_child(empty)

func _process(delta: float) -> void:
    if not visible:
        return
    if is_instance_valid(preview_hero) and preview_hero.visible:
        preview_hero.rotate_y(delta * 0.42)
        preview_hero.call("animate", delta, 0.0)
    if is_instance_valid(preview_pet) and preview_pet.visible:
        preview_pet.rotate_y(delta * 0.30)

func _set_preview_character(character_id: String) -> void:
    if not is_instance_valid(preview_hero):
        return
    preview_hero.call("build", character_id)
    previewing_asset_id = character_id
    preview_hero.visible = true
    preview_hero.rotation = Vector3.ZERO
    if is_instance_valid(preview_pet):
        preview_pet.visible = false
    if is_instance_valid(preview_name_label):
        preview_name_label.text = "%s  •  3D CHARACTER PREVIEW" % character_id.replace("_", " ").to_upper()
    _update_asset_details(character_id)

func _set_preview_pet(pet_id: String) -> void:
    if not is_instance_valid(preview_pet):
        return
    preview_pet.set("base_offset", Vector3(0.0, 0.38, 0.15))
    preview_pet.call("build", pet_id)
    previewing_asset_id = pet_id
    preview_pet.visible = not pet_id.is_empty()
    preview_pet.rotation = Vector3.ZERO
    if is_instance_valid(preview_hero):
        preview_hero.visible = false
    if is_instance_valid(preview_name_label):
        preview_name_label.text = ("%s  •  3D PET PREVIEW" % pet_id.replace("_", " ").to_upper()) if not pet_id.is_empty() else "NO PET EQUIPPED  •  3D PREVIEW"
    _update_asset_details(pet_id)

func _select_compare_character(asset_id: String) -> void:
    if asset_id in compare_character_ids:
        compare_character_ids.erase(asset_id)
        _update_asset_details(previewing_asset_id)
        _render_assets(catalog_assets)
        return
    if compare_character_ids.size() >= 2:
        compare_character_ids.clear()
    compare_character_ids.append(asset_id)
    if compare_character_ids.size() == 2:
        _show_character_comparison()
    else:
        detail_label.text = "COMPARE MODE  •  First character selected. Choose a second character."
    _render_assets(catalog_assets)

func _show_character_comparison() -> void:
    if not is_instance_valid(detail_label) or compare_character_ids.size() != 2:
        return
    var first: Dictionary = {}
    var second: Dictionary = {}
    for value in catalog_assets:
        if not value is Dictionary:
            continue
        var item_id := str(value.get("id", ""))
        if item_id == compare_character_ids[0]:
            first = value
        elif item_id == compare_character_ids[1]:
            second = value
    if first.is_empty() or second.is_empty():
        detail_label.text = "Comparison data is unavailable. Refresh your collection."
        return
    var lines: Array[String] = ["CHARACTER COMPARISON"]
    for stat_key in ["health", "speed", "defense", "skillCooldown"]:
        var first_has := first.has(stat_key)
        var second_has := second.has(stat_key)
        if first_has or second_has:
            var first_value := str(first.get(stat_key, "—"))
            var second_value := str(second.get(stat_key, "—"))
            lines.append("%s  •  %s: %s  |  %s: %s" % [
                str(stat_key).to_upper(),
                str(first.get("name", compare_character_ids[0])),
                first_value,
                str(second.get("name", compare_character_ids[1])),
                second_value
            ])
    lines.append("RARITY  •  %s: %s  |  %s: %s" % [
        str(first.get("name", compare_character_ids[0])),
        str(first.get("rarity", "common")).to_upper(),
        str(second.get("name", compare_character_ids[1])),
        str(second.get("rarity", "common")).to_upper()
    ])
    var first_ability := str(first.get("abilityName", first.get("ability", first.get("skill", "Not configured"))))
    var second_ability := str(second.get("abilityName", second.get("ability", second.get("skill", "Not configured"))))
    lines.append("ABILITY  •  %s: %s  |  %s: %s" % [
        str(first.get("name", compare_character_ids[0])),
        first_ability,
        str(second.get("name", compare_character_ids[1])),
        second_ability
    ])
    if lines.size() == 2:
        lines.append("No numeric stats are configured for these characters yet.")
    detail_label.text = "\n".join(PackedStringArray(lines))

func _update_asset_details(asset_id: String) -> void:
    if not is_instance_valid(detail_label):
        return
    if is_instance_valid(mastery_label):
        mastery_label.text = "ABILITY MASTERY  •  SERVER DATA NOT AVAILABLE"
    if is_instance_valid(mastery_bar):
        mastery_bar.value = 0
    if is_instance_valid(mastery_rewards_label):
        mastery_rewards_label.text = "MASTERY REWARDS  •  SELECT A CHARACTER"
    if asset_id.is_empty():
        detail_label.text = "No pet equipped."
        return
    for value in catalog_assets:
        if not value is Dictionary or str(value.get("id", "")) != asset_id:
            continue
        var asset: Dictionary = value
        var rarity := str(asset.get("rarity", "common")).to_upper()
        var lines: Array[String] = ["RARITY  •  " + rarity]
        var role := str(asset.get("role", asset.get("class", ""))).strip_edges()
        var ability := str(asset.get("abilityName", asset.get("ability", asset.get("skill", "")))).strip_edges()
        var ability_description := str(asset.get("abilityDescription", asset.get("skillDescription", ""))).strip_edges()
        if not role.is_empty():
            lines.append("ROLE  •  " + role.to_upper())
        var ability_icon := _ability_icon(ability + " " + ability_description)
        lines.append("ABILITY PREVIEW")
        if not ability.is_empty():
            lines.append("%s  %s" % [ability_icon, ability.to_upper()])
        else:
            lines.append("✦  ABILITY NOT CONFIGURED")
        if not ability_description.is_empty():
            lines.append(ability_description)
        var cooldown_value = asset.get("skillCooldown", asset.get("cooldownSeconds", null))
        if cooldown_value != null:
            lines.append("COOLDOWN  •  %s SECONDS" % str(cooldown_value))
        else:
            lines.append("COOLDOWN  •  NOT CONFIGURED")
        var mastery_level := int(asset.get("abilityLevel", 0))
        if str(asset.get("type", "character")) == "character":
            _update_mastery_rewards(mastery_level)
        elif is_instance_valid(mastery_rewards_label):
            mastery_rewards_label.text = "MASTERY REWARDS  •  CHARACTER ONLY"
        var mastery_xp := int(asset.get("abilityXp", 0))
        var mastery_next := int(asset.get("abilityXpToNextLevel", 0))
        if mastery_level > 0 and mastery_next > 0:
            var mastery_percent := clampf(float(mastery_xp) / float(mastery_next) * 100.0, 0.0, 100.0)
            if is_instance_valid(mastery_label):
                mastery_label.text = "ABILITY MASTERY  •  LEVEL %d  •  %d / %d XP" % [mastery_level, mastery_xp, mastery_next]
            if is_instance_valid(mastery_bar):
                mastery_bar.value = mastery_percent
        else:
            if is_instance_valid(mastery_label):
                mastery_label.text = "ABILITY MASTERY  •  NOT TRACKED BY SERVER YET"
        var stat_names := {
            "health": "HEALTH",
            "speed": "SPEED",
            "defense": "DEFENSE"
        }
        var stat_lines: Array[String] = []
        for stat_key in stat_names:
            if asset.has(stat_key):
                stat_lines.append("%s  %s" % [str(stat_names[stat_key]), str(asset[stat_key])])
        if not stat_lines.is_empty():
            lines.append("STATS  •  " + "  |  ".join(stat_lines))
        if str(asset.get("type", "")) == "pet":
            lines.append("PET  •  COSMETIC COMPANION")
        if lines.size() == 1:
            lines.append("Ability and stat details are not configured for this item yet.")
        detail_label.text = "\n".join(PackedStringArray(lines))
        return
    detail_label.text = "Details will appear when this item is available in your collection."

func _update_mastery_rewards(level: int) -> void:
    if not is_instance_valid(mastery_rewards_label):
        return
    for child in mastery_rewards_label.get_children():
        child.queue_free()
    var heading := Label.new()
    heading.text = "MASTERY MILESTONE GIFTS"
    heading.add_theme_font_size_override("font_size", 13)
    mastery_rewards_label.add_child(heading)
    if level <= 0:
        var unavailable := Label.new()
        unavailable.text = "SERVER PROGRESS NOT AVAILABLE"
        mastery_rewards_label.add_child(unavailable)
        return
    var selected_character := previewing_asset_id if not previewing_asset_id.is_empty() else equipped_character_id
    for milestone in range(5, 101, 5):
        var reward_name := "MASTERY PROFILE BADGE"
        if milestone == 5:
            reward_name = "BRIGHT SKILL AURA"
        elif milestone == 10:
            reward_name = "RADIANT SKILL AURA"
        elif milestone == 15:
            reward_name = "PRISMATIC SKILL AURA"
        elif milestone % 20 == 0:
            reward_name = "SPECIAL PROFILE FRAME"
        elif milestone % 10 == 0:
            reward_name = "RARE PROFILE TITLE"
        var row := HBoxContainer.new()
        mastery_rewards_label.add_child(row)
        var info := Label.new()
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        info.text = "LV %d  •  %s  •  %s" % [milestone, reward_name, "UNLOCKED" if level >= milestone else "LOCKED"]
        info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        row.add_child(info)
        var claim := Button.new()
        claim.custom_minimum_size = Vector2(112, 34)
        if mastery_claim_sync_pending:
            claim.text = "SYNCING…"
            claim.disabled = true
        elif pending_mastery_level != 0:
            claim.text = "CLAIMING…" if pending_mastery_level == milestone else "WAIT"
            claim.disabled = true
        elif level < milestone:
            claim.text = "LOCKED"
            claim.disabled = true
        elif mastery_claimed_local.has(selected_character + ":" + str(milestone)):
            claim.text = "CLAIMED"
            claim.disabled = true
        else:
            claim.text = "CLAIM"
            claim.pressed.connect(_claim_mastery_reward.bind(selected_character, milestone))
        row.add_child(claim)
    var footer := Label.new()
    footer.text = "Cosmetic rewards • one claim per character and milestone"
    footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    mastery_rewards_label.add_child(footer)

func _claim_mastery_reward(character_id: String, milestone_level: int) -> void:
    if not is_instance_valid(backend) or pending_mastery_level != 0:
        return
    pending_mastery_level = milestone_level
    pending_mastery_claim_key = character_id + ":" + str(milestone_level)
    status_label.text = "Verifying mastery level and claiming your gift…"
    _update_mastery_rewards(_selected_character_mastery_level())
    backend.claim_mastery_milestone_reward(character_id, milestone_level)

func _selected_character_mastery_level() -> int:
    for value in catalog_assets:
        if value is Dictionary and str(value.get("id", "")) == previewing_asset_id:
            return int(value.get("abilityLevel", 0))
    return 0

func _preview_mastery_title(reward_id: String) -> void:
    if not reward_id.begins_with("mastery_") or not reward_id.ends_with("_profile_title"):
        return
    var parts := reward_id.split("_")
    if parts.size() < 4 or not parts[1].is_valid_int():
        return
    var level := int(parts[1])
    if level < 5 or level > 100 or level % 5 != 0:
        return
    var is_equipped := str(equipped_mastery_cosmetics.get("profile_title", "")) == reward_id
    mastery_title_preview_label.text = ("EQUIPPED TITLE  •  MASTERY LV %d" if is_equipped else "TITLE PREVIEW  •  MASTERY LV %d") % level
    if is_instance_valid(mastery_title_card_badge):
        mastery_title_card_badge.text = ("✦  EQUIPPED  •  MASTERY LV %d" if is_equipped else "✦  PREVIEW  •  MASTERY LV %d") % level
        var badge_style := StyleBoxFlat.new()
        badge_style.bg_color = Color("#292315") if is_equipped else Color("#142638")
        badge_style.border_color = Color("#FFD166") if is_equipped else Color("#63C7FF")
        badge_style.set_border_width_all(1)
        badge_style.set_corner_radius_all(6)
        badge_style.content_margin_left = 7
        badge_style.content_margin_right = 7
        badge_style.content_margin_top = 3
        badge_style.content_margin_bottom = 3
        mastery_title_card_badge.add_theme_stylebox_override("normal", badge_style)
    status_label.text = "This title is equipped on your account." if is_equipped else "Preview only — this title is not equipped or published."

func _equip_mastery_gift(reward_id: String) -> void:
    if not is_instance_valid(backend):
        return
    status_label.text = "Verifying ownership and equipping gift…"
    backend.equip_mastery_cosmetic(reward_id)

func _on_mastery_cosmetic_equip_completed(result: Dictionary) -> void:
    mastery_equip_sync_pending = true
    status_label.text = "Saved %s on the server. Verifying your equipped collection…" % str(result.get("rewardType", "COSMETIC")).replace("_", " ").to_upper()

func _on_mastery_reward_claim_completed(result: Dictionary) -> void:
    var reward_name := str(result.get("rewardName", "MASTERY REWARD"))
    pending_mastery_level = 0
    mastery_claim_sync_pending = true
    status_label.text = "Server accepted %s. Verifying your claimed gifts…" % reward_name
    _update_mastery_rewards(_selected_character_mastery_level())
    # The backend requests a fresh collection after this signal; only that response
    # repopulates the claimed-gift inventory and confirms the claim.

func _on_wallet_received(wallet: Dictionary) -> void:
    wallet_label.text = "GOLD COINS  •  %s" % _format_amount(int(wallet.get("goldCoins", 0)))

func _purchase(asset_id: String) -> void:
    if not is_instance_valid(backend):
        return
    pending_asset_id = asset_id
    _set_actions_disabled(true)
    status_label.text = "Requesting Gold Coin purchase… the server checks your balance."
    backend.purchase_collection_asset(asset_id)

func _equip(asset_id: String) -> void:
    if not is_instance_valid(backend):
        return
    pending_asset_id = asset_id
    _set_actions_disabled(true)
    status_label.text = "Checking ownership and saving your loadout…"
    backend.equip_collection_asset(asset_id)

func _on_purchase_completed(result: Dictionary) -> void:
    _set_actions_disabled(false)
    var transaction: Dictionary = result.get("transaction", {}) if result.get("transaction", {}) is Dictionary else {}
    var unlocked_id := pending_asset_id
    var unlocked_name := unlocked_id.replace("_", " ").capitalize()
    var unlocked_type := "ASSET"
    for value in catalog_assets:
        if value is Dictionary and str(value.get("id", "")) == unlocked_id:
            unlocked_name = str(value.get("name", unlocked_name))
            unlocked_type = "CHARACTER" if str(value.get("type", "")) == "character" else "PET"
            break
    status_label.text = "%s unlocked! Transaction %s" % [
        unlocked_name,
        str(transaction.get("transactionId", "confirmed"))
    ]
    pending_asset_id = ""
    _show_unlock_notification(unlocked_type, unlocked_name)
    refresh_collection()

func _show_unlock_notification(asset_type: String, asset_name: String) -> void:
    if is_instance_valid(unlock_notice):
        unlock_notice.queue_free()
    unlock_notice = PanelContainer.new()
    var notice := unlock_notice
    notice.name = "CollectionUnlockNotification"
    notice.z_index = 30
    notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
    notice.anchor_left = 0.5
    notice.anchor_right = 0.5
    notice.anchor_top = 0.12
    notice.anchor_bottom = 0.12
    notice.offset_left = -190
    notice.offset_right = 190
    notice.offset_top = 0
    notice.offset_bottom = 68
    notice.modulate.a = 0.0
    add_child(notice)
    var message := Label.new()
    message.text = "%s UNLOCKED\n%s" % [asset_type, asset_name.to_upper()]
    message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    message.add_theme_font_size_override("font_size", 19)
    message.add_theme_color_override("font_color", Color("#FFD166"))
    notice.add_child(message)
    var tween := create_tween()
    tween.tween_property(notice, "modulate:a", 1.0, 0.22)
    tween.tween_interval(2.0)
    tween.tween_property(notice, "modulate:a", 0.0, 0.3)
    tween.tween_callback(func():
        if is_instance_valid(notice):
            notice.queue_free()
        if unlock_notice == notice:
            unlock_notice = null
    )

func _on_equip_completed(_result: Dictionary) -> void:
    _set_actions_disabled(false)
    status_label.text = "Loadout saved by the server."
    pending_asset_id = ""
    refresh_collection()

func _on_request_failed(action: String, message: String) -> void:
    if action in ["collection", "collection_purchase", "collection_equip", "mastery_reward_claim"]:
        if action == "collection":
            collection_refresh_pending = false
            if mastery_equip_sync_pending:
                mastery_equip_sync_pending = false
            if mastery_claim_sync_pending:
                mastery_claim_sync_pending = false
                pending_mastery_claim_key = ""
            if is_instance_valid(collection_refresh_button):
                collection_refresh_button.disabled = false
                collection_refresh_button.text = "↻  RETRY"
        pending_mastery_level = 0
        if action == "mastery_reward_claim":
            mastery_claim_sync_pending = false
            pending_mastery_claim_key = ""
            _update_mastery_rewards(_selected_character_mastery_level())
        _set_actions_disabled(false)
        status_label.text = message
        pending_asset_id = ""

func _set_actions_disabled(disabled: bool) -> void:
    for button in action_buttons:
        if is_instance_valid(button):
            button.disabled = disabled

func _ability_icon(description: String) -> String:
    var value := description.to_lower()
    if value.contains("shield") or value.contains("defen") or value.contains("protect"):
        return "⬡"
    if value.contains("heal") or value.contains("recover") or value.contains("restore"):
        return "+"
    if value.contains("speed") or value.contains("dash") or value.contains("move"):
        return "»"
    if value.contains("energy") or value.contains("electric") or value.contains("shock"):
        return "⚡"
    if value.contains("scan") or value.contains("reveal") or value.contains("detect"):
        return "◎"
    if value.contains("wall") or value.contains("barrier"):
        return "▥"
    return "✦"

func _rarity_color(rarity: String) -> Color:
    match rarity:
        "common":
            return Color("#AAB4C0")
        "uncommon":
            return Color("#58C98B")
        "rare":
            return Color("#58A6FF")
        "epic":
            return Color("#B58AFF")
        "legendary":
            return Color("#FFD166")
        "mythic":
            return Color("#FF8A65")
        _:
            return Color("#AAB4C0")

func _valid_id(value: String) -> bool:
    var validator := RegEx.new()
    if validator.compile("^[a-z0-9_]{2,48}$") != OK:
        return false
    return validator.search(value) != null

func _format_amount(value: int) -> String:
    return str(maxi(0, value))
