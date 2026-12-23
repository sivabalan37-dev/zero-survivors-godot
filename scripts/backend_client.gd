extends Node
## Client for the ZERO SURVIVORS Cloudflare API session foundation.
signal session_created(session_token: String, expires_at: int)
signal username_claimed(username: String)
signal request_failed(action: String, message: String)

var base_url := ""
var session_token := ""
var session_expires_at := 0
var http: HTTPRequest
var pending_action := ""
var request_active := false

func _ready() -> void:
    base_url = str(ProjectSettings.get_setting("zero_survivors/api_base_url", "")).strip_edges().trim_suffix("/")
    http = HTTPRequest.new()
    http.timeout = 20.0
    add_child(http)
    http.request_completed.connect(_on_request_completed)

func is_configured() -> bool:
    return base_url.begins_with("https://")

func is_busy() -> bool:
    return request_active

func has_valid_session() -> bool:
    return not session_token.is_empty() and Time.get_unix_time_from_system() < session_expires_at - 30

func create_session(firebase_id_token: String) -> void:
    if firebase_id_token.strip_edges().is_empty():
        request_failed.emit("session", "Sign in to Firebase before connecting to the game server.")
        return
    _send_request("session", "/v1/sessions", {}, firebase_id_token)

func claim_username(username: String) -> void:
    if not has_valid_session():
        request_failed.emit("username", "Your game session expired. Sign in again.")
        return
    _send_request("username", "/v1/usernames/claim", {"username": username}, session_token)

func _send_request(action: String, path: String, payload: Dictionary, bearer: String) -> void:
    if not is_configured():
        request_failed.emit(action, "Add the HTTPS API URL in Project Settings: zero_survivors/api_base_url.")
        return
    if request_active:
        request_failed.emit(action, "Another server request is still running. Try again shortly.")
        return

    pending_action = action
    var headers := PackedStringArray([
        "Content-Type: application/json",
        "Authorization: Bearer " + bearer
    ])
    var error := http.request(base_url + path, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
    if error != OK:
        pending_action = ""
        request_failed.emit(action, "Could not start the server request. Check your connection.")
        return
    request_active = true

func _on_request_completed(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    request_active = false
    var action := pending_action
    pending_action = ""
    var parsed = JSON.parse_string(body.get_string_from_utf8())
    if response_code < 200 or response_code >= 300:
        var message := "Server request failed (HTTP %d)." % response_code
        if parsed is Dictionary:
            message = str(parsed.get("message", message))
        request_failed.emit(action, message)
        return
    if not parsed is Dictionary:
        request_failed.emit(action, "The game server returned an unreadable response.")
        return

    match action:
        "session":
            session_token = str(parsed.get("sessionToken", ""))
            session_expires_at = int(parsed.get("expiresAt", 0))
            if session_token.is_empty() or session_expires_at <= 0:
                session_token = ""
                session_expires_at = 0
                request_failed.emit(action, "The server did not return a valid game session.")
            else:
                session_created.emit(session_token, session_expires_at)
        "username":
            username_claimed.emit(str(parsed.get("username", "")))
        _:
            request_failed.emit(action, "Unknown server response.")
