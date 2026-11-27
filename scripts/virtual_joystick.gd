extends Control

signal vector_changed(value: Vector2)

var knob := Vector2.ZERO
var active_index := -1
var radius := 72.0
var knob_radius := 28.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and active_index == -1:
			active_index = event.index
			_update_knob(event.position)
		elif not event.pressed and event.index == active_index:
			active_index = -1
			knob = Vector2.ZERO
			vector_changed.emit(Vector2.ZERO)
			queue_redraw()
	elif event is InputEventScreenDrag and event.index == active_index:
		_update_knob(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			active_index = 0
			_update_knob(event.position)
		else:
			active_index = -1
			knob = Vector2.ZERO
			vector_changed.emit(Vector2.ZERO)
			queue_redraw()
	elif event is InputEventMouseMotion and active_index == 0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_update_knob(event.position)

func _update_knob(point: Vector2) -> void:
	var center := size * 0.5
	var offset := point - center
	if offset.length() > radius:
		offset = offset.normalized() * radius
	knob = offset
	vector_changed.emit(Vector2(knob.x / radius, knob.y / radius))
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, radius + 5.0, Color(0.0, 0.55, 0.62, 0.18))
	draw_circle(center, radius, Color(0.015, 0.045, 0.055, 0.72))
	draw_arc(center, radius, 0.0, TAU, 64, Color(0.0, 0.78, 0.82, 0.8), 3.0, true)
	draw_circle(center + knob, knob_radius, Color(0.0, 0.72, 0.78, 0.72))
	draw_arc(center + knob, knob_radius, 0.0, TAU, 48, Color(0.3, 0.98, 1.0), 2.0, true)
