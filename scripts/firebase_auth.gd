extends Node
## Firebase Authentication REST client for ZERO SURVIVORS only.
signal auth_succeeded(user_id: String, display_name: String)
signal auth_failed(message: String)
signal profile_saved(username: String)
signal profile_failed(message: String)

const PROJECT_ID := "zero-survivors-19c4a"
const AUTH_BASE := "https://identitytoolkit.googleapis.com/v1"
const FIRESTORE_BASE := "https://firestore.googleapis.com/v1"
var api_key := ""
var id_token := ""
var refresh_token := ""
var user_id := ""
var user_email := ""
var http: HTTPRequest
var pending_action := ""

func _ready() -> void:
    api_key = str(ProjectSettings.get_setting("zero_survivors/firebase_api_key", ""))
    http = HTTPRequest.new()
    http.timeout = 20.0
    add_child(http)
    http.request_completed.connect(_on_request_completed)

func is_configured() -> bool:
    return not api_key.is_empty()

func sign_up(email: String, password: String) -> void:
    _authenticate("accounts:signUp", email, password)

func sign_in(email: String, password: String) -> void:
    _authenticate("accounts:signInWithPassword", email, password)

func sign_in_with_google_id_token(google_id_token: String) -> void:
    if not _ready_for_request():
        return
    if google_id_token.strip_edges().is_empty():
        auth_failed.emit("Google sign-in token is empty.")
        return
    pending_action = "google"
    var url := AUTH_BASE + "/accounts:signInWithIdp?key=" + api_key.uri_encode()
    var post_body := {
        "postBody": "id_token=" + google_id_token.uri_encode() + "&providerId=google.com",
        "requestUri": "https://zero-survivors-19c4a.firebaseapp.com",
        "returnIdpCredential": true,
        "returnSecureToken": true
    }
    _send_json(url, post_body)

func _authenticate(endpoint: String, email: String, password: String) -> void:
    if not _ready_for_request():
        return
    if not email.contains("@") or password.length() < 6:
        auth_failed.emit("Enter a valid email and a password with at least 6 characters.")
        return
    pending_action = "auth"
    var url := AUTH_BASE + "/" + endpoint + "?key=" + api_key.uri_encode()
    _send_json(url, {"email": email.strip_edges(), "password": password, "returnSecureToken": true})

func save_profile(username: String) -> void:
    var clean := username.strip_edges()
    if id_token.is_empty() or user_id.is_empty():
        profile_failed.emit("Sign in before saving a profile.")
        return
    if clean.length() < 3 or clean.length() > 20 or not clean.is_valid_identifier():
        profile_failed.emit("Username must be 3–20 characters and use letters, numbers or underscores.")
        return
    pending_action = "profile"
    var url := FIRESTORE_BASE + "/projects/" + PROJECT_ID + "/databases/(default)/documents/profiles/" + user_id
    var fields := {
        "username": {"stringValue": clean},
        "username_lower": {"stringValue": clean.to_lower()},
        "email": {"stringValue": user_email},
        "updated_at": {"timestampValue": Time.get_datetime_string_from_system(true)}
    }
    _send_json(url, {"fields": fields}, HTTPClient.METHOD_PATCH, ["Authorization: Bearer " + id_token])

func _ready_for_request() -> bool:
    if not is_configured():
        auth_failed.emit("Firebase API key is not configured. Add it in Project Settings under zero_survivors/firebase_api_key.")
        return false
    if http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED and http.get_http_client_status() != HTTPClient.STATUS_CONNECTED:
        auth_failed.emit("A request is already running. Please wait.")
        return false
    return true

func _send_json(url: String, payload: Dictionary, method: int = HTTPClient.METHOD_POST, extra_headers: PackedStringArray = PackedStringArray()) -> void:
    var headers := PackedStringArray(["Content-Type: application/json"])
    headers.append_array(extra_headers)
    var error := http.request(url, headers, method, JSON.stringify(payload))
    if error != OK:
        if pending_action == "profile":
            profile_failed.emit("Could not start the network request. Check your connection.")
        else:
            auth_failed.emit("Could not start the network request. Check your connection.")
        pending_action = ""

func _on_request_completed(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    var parsed = JSON.parse_string(body.get_string_from_utf8())
    if response_code < 200 or response_code >= 300:
        var message := "Request failed (HTTP %d)." % response_code
        if parsed is Dictionary and parsed.has("error"):
            message = str(parsed.error.get("message", message))
        if pending_action == "profile":
            profile_failed.emit(message)
        else:
            auth_failed.emit(message)
        pending_action = ""
        return
    if not parsed is Dictionary:
        auth_failed.emit("Firebase returned an unreadable response.")
        pending_action = ""
        return
    match pending_action:
        "auth", "google":
            id_token = str(parsed.get("idToken", ""))
            refresh_token = str(parsed.get("refreshToken", ""))
            user_id = str(parsed.get("localId", ""))
            user_email = str(parsed.get("email", ""))
            if id_token.is_empty() or user_id.is_empty():
                auth_failed.emit("Firebase response did not include a valid user session.")
            else:
                auth_succeeded.emit(user_id, user_email)
        "profile":
            var saved_fields: Dictionary = parsed.get("fields", {})
            profile_saved.emit(str(saved_fields.get("username", {}).get("stringValue", "")))
    pending_action = ""
