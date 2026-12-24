extends Control
## Lightweight, local-only weapon catalogue browser.
## This is a reference panel; it does not equip weapons or change match authority.

const CATALOG_PATH := "res://data/weapon_catalog.json"

var category_picker: OptionButton
var weapon_list: ItemList
var detail_label: Label
var search_input: LineEdit
var count_label: Label
var visible_weapon_names: Array[String] = []
var catalog: Dictionary = {}
var categories: Array = []
var shade: ColorRect
signal equip_requested(item_id: String)
var owned_items: Dictionary = {}
var equipped_tool := "arc_tool"
var supported_status: Label
var pulse_equip_button: Button
var nova_equip_button: Button

func _ready() -> void:
    name = "WeaponCatalogPanel"
    set_anchors_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    _load_catalog()
    _build_ui()

func _load_catalog() -> void:
    if not FileAccess.file_exists(CATALOG_PATH):
        push_warning("Weapon catalogue file is missing.")
        return
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
    if parsed is Dictionary and parsed.get("categories", []) is Array:
        catalog = parsed
        categories = catalog.get("categories", [])
    else:
        push_warning("Weapon catalogue JSON is invalid.")

func _build_ui() -> void:
    shade = ColorRect.new()
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0.015, 0.025, 0.045, 0.88)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    shade.visible = false
    add_child(shade)

    var open_button := Button.new()
    open_button.text = "ARSENAL"
    open_button.anchor_left = 0.02
    open_button.anchor_top = 1.0
    open_button.anchor_right = 0.02
    open_button.anchor_bottom = 1.0
    open_button.offset_left = 16
    open_button.offset_top = -62
    open_button.offset_right = 112
    open_button.offset_bottom = -16
    open_button.pressed.connect(toggle_panel)
    add_child(open_button)

    var panel := PanelContainer.new()
    panel.anchor_left = 0.12
    panel.anchor_top = 0.10
    panel.anchor_right = 0.88
    panel.anchor_bottom = 0.90
    shade.add_child(panel)

    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 8)
    panel.add_child(layout)

    var header := HBoxContainer.new()
    layout.add_child(header)
    var title := Label.new()
    title.text = "ZERO SURVIVORS  •  ARSENAL"
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.add_theme_font_size_override("font_size", 20)
    header.add_child(title)

    var close_button := Button.new()
    close_button.text = "CLOSE"
    close_button.pressed.connect(func(): shade.visible = false)
    header.add_child(close_button)

    var note := Label.new()
    note.text = "REFERENCE CATALOGUE • SERVER-SUPPORTED EQUIPMENT BELOW"
    note.add_theme_font_size_override("font_size", 11)
    layout.add_child(note)

    var supported_title := Label.new()
    supported_title.text = "MATCH-READY ENERGY WEAPONS"
    supported_title.add_theme_font_size_override("font_size", 15)
    layout.add_child(supported_title)

    supported_status = Label.new()
    supported_status.text = "Connect to an online match to equip owned weapons."
    supported_status.add_theme_font_size_override("font_size", 11)
    layout.add_child(supported_status)

    var supported_row := HBoxContainer.new()
    layout.add_child(supported_row)
    var arc_button := Button.new()
    arc_button.text = "ARC TOOL • DEFAULT"
    arc_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    arc_button.pressed.connect(func(): equip_requested.emit("arc_tool"))
    supported_row.add_child(arc_button)

    pulse_equip_button = Button.new()
    pulse_equip_button.text = "EQUIP PULSE"
    pulse_equip_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    pulse_equip_button.pressed.connect(func(): equip_requested.emit("pulse_carbine"))
    supported_row.add_child(pulse_equip_button)

    nova_equip_button = Button.new()
    nova_equip_button.text = "EQUIP NOVA"
    nova_equip_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    nova_equip_button.pressed.connect(func(): equip_requested.emit("nova_repeater"))
    supported_row.add_child(nova_equip_button)

    category_picker = OptionButton.new()
    category_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    category_picker.item_selected.connect(_on_category_selected)
    layout.add_child(category_picker)

    search_input = LineEdit.new()
    search_input.placeholder_text = "Search all weapons in this category..."
    search_input.clear_button_enabled = true
    search_input.text_changed.connect(_on_search_changed)
    layout.add_child(search_input)

    count_label = Label.new()
    count_label.add_theme_font_size_override("font_size", 11)
    layout.add_child(count_label)

    weapon_list = ItemList.new()
    weapon_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    weapon_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    weapon_list.columns = 2
    weapon_list.fixed_column_width = 230
    weapon_list.item_selected.connect(_on_weapon_selected)
    layout.add_child(weapon_list)

    detail_label = Label.new()
    detail_label.text = "Select a category and weapon."
    detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    layout.add_child(detail_label)

    for category in categories:
        if category is Dictionary:
            category_picker.add_item(str(category.get("label", "Category")))
    if category_picker.item_count > 0:
        category_picker.select(0)
        _show_category(0)

func _on_category_selected(index: int) -> void:
    _show_category(index)

func _show_category(index: int) -> void:
    detail_label.text = "Select a weapon to view its name."
    _refresh_weapon_list()

func _on_search_changed(_text: String) -> void:
    _refresh_weapon_list()

func _refresh_weapon_list() -> void:
    weapon_list.clear()
    visible_weapon_names.clear()
    var category_index := category_picker.selected
    if category_index < 0 or category_index >= categories.size():
        count_label.text = "0 weapons"
        return
    var category: Dictionary = categories[category_index]
    var names: Array = category.get("weapons", [])
    var query := search_input.text.strip_edges().to_lower()
    for weapon in names:
        var weapon_name := str(weapon)
        if query.is_empty() or weapon_name.to_lower().contains(query):
            visible_weapon_names.append(weapon_name)
            weapon_list.add_item(weapon_name)
    count_label.text = "%d / %d weapons" % [visible_weapon_names.size(), names.size()]
    if visible_weapon_names.is_empty():
        detail_label.text = "No weapons match this search."

func _on_weapon_selected(index: int) -> void:
    if index >= 0 and index < visible_weapon_names.size():
        detail_label.text = "SELECTED: %s\\nReference only. Match equipment is managed separately." % visible_weapon_names[index]

func set_server_inventory(inventory: Dictionary, online: bool) -> void:
    var items: Variant = inventory.get("items", {})
    var equipped: Variant = inventory.get("equipped", {})
    owned_items = items.duplicate(true) if items is Dictionary else {}
    equipped_tool = str(equipped.get("tool", "arc_tool")) if equipped is Dictionary else "arc_tool"
    if not is_instance_valid(supported_status):
        return
    var pulse_count := int(owned_items.get("pulse_carbine", 0))
    var nova_count := int(owned_items.get("nova_repeater", 0))
    supported_status.text = "ONLINE • OWNED: Pulse %d | Nova %d | EQUIPPED: %s" % [
        pulse_count, nova_count, equipped_tool.replace("_", " ").to_upper()
    ] if online else "OFFLINE • Join an online match to equip weapons."
    pulse_equip_button.disabled = not online or pulse_count < 1 or equipped_tool == "pulse_carbine"
    nova_equip_button.disabled = not online or nova_count < 1 or equipped_tool == "nova_repeater"

func show_equip_result(message: String) -> void:
    if is_instance_valid(supported_status):
        supported_status.text = message

func toggle_panel() -> void:
    shade.visible = not shade.visible
