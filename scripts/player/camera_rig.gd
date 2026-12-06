class_name CameraRig
extends Camera3D
## Câmera isométrica média (perspectiva de FOV baixo), segue o alvo suavemente.

@export var yaw_deg: float = 28.0
@export var pitch_deg: float = 42.0
@export var distance: float = 19.0
@export var min_distance: float = 9.0
@export var max_distance: float = 26.0
@export var follow_speed: float = 6.0
@export var look_height: float = 1.0

var target: Node3D = null
var _focus: Vector3 = Vector3.ZERO


func _ready() -> void:
	fov = 38.0
	near = 0.5
	far = 90.0
	if target:
		_focus = target.global_position
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("zoom_in"):
		distance = clampf(distance - 1.0, min_distance, max_distance)
	elif event.is_action_pressed("zoom_out"):
		distance = clampf(distance + 1.0, min_distance, max_distance)


func _process(delta: float) -> void:
	if target:
		_focus = _focus.lerp(target.global_position, clampf(follow_speed * delta, 0.0, 1.0))
	_apply()


func _apply() -> void:
	var yaw: float = deg_to_rad(yaw_deg)
	var pitch: float = deg_to_rad(pitch_deg)
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	var f := _focus + Vector3.UP * look_height
	global_position = f + off
	look_at(f, Vector3.UP)
