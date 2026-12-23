extends Control
## Responsive virtual joystick for touch and mouse testing.
signal vector_changed(value: Vector2)

@export_range(20.0, 90.0, 1.0) var deadzone_pixels := 12.0
@export_range(35.0, 100.0, 1.0) var knob_range := 58.0

var active := false
var pointer_index := -1
var knob_offset := Vector2.ZERO

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    custom_minimum_size = Vector2(168, 168)
    queue_redraw()

func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed and not active:
            active = true
            pointer_index = event.index
            _update_stick(event.position)
            accept_event()
        elif not event.pressed and event.index == pointer_index:
            _release_stick()
            accept_event()
    elif event is InputEventScreenDrag and active and event.index == pointer_index:
        _update_stick(event.position)
        accept_event()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            active = true
            pointer_index = -2
            _update_stick(event.position)
        else:
            _release_stick()
        accept_event()
    elif event is InputEventMouseMotion and active and pointer_index == -2:
        _update_stick(event.position)
        accept_event()

func _update_stick(local_position: Vector2) -> void:
    var center := size * 0.5
    knob_offset = (local_position - center).limit_length(knob_range)
    var output := knob_offset / knob_range
    if knob_offset.length() < deadzone_pixels:
        output = Vector2.ZERO
    vector_changed.emit(output)
    queue_redraw()

func _release_stick() -> void:
    active = false
    pointer_index = -1
    knob_offset = Vector2.ZERO
    vector_changed.emit(Vector2.ZERO)
    queue_redraw()

func _draw() -> void:
    var center := size * 0.5
    draw_circle(center, 72.0, Color(0.04, 0.07, 0.09, 0.48))
    draw_arc(center, 72.0, 0.0, TAU, 48, Color(0.75, 0.82, 0.82, 0.55), 3.0, true)
    draw_circle(center + knob_offset, 29.0, Color(0.92, 0.72, 0.28, 0.88))
    draw_arc(center + knob_offset, 29.0, 0.0, TAU, 32, Color(1.0, 0.92, 0.65, 0.9), 2.0, true)
