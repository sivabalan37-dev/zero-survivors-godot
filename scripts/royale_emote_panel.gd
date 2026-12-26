extends Control
## Guaranteed, account-saved cosmetic emotes for the Lucky and Diamond Royale progression tracks.
const HERO_VISUAL_SCRIPT := preload("res://scripts/hero_visual.gd")

var backend: Node
var status_label: Label
var matches_label: Label
var preview_hero: Node3D
var preview_hint_label: Label
var slot_preview_buttons: Array[Button] = []
var refresh_button: Button
var claim_buttons: Dictionary = {}
var equip_buttons: Dictionary = {}
var progress_bars: Dictionary = {}
var progress_labels: Dictionary = {}
var track_status_labels: Dictionary = {}
var equipped_emote_id := ""
var equipped_slots: Dictionary = {}
var equipped_slots_label: Label
var slot_selectors: Dictionary = {}

const TRACKS := [
    {
        "trackId": "lucky_royale",
        "label": "LUCKY ROYALE",
        "emoteId": "royale_lucky_wave",
        "emoteName": "LUCKY WAVE",
        "description": "A cheerful wave to celebrate a good match.",
        "requiredMatches": 3,
        "accent": Color("#61D7C2")
    },
    {
        "trackId": "diamond_royale",
        "label": "DIAMOND ROYALE",
        "emoteId": "royale_diamond_salute",
        "emoteName": "DIAMOND SALUTE",
        "description": "A bright, confident salute for your squad.",
        "requiredMatches": 8,
        "accent": Color("#85B8FF")
    }
]

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_ui()
    if is_instance_valid(backend):
        backend.collection_received.connect(_on_collection_received)
        backend.royale_emote_claim_completed.connect(_on_emote_claim_completed)
        backend.royale_emote_equip_completed.connect(_on_emote_equip_completed)
        backend.request_failed.connect(_on_request_failed)

func _process(delta: float) -> void:
    if is_instance_valid(preview_hero) and visible:
        preview_hero.call("animate", delta, 0.0)

func set_preview_character(character_id: String) -> void:
    var clean_id := character_id.strip_edges()
    if clean_id.is_empty() or not clean_id.is_valid_identifier():
        return
    if is_instance_valid(preview_hero):
        preview_hero.call("build", clean_id)
        preview_hero.rotation = Vector3.ZERO
    if is_instance_valid(preview_hint_label):
        preview_hint_label.text = "LOBBY HERO  •  %s  •  CHOOSE A SAVED SLOT TO PREVIEW" % clean_id.replace("_", " ").to_upper()

