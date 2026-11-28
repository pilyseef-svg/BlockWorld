extends Control

signal vector_changed(value: Vector2)

const OUTER_RADIUS := 76.0
const INNER_RADIUS := 31.0
const DEADZONE := 0.12

var knob_position := Vector2.ZERO
var active_touch_index := -1
var mouse_active := false

func _ready() -> void:
	custom_minimum_size = Vector2(184, 184)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	knob_position = size * 0.5
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and active_touch_index == -1 and event.position.distance_to(size * 0.5) <= OUTER_RADIUS + 24.0:
			active_touch_index = event.index
			_update_stick(event.position)
			accept_event()
		elif not event.pressed and event.index == active_touch_index:
			active_touch_index = -1
			_reset_stick()
			accept_event()
	elif event is InputEventScreenDrag and event.index == active_touch_index:
		_update_stick(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse_active = event.pressed
		if mouse_active:
			_update_stick(event.position)
		else:
			_reset_stick()
		accept_event()
	elif event is InputEventMouseMotion and mouse_active:
		_update_stick(event.position)
		accept_event()

func _update_stick(local_position: Vector2) -> void:
	var center := size * 0.5
	var offset := (local_position - center).limit_length(OUTER_RADIUS - INNER_RADIUS)
	knob_position = center + offset
	var value := Vector2(offset.x / (OUTER_RADIUS - INNER_RADIUS), offset.y / (OUTER_RADIUS - INNER_RADIUS))
	if value.length() < DEADZONE:
		value = Vector2.ZERO
	vector_changed.emit(value)
	queue_redraw()

func _reset_stick() -> void:
	knob_position = size * 0.5
	vector_changed.emit(Vector2.ZERO)
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center + Vector2(0, 5), OUTER_RADIUS + 3.0, Color(0.015, 0.035, 0.065, 0.42))
	draw_circle(center, OUTER_RADIUS, Color(0.025, 0.075, 0.12, 0.72))
	draw_arc(center, OUTER_RADIUS - 2.0, 0.0, TAU, 72, Color(0.08, 0.82, 1.0, 0.95), 4.0, true)
	draw_arc(center, OUTER_RADIUS - 11.0, 0.0, TAU, 72, Color(0.35, 0.75, 0.9, 0.24), 1.5, true)
	draw_circle(knob_position + Vector2(0, 4), INNER_RADIUS + 3.0, Color(0.0, 0.015, 0.035, 0.55))
	draw_circle(knob_position, INNER_RADIUS, Color(0.16, 0.27, 0.42, 0.98))
	draw_arc(knob_position, INNER_RADIUS - 2.0, 0.0, TAU, 48, Color(0.55, 0.91, 1.0, 0.85), 2.0, true)
