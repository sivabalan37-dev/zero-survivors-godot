extends Control
## Simple account panel. Google ID-token handoff can be connected by a native sign-in plugin later.
const AUTH_SCRIPT := preload("res://scripts/firebase_auth.gd")
var auth: Node
var status_label: Label
var email_input: LineEdit
var password_input: LineEdit
var username_input: LineEdit
var mode := "signin"

func _ready() -> void:
    auth = AUTH_SCRIPT.new()
    auth.name = "FirebaseAuth"
    add_child(auth)
    auth.auth_succeeded.connect(_on_auth_succeeded)
    auth.auth_failed.connect(_on_auth_failed)
    auth.profile_saved.connect(_on_profile_saved)
    auth.profile_failed.connect(_on_profile_failed)
    _build_ui()

func _build_ui() -> void:
    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-190, -215)
    panel.size = Vector2(380, 430)
    add_child(panel)
    var column := VBoxContainer.new()
    panel.add_child(column)
    var title := Label.new()
    title.text = "ZERO SURVIVORS ACCOUNT"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 20)
    column.add_child(title)
    var project_note := Label.new()
    project_note.text = "Firebase project: zero-survivors-19c4a"
    project_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(project_note)
    email_input = LineEdit.new()
    email_input.placeholder_text = "Email address"
    email_input.keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
    column.add_child(email_input)
    password_input = LineEdit.new()
    password_input.placeholder_text = "Password (6+ characters)"
    password_input.secret = true
    column.add_child(password_input)
    username_input = LineEdit.new()
    username_input.placeholder_text = "Username (for profile setup)"
    column.add_child(username_input)
    var sign_in_button := Button.new()
    sign_in_button.text = "SIGN IN"
    sign_in_button.pressed.connect(_sign_in)
    column.add_child(sign_in_button)
    var create_button := Button.new()
    create_button.text = "CREATE ACCOUNT"
    create_button.pressed.connect(_sign_up)
    column.add_child(create_button)
    var save_button := Button.new()
    save_button.text = "SAVE USERNAME PROFILE"
    save_button.pressed.connect(_save_profile)
    column.add_child(save_button)
    status_label = Label.new()
    status_label.text = "Email/password authentication"
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(status_label)

func _sign_in() -> void:
    auth.sign_in(email_input.text, password_input.text)
    status_label.text = "Signing in…"

func _sign_up() -> void:
    auth.sign_up(email_input.text, password_input.text)
    status_label.text = "Creating account…"

func _save_profile() -> void:
    auth.save_profile(username_input.text)
    status_label.text = "Saving profile…"

func _on_auth_succeeded(_uid: String, email: String) -> void:
    status_label.text = "Signed in: " + email + ". Choose a username and save your profile."

func _on_auth_failed(message: String) -> void:
    status_label.text = "Account error: " + message

func _on_profile_saved(username: String) -> void:
    status_label.text = "Profile saved: " + username

func _on_profile_failed(message: String) -> void:
    status_label.text = "Profile error: " + message
