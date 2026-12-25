extends Control
## Server-priced soft-currency shop. The client never supplies prices or balances.
var backend: Node
var wallet_label: Label
var status_label: Label
var item_list: VBoxContainer
var refresh_button: Button
var pending_item_id := ""
var confirmation: ConfirmationDialog

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_ui()
    if is_instance_valid(backend):
        backend.currency_wallet_received.connect(_on_wallet_received)
        backend.currency_spend_completed.connect(_on_spend_completed)
        backend.request_failed.connect(_on_request_failed)

func _build_ui() -> void:
    var shade := ColorRect.new()
    shade.color = Color(0.01, 0.025, 0.045, 0.86)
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
    column.add_theme_constant_override("separation", 12)
    panel.add_child(column)

    var header := HBoxContainer.new()
    column.add_child(header)
    var title := Label.new()
    title.text = "ZERO SURVIVORS • FIELD SHOP"
    title.add_theme_font_size_override("font_size", 24)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    var close_button := Button.new()
    close_button.text = "CLOSE"
    close_button.pressed.connect(func(): visible = false)
    header.add_child(close_button)

    wallet_label = Label.new()
    wallet_label.text = "DIAMONDS  —     GOLD COINS  —"
    wallet_label.add_theme_font_size_override("font_size", 19)
    column.add_child(wallet_label)

    var note := Label.new()
    note.text = "Prices and balances are verified by the game server. No real-money purchases are available here."
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(note)

    refresh_button = Button.new()
    refresh_button.text = "REFRESH WALLET"
    refresh_button.pressed.connect(refresh_wallet)
    column.add_child(refresh_button)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(scroll)
    item_list = VBoxContainer.new()
    item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(item_list)

    status_label = Label.new()
    status_label.text = "Sign in, then refresh to load the shop."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(status_label)

    confirmation = ConfirmationDialog.new()
    confirmation.title = "Confirm item purchase"
    confirmation.dialog_text = "Spend the server-listed currency for this item?"
    confirmation.confirmed.connect(_confirm_spend)
    add_child(confirmation)

func refresh_wallet() -> void:
    if not is_instance_valid(backend):
        status_label.text = "Game server is unavailable."
        return
    refresh_button.disabled = true
    status_label.text = "Loading secure wallet…"
    backend.get_currency_wallet()

func _on_wallet_received(wallet: Dictionary) -> void:
    refresh_button.disabled = false
    wallet_label.text = "DIAMONDS  %s     GOLD COINS  %s" % [
        _format_amount(int(wallet.get("diamonds", 0))),
        _format_amount(int(wallet.get("goldCoins", 0)))
    ]
    for child in item_list.get_children():
        child.queue_free()
    var items: Array = wallet.get("shopItems", []) if wallet.get("shopItems", []) is Array else []
    if items.is_empty():
        var empty_label := Label.new()
        empty_label.text = "No server-configured items are available yet."
        item_list.add_child(empty_label)
        status_label.text = "Wallet loaded. Shop catalogue is waiting for server configuration."
        return
    var owned_items: Dictionary = {}
    var owned_rows: Array = wallet.get("ownedItems", []) if wallet.get("ownedItems", []) is Array else []
    for owned in owned_rows:
        if owned is Dictionary:
            owned_items[str(owned.get("itemId", ""))] = int(owned.get("quantity", 0))
    for item in items:
        if not item is Dictionary:
            continue
        var item_id := str(item.get("itemId", ""))
        var currency := str(item.get("currency", ""))
        var cost := int(item.get("cost", 0))
        if not _is_valid_item_id(item_id) or not ["diamonds", "gold_coins"].has(currency) or cost <= 0:
            continue
        var row := HBoxContainer.new()
        item_list.add_child(row)
        var label := Label.new()
        label.text = "%s  •  %s %s  •  OWNED x%d" % [
            item_id.replace("_", " ").capitalize(),
            _format_amount(cost),
            "DIAMONDS" if currency == "diamonds" else "GOLD COINS",
            int(owned_items.get(item_id, 0))
        ]
        label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(label)
        var buy := Button.new()
        buy.text = "BUY"
        buy.pressed.connect(_request_confirmation.bind(item_id))
        row.add_child(buy)
    status_label.text = "Wallet loaded from the authenticated game server."

func _request_confirmation(item_id: String) -> void:
    pending_item_id = item_id
    confirmation.dialog_text = "Buy %s using the server-listed price? The server checks your balance." % item_id.replace("_", " ").capitalize()
    confirmation.popup_centered()

func _confirm_spend() -> void:
    if pending_item_id.is_empty() or not is_instance_valid(backend):
        return
    status_label.text = "Sending purchase request…"
    _set_buy_buttons_disabled(true)
    backend.spend_currency_item(pending_item_id)

func _on_spend_completed(result: Dictionary) -> void:
    _set_buy_buttons_disabled(false)
    var transaction: Dictionary = result.get("transaction", {}) if result.get("transaction", {}) is Dictionary else {}
    status_label.text = "Purchase confirmed by server. Transaction: %s" % str(transaction.get("transactionId", ""))
    pending_item_id = ""
    refresh_wallet()

func _on_request_failed(action: String, message: String) -> void:
    if action in ["currency_wallet", "currency_spend"]:
        refresh_button.disabled = false
        _set_buy_buttons_disabled(false)
        status_label.text = message

func _set_buy_buttons_disabled(disabled: bool) -> void:
    for row in item_list.get_children():
        for child in row.get_children():
            if child is Button:
                child.disabled = disabled

func _is_valid_item_id(value: String) -> bool:
    var validator := RegEx.new()
    if validator.compile("^[a-z0-9_]{2,48}$") != OK:
        return false
    return validator.search(value) != null

func _format_amount(value: int) -> String:
    return str(maxi(0, value))

