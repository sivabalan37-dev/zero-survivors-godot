extends Control
## Firebase account panel with optional trusted game-server session and username claim.
const AUTH_SCRIPT := preload("res://scripts/firebase_auth.gd")
const BACKEND_SCRIPT := preload("res://scripts/backend_client.gd")
var auth: Node
var backend: Node
var status_label: Label
var email_input: LineEdit
var password_input: LineEdit
var username_input: LineEdit
var pending_username := ""
var server_claim_completed := false

func _ready() -> void:
    auth = AUTH_SCRIPT.new()
    auth.name = "FirebaseAuth"
    add_child(auth)
    auth.auth_succeeded.connect(_on_auth_succeeded)
    auth.auth_failed.connect(_on_auth_failed)
    auth.profile_saved.connect(_on_profile_saved)
    auth.profile_failed.connect(_on_profile_failed)

    if not is_instance_valid(backend):
        backend = BACKEND_SCRIPT.new()
        backend.name = "GameBackend"
        add_child(backend)
    backend.session_created.connect(_on_server_session_created)
    backend.username_claimed.connect(_on_username_claimed)
    backend.request_failed.connect(_on_backend_request_failed)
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
    var clean := username_input.text.strip_edges()
    if backend.is_configured():
        if not backend.has_valid_session():
            pending_username = clean
            if not backend.is_busy():
                backend.create_session(str(auth.id_token))
            status_label.text = "Preparing a secure game session before claiming your username…"
            return
        backend.claim_username(clean)
        status_label.text = "Checking username availability…"
        return

    auth.save_profile(clean)
    status_label.text = "Saving profile. Username uniqueness is not server-verified until the game API URL is configured."

func _on_auth_succeeded(_uid: String, email: String) -> void:
    if backend.is_configured():
        status_label.text = "Firebase signed in: " + email + ". Creating secure game session…"
        backend.create_session(str(auth.id_token))
    else:
        status_label.text = "Signed in: " + email + ". Add the HTTPS game API URL to enable secure online sessions."

func _on_server_session_created(_token: String, _expires_at: int) -> void:
    status_label.text = "Firebase and game server connected. Choose a username."
    if not pending_username.is_empty():
        var claim := pending_username
        pending_username = ""
        backend.claim_username(claim)

func _on_username_claimed(username: String) -> void:
    server_claim_completed = true
    status_label.text = "Username reserved: " + username + ". Saving your Firebase profile…"
    auth.save_profile(username)

func _on_backend_request_failed(action: String, message: String) -> void:
    if action == "session":
        status_label.text = "Firebase sign-in succeeded, but the game server session failed: " + message
    else:
        status_label.text = "Game server error: " + message

func _on_auth_failed(message: String) -> void:
    status_label.text = "Account error: " + message

func _on_profile_saved(username: String) -> void:
    if server_claim_completed:
        status_label.text = "Username reserved and profile saved: " + username
    else:
        status_label.text = "Profile saved: " + username + " (uniqueness not checked by the game server)."
    server_claim_completed = false

func _on_profile_failed(message: String) -> void:
    status_label.text = "Profile error: " + message + " You can retry the same username; its reservation belongs to this account."
