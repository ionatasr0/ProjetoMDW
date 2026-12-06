class_name VirtualJoystick
extends Control
## Joystick virtual de toque (metade esquerda da tela). Também aceita mouse no PC.
## get_vector() devolve -1..1 (y positivo = para baixo/trás na tela).

@export var radius: float = 90.0
@export var dead_zone: float = 0.12
@export var rest_position: Vector2 = Vector2(150, -150)  ## relativo ao canto inferior esquerdo

var _touch_index: int = -1
var _center: Vector2
var _knob: Vector2
var _vec: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reset()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _touch_index == -1:
		_reset()


func get_vector() -> Vector2:
	return _vec


func _rest() -> Vector2:
	return Vector2(rest_position.x, size.y + rest_position.y)


func _reset() -> void:
	_touch_index = -1
	_center = _rest()
	_knob = _center
	_vec = Vector2.ZERO
	queue_redraw()


func _input(event: InputEvent) -> void:
	var half: float = size.x * 0.45
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _touch_index == -1 and t.position.x < half:
			_touch_index = t.index
			_start(t.position)
		elif not t.pressed and t.index == _touch_index:
			_reset()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _touch_index:
			_move(d.position)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return  # já tratado como toque
		if mb.pressed and mb.position.x < half:
			_touch_index = 99
			_start(mb.position)
		elif not mb.pressed and _touch_index == 99:
			_reset()
	elif event is InputEventMouseMotion and _touch_index == 99:
		_move((event as InputEventMouseMotion).position)


func _start(p: Vector2) -> void:
	_center = p
	_move(p)


func _move(p: Vector2) -> void:
	var d: Vector2 = (p - _center).limit_length(radius)
	_knob = _center + d
	var v: Vector2 = d / radius
	_vec = Vector2.ZERO if v.length() < dead_zone else v
	queue_redraw()


func _draw() -> void:
	var a: float = 0.55 if _touch_index != -1 else 0.3
	draw_circle(_center, radius, Color(0.05, 0.05, 0.06, a * 0.6))
	draw_arc(_center, radius, 0.0, TAU, 48, Color(1, 1, 1, a), 3.0, true)
	draw_circle(_knob, radius * 0.38, Color(0.85, 0.85, 0.82, a + 0.2))