func _build_ui() -> void:
    var shade := ColorRect.new()
    shade.color = Color(0.006, 0.016, 0.03, 0.93)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    panel.offset_left = 26
    panel.offset_right = -26
    panel.offset_top = 18
    panel.offset_bottom = -18
    add_child(panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    panel.add_child(column)

    var header := HBoxContainer.new()
    column.add_child(header)
    var title := Label.new()
    title.text = "ZERO SURVIVORS  •  ROYALE EMOTES"
    title.add_theme_font_size_override("font_size", 25)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    refresh_button = Button.new()
    refresh_button.text = "↻ REFRESH"
    refresh_button.pressed.connect(refresh)
    header.add_child(refresh_button)
    var close := Button.new()
    close.text = "CLOSE"
    close.pressed.connect(func(): visible = false)
    header.add_child(close)

    var subtitle := Label.new()
    subtitle.text = "TWO ORIGINAL EMOTES  •  FIXED UNLOCKS  •  NO SPINS OR DIAMOND COST"
    subtitle.add_theme_color_override("font_color", Color("#AFC5D9"))
    column.add_child(subtitle)

    matches_label = Label.new()
    matches_label.text = "VERIFIED MATCHES  •  SIGN IN TO SYNC YOUR PROGRESS"
    matches_label.add_theme_font_size_override("font_size", 17)
    column.add_child(matches_label)

    equipped_slots_label = Label.new()
    equipped_slots_label.text = "SAVED LOADOUT  •  SLOT 1: EMPTY  •  SLOT 2: EMPTY  •  SLOT 3: EMPTY  •  SLOT 4: EMPTY"
    equipped_slots_label.add_theme_color_override("font_color", Color("#8EC7FF"))
    equipped_slots_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(equipped_slots_label)

    var saved_preview_scroll := ScrollContainer.new()
    saved_preview_scroll.custom_minimum_size.y = 48
    saved_preview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    saved_preview_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    column.add_child(saved_preview_scroll)
    var saved_preview_row := HBoxContainer.new()
    saved_preview_row.add_theme_constant_override("separation", 8)
    saved_preview_scroll.add_child(saved_preview_row)
    for slot_number in range(1, 5):
        var slot_preview := Button.new()
        slot_preview.text = "SLOT %d  •  EMPTY" % slot_number
        slot_preview.custom_minimum_size = Vector2(156, 42)
        slot_preview.disabled = true
        slot_preview.pressed.connect(_preview_saved_slot.bind(slot_number))
        saved_preview_row.add_child(slot_preview)
        slot_preview_buttons.append(slot_preview)

    var preview_row := HBoxContainer.new()
    preview_row.custom_minimum_size.y = 150
    preview_row.add_theme_constant_override("separation", 16)
    column.add_child(preview_row)

    var viewport_container := SubViewportContainer.new()
    viewport_container.custom_minimum_size = Vector2(170, 145)
    viewport_container.stretch = true
    preview_row.add_child(viewport_container)
    var viewport := SubViewport.new()
    viewport.size = Vector2i(320, 280)
    viewport.transparent_bg = false
    viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
    viewport_container.add_child(viewport)
    var world := Node3D.new()
    viewport.add_child(world)
    var camera := Camera3D.new()
    camera.position = Vector3(0.0, 1.15, 4.4)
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

    var preview_details := VBoxContainer.new()
    preview_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    preview_details.alignment = BoxContainer.ALIGNMENT_CENTER
    preview_row.add_child(preview_details)
    var preview_title := Label.new()
    preview_title.text = "EMOTE PREVIEW"
    preview_title.add_theme_font_size_override("font_size", 18)
    preview_details.add_child(preview_title)
    var preview_hint := Label.new()
    preview_hint.text = "Choose one of your saved slots above to preview its animation on this hero."
    preview_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    preview_hint_label = preview_hint
    preview_details.add_child(preview_hint)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(scroll)
    var cards := HBoxContainer.new()
    cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    cards.add_theme_constant_override("separation", 14)
    scroll.add_child(cards)
    for track in TRACKS:
        cards.add_child(_build_track_card(track))

    status_label = Label.new()
    status_label.text = "Sign in to sync your saved Royale emotes."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(status_label)

func _build_track_card(track: Dictionary) -> Control:
    var track_id := str(track.trackId)
    var card := PanelContainer.new()
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    card.custom_minimum_size = Vector2(300, 206)
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#101D2B")
    style.border_color = track.accent
    style.set_border_width_all(2)
    style.set_corner_radius_all(12)
    style.content_margin_left = 14
    style.content_margin_right = 14
    style.content_margin_top = 12
    style.content_margin_bottom = 12
    card.add_theme_stylebox_override("panel", style)

    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 8)
    card.add_child(content)

    var track_title := Label.new()
    track_title.text = str(track.label)
    track_title.add_theme_font_size_override("font_size", 17)
    track_title.add_theme_color_override("font_color", track.accent)
    content.add_child(track_title)

    var emote_title := Label.new()
    emote_title.text = str(track.emoteName)
    emote_title.add_theme_font_size_override("font_size", 22)
    content.add_child(emote_title)

    var description := Label.new()
    description.text = str(track.description)
    description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    content.add_child(description)

    var required := int(track.requiredMatches)
    var progress := ProgressBar.new()
    progress.min_value = 0
    progress.max_value = required
    progress.value = 0
    progress.show_percentage = false
    progress.custom_minimum_size.y = 12
    content.add_child(progress)
    progress_bars[track_id] = progress

    var progress_text := Label.new()
    progress_text.text = "0 / %d VERIFIED MATCHES" % required
    content.add_child(progress_text)
    progress_labels[track_id] = progress_text

    var state_text := Label.new()
    state_text.text = "LOCKED"
    state_text.add_theme_color_override("font_color", Color("#AFC5D9"))
    content.add_child(state_text)
    track_status_labels[track_id] = state_text

    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 8)
    content.add_child(actions)
    var preview := Button.new()
    preview.text = "PREVIEW"
    preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    preview.pressed.connect(_preview_emote.bind(str(track.emoteId)))
    actions.add_child(preview)
    var claim := Button.new()
    claim.text = "LOCKED"
    claim.disabled = true
    claim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    claim.pressed.connect(_claim_emote.bind(track_id))
    actions.add_child(claim)
    claim_buttons[track_id] = claim

    var slot_selector := OptionButton.new()
    for slot_number in range(1, 5):
        slot_selector.add_item("SLOT %d" % slot_number)
    slot_selector.selected = 0
    content.add_child(slot_selector)
    slot_selectors[track_id] = slot_selector

    var equip := Button.new()
    equip.text = "EQUIP"
    equip.disabled = true
    equip.visible = false
    equip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    equip.pressed.connect(_equip_emote.bind(str(track.emoteId), slot_selector))
    content.add_child(equip)
    equip_buttons[track_id] = equip
    return card

