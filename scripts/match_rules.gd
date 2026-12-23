extends Node
## Local match-flow prototype. The server must own authoritative match time online.
signal phase_changed(phase_index: int, phase_name: String, radius: float)
signal match_state_changed(state: String)
signal match_finished
const MATCH_DURATION := 600.0
const PHASES := [
    {"name":"PHASE 1 • SIGNAL","duration":100.0,"radius":95.0},
    {"name":"PHASE 2 • CLOSING","duration":100.0,"radius":82.0},
    {"name":"PHASE 3 • PRESSURE","duration":100.0,"radius":68.0},
    {"name":"PHASE 4 • SURGE","duration":100.0,"radius":52.0},
    {"name":"PHASE 5 • COLLAPSE","duration":100.0,"radius":35.0},
    {"name":"PHASE 6 • FINAL ZONE","duration":100.0,"radius":18.0}
]
var elapsed := 0.0
var phase_index := -1
var match_state := "ACTIVE"
var storm_radius := 95.0
func _ready() -> void:
    _set_phase(0)
    match_state_changed.emit(match_state)
func advance(delta: float) -> void:
    if match_state != "ACTIVE":
        return
    elapsed = minf(MATCH_DURATION, elapsed + delta)
    var next_index := _phase_for_time(elapsed)
    if next_index != phase_index and next_index < PHASES.size():
        _set_phase(next_index)
    if elapsed >= MATCH_DURATION:
        match_state = "RESULTS"
        match_state_changed.emit(match_state)
        match_finished.emit()
func _phase_for_time(time_value: float) -> int:
    var accumulated := 0.0
    for i in range(PHASES.size()):
        accumulated += float(PHASES[i].duration)
        if time_value < accumulated:
            return i
    return PHASES.size() - 1
func _set_phase(index: int) -> void:
    phase_index = clampi(index, 0, PHASES.size() - 1)
    var phase: Dictionary = PHASES[phase_index]
    storm_radius = float(phase.radius)
    phase_changed.emit(phase_index, str(phase.name), storm_radius)
func get_time_remaining() -> float:
    return maxf(0.0, MATCH_DURATION - elapsed)
func get_phase_name() -> String:
    if phase_index < 0:
        return "PREPARING"
    return str(PHASES[phase_index].name)
