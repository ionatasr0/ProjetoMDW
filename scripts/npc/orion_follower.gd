class_name OrionFollower
extends Node3D
## Orion: caixa retrô voadora com tela de rosto laranja (sem rodas, braços ou pernas).
## Segue o jogador flutuando ao lado/atrás dele, com balanço de voo e inclinação.

const MODEL_SCENE := "res://assets/models/personagens/orion.glb"
const FACE_SHADER := preload("res://shaders/orion_face.gdshader")

@export var follow_offset: Vector3 = Vector3(-1.1, 1.45, -0.9)  ## relativo à frente do jogador
@export var smooth_time: float = 0.45
@export var hover_amp: float = 0.07

var target: Node3D = null
var awake: bool = true              ## false = desligado no chão (missão: "encontrar o Orion")
var hold_point: Variant = null      ## Vector3: paira neste ponto (ex.: analisando um painel)
var face: ShaderMaterial
var _vel: Vector3 = Vector3.ZERO
var _t: float = 0.0
var _blink_timer: float = 2.5
var _blink: float = 0.0
var _body: Node3D


func _ready() -> void:
	var packed: PackedScene = load(MODEL_SCENE)
	_body = packed.instantiate() as Node3D
	_body.name = "Modelo"
	add_child(_body)
	face = ShaderMaterial.new()
	face.shader = FACE_SHADER
	face.set_shader_parameter("expression", 1)
	var tela := _body.find_child("Tela", true, false) as MeshInstance3D
	if tela:
		tela.material_override = face
	add_child(BlobShadow.make(0.8, 0.35))


func sleep_at(pos: Vector3) -> void:
	awake = false
	global_position = pos
	_body.position = Vector3(0, 0.33, 0)
	_body.rotation = Vector3(0.0, 0.0, deg_to_rad(-78.0))  # tombado de lado, tela apagada
	face.set_shader_parameter("brightness", 0.0)
	face.set_shader_parameter("expression", 0)


func wake() -> void:
	awake = true
	_body.rotation = Vector3.ZERO
	face.set_shader_parameter("brightness", 1.0)
	set_expression(1)


func set_expression(e: int) -> void:
	face.set_shader_parameter("expression", e)


func desired_position() -> Vector3:
	if hold_point is Vector3:
		return hold_point
	if target == null:
		return global_position
	var fwd: Vector3 = target.call("facing") if target.has_method("facing") else Vector3.BACK
	var right: Vector3 = Vector3.UP.cross(fwd).normalized()
	return target.global_position + right * follow_offset.x + Vector3.UP * follow_offset.y + fwd * follow_offset.z


func _process(delta: float) -> void:
	if not awake:
		return
	_t += delta
	var goal := desired_position()
	# amortecimento crítico (SmoothDamp)
	var omega: float = 2.0 / maxf(smooth_time, 0.01)
	var x: float = omega * delta
	var e: float = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change: Vector3 = global_position - goal
	var temp: Vector3 = (_vel + omega * change) * delta
	_vel = (_vel - omega * temp) * e
	global_position = goal + (change + temp) * e
	# balanço de voo no modelo (não altera o ponto de seguimento)
	_body.position.y = sin(_t * 2.1) * hover_amp
	var hv := Vector3(_vel.x, 0.0, _vel.z)
	var look_dir: Vector3 = hv if hv.length() > 0.4 else (target.global_position - global_position if target else Vector3.BACK)
	if hold_point is Vector3 and hv.length() < 0.4:
		look_dir = Vector3(0, 0, -1)  # olhando para a parede/painel
	look_dir.y = 0.0
	if look_dir.length() > 0.01:
		var want: float = atan2(look_dir.x, look_dir.z)
		rotation.y = lerp_angle(rotation.y, want, clampf(delta * 4.0, 0.0, 1.0))
	var local_v: Vector3 = global_transform.basis.inverse() * _vel
	_body.rotation.x = lerpf(_body.rotation.x, clampf(local_v.z * 0.08, -0.3, 0.3), clampf(delta * 5.0, 0.0, 1.0))
	_body.rotation.z = lerpf(_body.rotation.z, clampf(-local_v.x * 0.08, -0.3, 0.3), clampf(delta * 5.0, 0.0, 1.0))
	_update_face(delta, local_v)


func _update_face(delta: float, local_v: Vector3) -> void:
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink = 1.0
		_blink_timer = randf_range(2.0, 5.0)
	_blink = maxf(0.0, _blink - delta * 7.0)
	face.set_shader_parameter("blink", _blink)
	face.set_shader_parameter("look_x", clampf(-local_v.x * 0.3, -1.0, 1.0))