func refresh() -> void:
    if not is_instance_valid(backend):
        status_label.text = "Game server is unavailable."
        return
    if not backend.has_valid_session():
        status_label.text = "Sign in to your game account to load Royale progress."
        return
    refresh_button.disabled = true
    refresh_button.text = "SYNCING…"
    status_label.text = "Checking completed match records and saved emote ownership…"
    backend.get_collection()

func _on_collection_received(collection: Dictionary) -> void:
    if not visible:
        return
    refresh_button.disabled = false
    refresh_button.text = "↻ REFRESH"
    var royale: Dictionary = collection.get("royaleEmotes", {}) if collection.get("royaleEmotes", {}) is Dictionary else {}
    var matches := int(royale.get("verifiedMatchesPlayed", 0))
    equipped_emote_id = str(royale.get("equippedEmoteId", ""))
    equipped_slots.clear()
    var slot_data: Array = royale.get("equippedSlots", []) if royale.get("equippedSlots", []) is Array else []
    for entry in slot_data:
        if entry is Dictionary:
            var slot_number := int(entry.get("slot", 0))
            var emote_id := str(entry.get("emoteId", ""))
            if slot_number >= 1 and slot_number <= 4 and emote_id in ["royale_lucky_wave", "royale_diamond_salute"]:
                equipped_slots[slot_number] = emote_id
    var slot_summary := PackedStringArray()
    for slot_number in range(1, 5):
        slot_summary.append("SLOT %d: %s" % [slot_number, _emote_display_name(str(equipped_slots.get(slot_number, "")))])
    equipped_slots_label.text = "SAVED LOADOUT  •  " + "  •  ".join(slot_summary)
    for index in range(slot_preview_buttons.size()):
        var slot_number := index + 1
        var emote_id := str(equipped_slots.get(slot_number, ""))
        var preview_button: Button = slot_preview_buttons[index]
        preview_button.text = "SLOT %d  •  %s" % [slot_number, _emote_display_name(emote_id)]
        preview_button.disabled = emote_id.is_empty()
        preview_button.tooltip_text = "Preview %s on your lobby hero." % _emote_display_name(emote_id) if not emote_id.is_empty() else "No emote saved in this slot."
    matches_label.text = "VERIFIED MATCHES  •  %d  •  REWARDS ARE GUARANTEED" % matches
    var tracks: Array = royale.get("tracks", []) if royale.get("tracks", []) is Array else []
    for track_data in tracks:
        if not track_data is Dictionary:
            continue
        var track_id := str(track_data.get("trackId", ""))
        if not claim_buttons.has(track_id):
            continue
        var required := int(track_data.get("requiredMatches", 0))
        var current := int(track_data.get("currentMatches", matches))
        var claimed := bool(track_data.get("claimed", false))
        var claim: Button = claim_buttons[track_id]
        var equip: Button = equip_buttons[track_id]
        var progress: ProgressBar = progress_bars[track_id]
        var progress_text: Label = progress_labels[track_id]
        var state_text: Label = track_status_labels[track_id]
        var slot_selector: OptionButton = slot_selectors[track_id]
        var assigned_slot := _find_emote_slot(str(track_data.get("emoteId", "")))
        if assigned_slot > 0:
            slot_selector.select(assigned_slot - 1)
        progress.max_value = maxf(1.0, float(required))
        progress.value = minf(float(current), float(required))
        progress_text.text = "%d / %d VERIFIED MATCHES" % [mini(current, required), required]
        equip.visible = claimed
        if claimed:
            claim.text = "CLAIMED"
            claim.disabled = true
            state_text.text = "UNLOCKED  •  SAVED TO YOUR ACCOUNT"
            state_text.add_theme_color_override("font_color", Color("#75D6A2"))
            if assigned_slot > 0:
                equip.text = "IN SLOT %d" % assigned_slot
                equip.disabled = true
            else:
                equip.text = "SAVE TO SLOT %d" % (slot_selector.selected + 1)
                equip.disabled = false
        elif current >= required:
            claim.text = "CLAIM FREE EMOTE"
            claim.disabled = false
            state_text.text = "READY TO CLAIM  •  NO CURRENCY NEEDED"
            state_text.add_theme_color_override("font_color", Color("#FFD166"))
            equip.disabled = true
        else:
            claim.text = "LOCKED"
            claim.disabled = true
            equip.disabled = true
            state_text.text = "%d MORE VERIFIED MATCHES" % (required - current)
            state_text.add_theme_color_override("font_color", Color("#AFC5D9"))
    status_label.text = "Progress synced from server-verified completed matches."

