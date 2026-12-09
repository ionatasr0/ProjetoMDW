class_name CameraRig
extends Camera3D
## Câmera da referência do proprietário: perspectiva FOV 52°, inclinação 21°, giro -45° (rua em diagonal,
## fachadas visíveis), distância 12 m (8–18 por pinça). Publica a posição do jogador no global de shader
## `mdw_focus` (janela de visão).
##
## Visão para o mundo em setores (bloco 1):
## - Olhar à frente: o foco adianta na direção em que o Caio anda (vê o que vem pela rua).
## - Prédio no caminho: se algo sólido tapa o Caio, a câmera sobe um pouco (olha por cima dos telhados) e a
##   janela de visão aumenta (`mdw_see_boost`); volta ao normal sozinha quando libera.
## - Combate: com inimigos em cima, afasta um pouco e puxa o enquadramento para o meio da briga.

@export var yaw_deg: float = -45.0       ## como a referência: prédios do lado norte à esquerda, rua subindo à direita
@export var pitch_deg: float = 21.0
@export var distance: float = 12.0          ## referência do proprietário: jogador ≈ 1/6 da altura, céu no fundo
@export var min_distance: float = 8.0
@export var max_distance: float = 18.0
@export var follow_speed: float = 5.0
@export var zoom_speed: float = 8.0
@export var look_height: float = 1.8
@export var look_ahead: float = 2.2         ## metros à frente quando correndo
@export var occlusion_pitch: float = 17.0   ## graus a mais quando um prédio tapa o Caio
@export var combat_extra: float = 3.0       ## metros a mais de distância durante a briga
@export var combat_radius: float = 13.0

var target: Node3D = null
var smart: bool = true                      ## olhar à frente / desvio de prédio / enquadramento de combate
var _focus: Vector3 = Vector3.ZERO
var _dist_target: float
var _touches: Dictionary = {}               ## índice -> posição
var _pinch_start: float = 0.0
var _pinch_dist0: float = 0.0
var _lead: Vector3 = Vector3.ZERO
var _last_target: Vector3 = Vector3.ZERO
var _occl: float = 0.0                      ## 0..1 (suavizado)
var _occl_want: float = 0.0
var _occl_t: float = 0.0
var _fight: float = 0.0                     ## 0..1 (suavizado)
var _fight_center: Vector3 = Vector3.ZERO
var _fight_t: float = 0.0
var occluded: bool = false                  ## leitura para testes/HUD
var in_combat: bool = false


func _ready() -> void:
	fov = 52.0
	near = 0.5
	far = 220.0                             ## o bairro continua até a névoa
	_dist_target = distance
	if target:
		_focus = target.global_position
		_last_target = _focus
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
	if target:
		var tp := target.global_position
		if smart and delta > 0.0:
			_update_lead(tp, delta)
			_update_fight(tp, delta)
			_update_occlusion(tp, delta)
		var want := tp + _lead
		if _fight > 0.01:
			want = want.lerp(_fight_center, 0.3 * _fight)
		# amortecimento exponencial (independente do FPS)
		_focus = _focus.lerp(want, 1.0 - exp(-follow_speed * delta))
		RenderingServer.global_shader_parameter_set("mdw_focus", tp)
		RenderingServer.global_shader_parameter_set("mdw_see_boost", _occl * 0.9)
	var want_d := _dist_target + combat_extra * _fight
	distance = lerpf(distance, want_d, clampf(zoom_speed * delta, 0.0, 1.0))
	_apply()


## Olhar à frente: segue a velocidade do Caio (sem tremer quando ele para ou vira rápido).
func _update_lead(tp: Vector3, delta: float) -> void:
	var v := (tp - _last_target) / delta
	_last_target = tp
	v.y = 0.0
	if v.length() > 20.0:   # teletransporte: não "arrasta" a câmera
		v = Vector3.ZERO
	var want := v.limit_length(5.2) / 5.2 * look_ahead
	_lead = _lead.lerp(want, 1.0 - exp(-1.6 * delta))


## Briga por perto: inimigos que já viram o Caio num raio de `combat_radius`.
func _update_fight(tp: Vector3, delta: float) -> void:
	_fight_t -= delta
	if _fight_t <= 0.0:
		_fight_t = 0.2
		var sum := Vector3.ZERO
		var n := 0
		for node: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
			var e := node as Enemy
			if e == null or e.is_dead() or not (e.state in ["alerta", "perseguicao", "ataque", "cobertura", "cercar"]):
				continue
			if e.global_position.distance_to(tp) <= combat_radius:
				sum += e.global_position
				n += 1
		in_combat = n > 0
		if n > 0:
			_fight_center = (tp + sum / n) * 0.5
	_fight = move_toward(_fight, 1.0 if in_combat else 0.0, delta * (1.2 if in_combat else 0.5))


## Prédio entre a câmera e o Caio: raio do peito dele até a câmera (só cenário, camada 1).
func _update_occlusion(tp: Vector3, delta: float) -> void:
	_occl_t -= delta
	if _occl_t <= 0.0 and is_inside_tree():
		_occl_t = 0.12
		var from := tp + Vector3.UP * 1.3
		var to := global_position
		var q := PhysicsRayQueryParameters3D.create(from, from + (to - from) * 0.92)
		q.collision_mask = 1
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		occluded = not hit.is_empty() and (hit["position"] as Vector3).y > tp.y + 0.6
		_occl_want = 1.0 if occluded else 0.0
	_occl = move_toward(_occl, _occl_want, delta * (2.5 if _occl_want > _occl else 0.8))


## Pula direto para o alvo (ao entrar/sair de um interior), sem deslizar.
func snap() -> void:
	if target:
		_focus = target.global_position
		_last_target = _focus
		_lead = Vector3.ZERO
	_apply()


var _shake: float = 0.0

## Tremor curto (impacto). Fraco de propósito: não atrapalha a visão.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func current_pitch() -> float:
	return pitch_deg + occlusion_pitch * _occl


func _apply() -> void:
	var yaw: float = deg_to_rad(yaw_deg)
	var pitch: float = deg_to_rad(current_pitch())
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
