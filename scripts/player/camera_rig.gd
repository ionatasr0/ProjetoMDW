class_name CameraRig
extends Camera3D
## Câmera isométrica média (referência do HUD): perspectiva FOV 40°, inclinação 40°,
## giro 45° (rua em diagonal, fachadas visíveis), jogador ≈ 1/7 da altura da tela.
## Zoom por pinça (dois dedos) ou roda do mouse, com limites e suavização.
## Publica a posição do jogador no global de shader `mdw_focus` (janela de visão).

@export var yaw_deg: float = -45.0       ## como a referência: prédios do lado norte à esquerda, rua subindo à direita
@export var pitch_deg: float = 21.0
@export var distance: float = 12.0          ## referência do proprietário: jogador ≈ 1/6 da altura, céu no fundo
@export var min_distance: float = 8.0
@export var max_distance: float = 18.0
@export var follow_speed: float = 5.0
@export var zoom_speed: float = 8.0
@export var look_height: float = 1.8

var target: Node3D = null
var _focus: Vector3 = Vector3.ZERO
var _dist_target: float
var _touches: Dictionary = {}               ## índice -> posição
var _pinch_start: float = 0.0
var _pinch_dist0: float = 0.0


func _ready() -> void:
	fov = 52.0
	near = 0.5
	far = 140.0
	_dist_target = distance
	if target:
		_focus = target.global_position
	_apply()


func set_zoom(d: float, instant: bool = false) -> void:
	_dist_target = clampf(d, min_distance, max_distance)
	if instant:
		distance = _dist_target


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
		_pinch_start = _pinch_span()
		_pinch_dist0 = _dist_target
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _touches.has(d.index):
			_touches[d.index] = d.position
			if _touches.size() == 2 and _pinch_start > 40.0:
				set_zoom(_pinch_dist0 * _pinch_start / maxf(_pinch_span(), 1.0))
	elif event is InputEventMagnifyGesture:
		set_zoom(_dist_target / (event as InputEventMagnifyGesture).factor)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("zoom_in"):
		set_zoom(_dist_target - 1.5)
	elif event.is_action_pressed("zoom_out"):
		set_zoom(_dist_target + 1.5)


func _pinch_span() -> float:
	if _touches.size() < 2:
		return 0.0
	var p: Array = _touches.values()
	return (p[0] as Vector2).distance_to(p[1] as Vector2)


func is_pinching() -> bool:
	return _touches.size() >= 2


func _process(delta: float) -> void:
	distance = lerpf(distance, _dist_target, clampf(zoom_speed * delta, 0.0, 1.0))
	if target:
		# amortecimento exponencial (independente do FPS)
		_focus = _focus.lerp(target.global_position, 1.0 - exp(-follow_speed * delta))
		RenderingServer.global_shader_parameter_set("mdw_focus", target.global_position)
	_apply()


## Pula direto para o alvo (ao entrar/sair de um interior), sem deslizar.
func snap() -> void:
	if target:
		_focus = target.global_position
	_apply()


var _shake: float = 0.0

## Tremor curto (impacto). Fraco de propósito: não atrapalha a visão.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _apply() -> void:
	var yaw: float = deg_to_rad(yaw_deg)
	var pitch: float = deg_to_rad(pitch_deg)
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	var f := _focus + Vector3.UP * look_height
	global_position = f + off
	look_at(f, Vector3.UP)
	if _shake > 0.001:
		h_offset = randf_range(-1.0, 1.0) * _shake
		v_offset = randf_range(-1.0, 1.0) * _shake * 0.6
		_shake = move_toward(_shake, 0.0, get_process_delta_time() * 0.9)
	elif h_offset != 0.0:
		h_offset = 0.0
		v_offset = 0.0