func _claim_emote(track_id: String) -> void:
    if not is_instance_valid(backend) or not backend.has_valid_session():
        status_label.text = "Sign in to claim this emote."
        return
    for button in claim_buttons.values():
        button.disabled = true
    status_label.text = "Requesting your guaranteed emote unlock…"
    backend.claim_royale_emote(track_id)

func _find_emote_slot(emote_id: String) -> int:
    for slot_number in equipped_slots.keys():
        if str(equipped_slots[slot_number]) == emote_id:
            return int(slot_number)
    return 0

func _emote_display_name(emote_id: String) -> String:
    match emote_id:
        "royale_lucky_wave":
            return "LUCKY WAVE"
        "royale_diamond_salute":
            return "DIAMOND SALUTE"
        _:
            return "EMPTY"

func _equip_emote(emote_id: String, slot_selector: OptionButton) -> void:
    if not is_instance_valid(backend) or not backend.has_valid_session():
        status_label.text = "Sign in to equip this emote."
        return
    for button in equip_buttons.values():
        button.disabled = true
    status_label.text = "Saving emote in slot %d…" % (slot_selector.selected + 1)
    backend.equip_royale_emote(emote_id, slot_selector.selected + 1)

func _preview_saved_slot(slot_number: int) -> void:
    var emote_id := str(equipped_slots.get(slot_number, ""))
    if emote_id not in ["royale_lucky_wave", "royale_diamond_salute"]:
        status_label.text = "SLOT %d IS EMPTY. EQUIP AN UNLOCKED EMOTE FIRST." % slot_number
        return
    if is_instance_valid(preview_hero):
        preview_hero.call("play_emote", emote_id)
    if is_instance_valid(preview_hint_label):
        preview_hint_label.text = "PREVIEWING SLOT %d  •  %s" % [slot_number, _emote_display_name(emote_id)]
    status_label.text = "Previewing your saved slot %d. This does not change your loadout." % slot_number

func _preview_emote(emote_id: String) -> void:
    if emote_id not in ["royale_lucky_wave", "royale_diamond_salute"]:
        return
    if is_instance_valid(preview_hero):
        preview_hero.call("play_emote", emote_id)
    if is_instance_valid(preview_hint_label):
        preview_hint_label.text = "PREVIEWING  •  %s" % _emote_display_name(emote_id)

func _on_emote_claim_completed(result: Dictionary) -> void:
    status_label.text = "%s unlocked and saved!" % str(result.get("emoteName", "Emote"))
    refresh_button.disabled = false
    refresh_button.text = "↻ REFRESH"

func _on_emote_equip_completed(result: Dictionary) -> void:
    status_label.text = "Saved %s in slot %d." % [str(result.get("emoteId", "")), int(result.get("slot", 1))]
    refresh_button.disabled = false
    refresh_button.text = "↻ REFRESH"

func _on_request_failed(action: String, message: String) -> void:
    if action in ["collection", "royale_emote_claim", "royale_emote_equip"]:
        status_label.text = message
        refresh_button.disabled = false
        refresh_button.text = "↻ RETRY"
        if action != "collection" and is_instance_valid(backend) and backend.has_valid_session():
            backend.get_collection()
