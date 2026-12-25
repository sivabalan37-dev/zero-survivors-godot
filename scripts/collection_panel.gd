extends Control
## Landscape lobby collection: server-authoritative character and cosmetic pet ownership.
signal loadout_visual_updated(character_id: String, pet_id: String)
const HERO_PORTRAIT_SCRIPT := preload("res://scripts/hero_portrait.gd")

var backend: Node
var balance_label: Label
var status_label: Label
var assets_list: VBoxContainer
var category := "character"
var catalog_assets: Array = []
var equipped_label: Label
var wallet_label: Label
var pending_asset_id := ""
var action_buttons: Array[Button] = []

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_ui()
    if is_instance_valid(backend):
        backend.collection_received.connect(_on_collection_received)
        backend.currency_wallet_received.connect(_on_wallet_received)
        backend.collection_purchase_completed.connect(_on_purchase_completed)
        backend.collection_equip_completed.connect(_on_equip_completed)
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
        _render_assets([])
    )
    tabs.add_child(pets)
    var refresh := Button.new()
    refresh.text = "REFRESH"
    refresh.pressed.connect(refresh_collection)
    tabs.add_child(refresh)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(scroll)
    assets_list = VBoxContainer.new()
    assets_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(assets_list)

    status_label = Label.new()
    status_label.text = "Sign in, then refresh to load your collection."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(status_label)

func refresh_collection() -> void:
    if not is_instance_valid(backend):
        status_label.text = "Game server is unavailable."
        return
    status_label.text = "Loading your collection securely…"
    backend.get_collection()

func _on_collection_received(collection: Dictionary) -> void:
    var equipped: Dictionary = collection.get("equipped", {}) if collection.get("equipped", {}) is Dictionary else {}
    var equipped_character := str(equipped.get("characterId", "kael_vanguard"))
    var equipped_pet := str(equipped.get("petId", ""))
    loadout_visual_updated.emit(equipped_character, equipped_pet)
    balance_label.text = "EQUIPPED  •  %s  |  PET  •  %s" % [
        str(equipped.get("characterId", "kael_vanguard")).replace("_", " ").capitalize(),
        str(equipped.get("petId", "None")).replace("_", " ").capitalize()
    ]
    catalog_assets = collection.get("assets", []) if collection.get("assets", []) is Array else []
    _render_assets(catalog_assets)
    status_label.text = "Collection synced with your game account."
    if is_instance_valid(backend):
        backend.get_currency_wallet()

func _render_assets(assets: Array) -> void:
    for child in assets_list.get_children():
        child.queue_free()
    action_buttons.clear()
    var found := 0
    for value in assets:
        if not value is Dictionary or str(value.get("type", "")) != category:
            continue
        found += 1
        var asset: Dictionary = value
        var asset_id := str(asset.get("id", ""))
        if not _valid_id(asset_id):
            continue
        var owned := bool(asset.get("owned", false))
        var price := int(asset.get("price", 0))
        var row := PanelContainer.new()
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
        var name := Label.new()
        name.text = "%s  •  %s" % [str(asset.get("name", asset_id)), str(asset.get("rarity", "common")).to_upper()]
        name.add_theme_font_size_override("font_size", 18)
        details.add_child(name)
        var description := Label.new()
        description.text = "%s  •  %s" % [
            str(asset.get("description", "")),
            "OWNED" if owned else ("%s GOLD COINS" % _format_amount(price))
        ]
        description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        details.add_child(description)
        var action := Button.new()
        action.custom_minimum_size = Vector2(150, 48)
        if owned:
            action.text = "EQUIP"
            action.pressed.connect(_equip.bind(asset_id))
        else:
            action.text = "UNLOCK"
            action.pressed.connect(_purchase.bind(asset_id))
        line.add_child(action)
        action_buttons.append(action)
    if found == 0:
        var empty := Label.new()
        empty.text = "No %s are configured yet." % ("characters" if category == "character" else "pets")
        assets_list.add_child(empty)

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
    status_label.text = "Unlocked! Transaction %s" % str(transaction.get("transactionId", "confirmed"))
    pending_asset_id = ""
    refresh_collection()

func _on_equip_completed(_result: Dictionary) -> void:
    _set_actions_disabled(false)
    status_label.text = "Loadout saved by the server."
    pending_asset_id = ""
    refresh_collection()

func _on_request_failed(action: String, message: String) -> void:
    if action in ["collection", "collection_purchase", "collection_equip"]:
        _set_actions_disabled(false)
        status_label.text = message
        pending_asset_id = ""

func _set_actions_disabled(disabled: bool) -> void:
    for button in action_buttons:
        if is_instance_valid(button):
            button.disabled = disabled

func _valid_id(value: String) -> bool:
    var validator := RegEx.new()
    if validator.compile("^[a-z0-9_]{2,48}$") != OK:
        return false
    return validator.search(value) != null

func _format_amount(value: int) -> String:
    return str(maxi(0, value))
