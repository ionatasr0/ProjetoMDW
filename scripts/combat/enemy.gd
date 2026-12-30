class_name Enemy
extends CharacterBody3D
## Inimigo (LAB 04) com IA de estados: repouso, patrulha, investigação, alerta, perseguição, ataque, recuo, busca.
## Percepção: visão (alcance, campo de visão, linha de visão; pior à noite) e audição (Events.noise).
## A IA "pensa" a cada 0,2 s (1 s se longe do jogador); o movimento roda por quadro. Dados: enemies.json.
##
## Combate em grupo (mundo semiaberto, hordas): só `max_attackers()` inimigos corpo a corpo batem no Caio ao mesmo
## tempo ("vez de atacar"); os outros CERCAM em volta, rodando e esperando a vez (briga justa e legível).
## Golpes especiais por tipo (dados): "lunge" (bote do corredor) e "charge" (investida do casca-grossa, com faixa
## de aviso no chão; se bater numa parede fica tonto e de costas expostas). "armor_front" reduz dano pela frente.

signal died(enemy: Enemy)
signal posture_broken(enemy: Enemy)

const MODELS := {
	"silente": "res://assets/models/inimigos/silente.glb",
	"corredor": "res://assets/models/inimigos/corredor.glb",
	"brutamontes": "res://assets/models/inimigos/brutamontes.glb",
	"saqueador": "res://assets/models/inimigos/saqueador.glb",
	"drone": "res://assets/models/inimigos/drone.glb",
}
const BODY_SCALE := {"corredor": Vector3(0.9, 0.97, 0.9), "brutamontes": Vector3(1.32, 1.22, 1.32)}
const GROUP := "inimigo"

var type_id: String = "silente"
var spawn_id: String = ""
var def: Dictionary = {}
var hp: float = 60.0
var max_hp: float = 60.0
## Postura (Sekiro/Elden Ring): cada golpe enche; cheia = QUEBRADO (atordoado, leva golpe de misericórdia).
var posture: float = 0.0
var max_posture: float = 45.0
var broken_t: float = 0.0
var _posture_idle: float = 0.0
var _pbar_fg: MeshInstance3D
var state: String = "repouso"
var home: Vector3 = Vector3.ZERO
var patrol: Array = []                ## pontos de patrulha (Vector3)
var target: Node3D = null             ## o jogador
var last_seen: Vector3 = Vector3.ZERO
var think_every: float = 0.2
var rng := RandomNumberGenerator.new()

var _think_t: float = 0.0
var _state_t: float = 0.0             ## tempo no estado atual
var _attack_cd: float = 0.0
var _move_to: Variant = null          ## Vector3 ou null
var _speed: float = 0.0
var _patrol_i: int = 0
var _knock: Vector3 = Vector3.ZERO
var _model: Node3D
var _anim: AnimationPlayer
var _rotors: Node3D
var _bar: Node3D
var _bar_fg: MeshInstance3D
var _flash_t: float = 0.0
var _gravity: float = 9.8
var flying: bool = false
var _action_t: float = 0.0
var _stagger_t: float = 0.0
var _avoid: Vector3 = Vector3.ZERO      ## desvio de obstáculo em curso
var _avoid_t: float = 0.0
var cover_point: Variant = null         ## Vector3 da cobertura escolhida (atiradores feridos)
const ALLY_CALL_RANGE := 16.0
const WINDUP_MELEE := 0.5          ## tempo de aviso antes do golpe (justo para esquivar/aparar)
const WINDUP_RANGED := 0.4
var telegraphing: bool = false
var _warn: Label3D
const FEELER := 1.3
const SURROUND_RADIUS := 3.4
const LUNGE_SPEED := 9.5
const CHARGE_SPEED := 11.0
const CHARGE_WINDUP := 0.8
static var _eye_pos: Dictionary = {}     ## data/characters/eyes.json (posição dos olhos por corpo)
static var _tokens: Array = []          ## inimigos com a vez de atacar (corpo a corpo)
var _orbit_sign: float = 1.0
var _special_cd: float = 2.0
var _rush_t: float = 0.0                ## bote/investida em curso
var _rush_v: Vector3 = Vector3.ZERO
var _rush_kind: String = ""
var _rush_hit: bool = false
var _flash_mats: Array = []             ## ShaderMaterials do corpo (brilho no impacto)
var _lane: MeshInstance3D               ## faixa de aviso da investida


static func create(p_type: String, pos: Vector3, p_patrol: Array = [], p_spawn_id: String = "") -> Enemy:
	var e := Enemy.new()
	e.type_id = p_type
	e.spawn_id = p_spawn_id
	e.home = pos
	e.patrol = p_patrol
	e.position = pos
	e.name = "Inimigo_" + (p_spawn_id if p_spawn_id != "" else p_type)
	return e


func _ready() -> void:
	add_to_group(GROUP)
	rng.seed = hash(spawn_id + type_id)
	def = DB.enemies.get(type_id, {})
	max_hp = float(def.get("health", 60)) * float(Game.difficulty.get("enemy_health", 1.0))
	hp = max_hp
	max_posture = CombatLogic.tune_in("posture", type_id, CombatLogic.tune_in("posture", "default", 45.0))
	flying = str(def.get("body", "human")) == "drone"
	collision_layer = 1 << 2
	collision_mask = 1 | (1 << 1)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32 if not flying else 0.35
	cap.height = 1.7 if not flying else 0.7
	col.shape = cap
	col.position.y = cap.height * 0.5 if not flying else 0.0
	add_child(col)
	_build_model()
	_build_bar()
	var sc := Scannable.make("enemy", type_id, Vector3(0, 1.2 if not flying else 0.0, 0))
	add_child(sc)
	Events.noise.connect(_on_noise)
	if flying:
		position.y = maxf(position.y, 2.6)
	_set_state("patrulha" if not patrol.is_empty() else "repouso")


func _build_model() -> void:
	var path: String = MODELS.get(type_id, MODELS["silente"])
	_model = (load(path) as PackedScene).instantiate()
	add_child(_model)
	if BODY_SCALE.has(type_id):
		_model.scale = BODY_SCALE[type_id]
	Stylize.apply_tree(_model, 0.3, 0.25)
	if not flying:
		_model.add_child(BlobShadow.make(0.55, 0.45))
	if not flying:
		CharAnims.apply(_model, str(def.get("category", "")) == "infectado")
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if str(def.get("category", "")) == "infectado":
		_add_glowing_eyes(Color.from_string(str(def.get("eyes", "#9fd8d0")), Color(0.6, 0.9, 0.85)))
	_rotors = _model.find_child("Rotores", true, false) as Node3D
	for n: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(si)
			if m is ShaderMaterial and (m as ShaderMaterial).shader == Stylize.SHADER:
				_flash_mats.append(m)


## Olhos que brilham (infectados): duas esferas emissivas presas ao osso da cabeça; o glow do ambiente faz o halo.
func _add_glowing_eyes(col: Color) -> void:
	var sk: Skeleton3D = null
	for n in _model.find_children("*", "Skeleton3D", true, false):
		sk = n as Skeleton3D
	if sk == null:
		return
	var bi := sk.find_bone("head")
	if bi < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_idx = bi
	sk.add_child(att)
	var inv := sk.get_bone_global_rest(bi).affine_inverse()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 4.0
	var sph := SphereMesh.new()
	sph.radius = 0.018
	sph.height = 0.026
	sph.radial_segments = 8
	sph.rings = 4
	if _eye_pos.is_empty():
		var js: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/characters/eyes.json"))
		_eye_pos = js if js is Dictionary else {"silente": [0.03, 1.65, 0.12]}
	var ep: Array = _eye_pos.get(type_id, _eye_pos["silente"])
	sph.radius = 0.0085
	sph.height = 0.014
	for side: float in [1.0, -1.0]:
		var e := MeshInstance3D.new()
		e.mesh = sph
		e.material_override = mat
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.position = inv * Vector3(float(ep[0]) * side, float(ep[1]), float(ep[2]) + 0.009)
		att.add_child(e)


func _build_bar() -> void:
	_bar = Node3D.new()
	_bar.position.y = 2.15 if not flying else 0.6
	add_child(_bar)
	for k in 2:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 0.09) if k == 0 else Vector2(0.86, 0.06)
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_color = Color(0.08, 0.06, 0.05) if k == 0 else Color(0.85, 0.22, 0.16)
		m.render_priority = k
		m.no_depth_test = true
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bar.add_child(mi)
		if k == 1:
			_bar_fg = mi
	# postura: faixa amarela fina logo abaixo da vida
	for k in 2:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 0.06) if k == 0 else Vector2(0.86, 0.035)
		mi.mesh = q
		mi.position.y = -0.1
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_color = Color(0.08, 0.06, 0.05) if k == 0 else Color(1.0, 0.8, 0.2)
		m.render_priority = k
		m.no_depth_test = true
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bar.add_child(mi)
		if k == 1:
			_pbar_fg = mi
	_bar.visible = false
	_update_bars()


func _update_bars() -> void:
	if _bar_fg == null:
		return
	_bar_fg.scale.x = maxf(hp / max_hp, 0.001)
	_bar_fg.position.x = -0.43 * (1.0 - hp / max_hp)
	var pr := clampf(posture / max_posture, 0.0, 1.0)
	_pbar_fg.scale.x = maxf(pr, 0.001)
	_pbar_fg.position.x = -0.43 * (1.0 - pr)
	_pbar_fg.get_parent().get_child(_pbar_fg.get_index() - 1).visible = pr > 0.01 or broken_t > 0.0
	_pbar_fg.visible = pr > 0.01 or broken_t > 0.0
	var m := _pbar_fg.material_override as StandardMaterial3D
	m.albedo_color = Color(1.0, 0.95, 0.85) if broken_t > 0.0 else Color(1.0, 0.8, 0.2).lerp(Color(1.0, 0.45, 0.15), pr)


func is_broken() -> bool:
	return broken_t > 0.0 and not is_dead()


## Soma postura; cheia → quebra.
func add_posture(v: float) -> void:
	if is_dead() or broken_t > 0.0 or v <= 0.0:
		return
	posture = minf(max_posture, posture + v)
	_posture_idle = 0.0
	if posture >= max_posture:
		_break_posture()
	_update_bars()


func _break_posture() -> void:
	CaixaPreta.marca("  postura quebrada: %s" % type_id)
	var t := CombatLogic.tune_in("posture", "broken_time", 2.6)
	broken_t = t
	stagger(t)
	release_token()
	telegraphing = false
	if _anim and not flying and _anim.has_animation("Dano"):
		_anim.play("Dano", 0.05)
		_anim.speed_scale = 0.6
		_action_t = t
	if _model:   # cambaleia: o corpo cai para trás e fica curvado
		var tw := create_tween()
		tw.tween_property(_model, "rotation:x", -0.35, 0.15)
		tw.tween_property(_model, "rotation:x", -0.18, t - 0.3)
		tw.tween_property(_model, "rotation:x", 0.0, 0.15)
	_ensure_warn()
	_warn.scale = Vector3.ONE
	_warn.text = "QUEBRADO"
	_warn.font_size = 54
	_warn.modulate = Color(1.0, 0.95, 0.8)
	_warn.visible = true
	get_tree().create_timer(t).timeout.connect(func() -> void:
		if is_instance_valid(_warn) and broken_t <= 0.05:
			_warn.visible = false)
	AudioManager.play_sfx("hit")
	posture_broken.emit(self)


func is_dead() -> bool:
	return state == "morto"


func _set_state(s: String) -> void:
	if state == s:
		return
	var calm := state in ["repouso", "patrulha", "investigacao", "busca", ""]
	if state == "ataque" and s != "ataque":
		release_token()
	state = s
	_state_t = 0.0
	if calm and s == "alerta":
		_call_allies()


## Comunicação: humanos gritam e passam a ÚLTIMA posição vista do Caio para aliados por perto (não a atual);
## infectados soltam um guincho — quem ouvir vem ver de onde veio o som.
func _call_allies() -> void:
	if not is_inside_tree() or flying:
		return
	var cat := str(def.get("category", ""))
	if cat == "humano":
		for n: Node in get_tree().get_nodes_in_group(GROUP):
			var e := n as Enemy
			if e == null or e == self or e.is_dead() or str(e.def.get("category", "")) != "humano":
				continue
			if e.global_position.distance_to(global_position) <= ALLY_CALL_RANGE and e.state in ["repouso", "patrulha", "busca"]:
				e.last_seen = last_seen
				e._set_state("investigacao")
	elif cat == "infectado":
		Events.noise.emit(global_position, 9.0)


# ------------------------------------------------------------------ percepção

func can_see(p: Vector3) -> bool:
	var to := p - global_position
	var dist := Vector2(to.x, to.z).length()
	var sight := float(def.get("sight", 10.0)) * (0.6 if Game.is_night() else 1.0)
	if dist > sight:
		return false
	var fwd := _forward()
	var fov := float(def.get("fov", 110.0))
	if fov < 359.0 and dist > 1.5:
		var ang := rad_to_deg(fwd.angle_to(Vector3(to.x, 0, to.z).normalized()))
		if ang > fov * 0.5:
			return false
	return _line_clear(p)


func _line_clear(p: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 1.5 if not flying else 0.0, 0)
	var q := PhysicsRayQueryParameters3D.create(from, p + Vector3(0, 1.2, 0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return space.intersect_ray(q).is_empty()


func _on_noise(pos: Vector3, radius: float) -> void:
	if is_dead() or state in ["alerta", "perseguicao", "ataque", "recuo", "cobertura"]:
		return
	var hear := float(def.get("hearing", 10.0)) / 10.0
	if pos.distance_to(global_position) <= radius * hear:
		last_seen = pos
		_set_state("investigacao")


func _forward() -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, _model.rotation.y) if _model else Vector3.BACK


# ------------------------------------------------------------------ cérebro (0,2 s)

func think() -> void:
	if is_dead():
		return
	var tp := target.global_position if target else Vector3(9999, 0, 9999)
	var dist := Vector2(tp.x - global_position.x, tp.z - global_position.z).length()
	var sees := target != null and can_see(tp) and not _target_hidden()
	if sees:
		last_seen = tp
	var walk := float(def.get("speed_walk", 1.2))
	var run := float(def.get("speed_run", 3.5))
	var flee := float(def.get("flee_health", 0.0))
	if flee > 0.0 and hp <= max_hp * flee and state != "recuo" and _state_t > 0.0:
		_set_state("recuo")
	match state:
		"repouso":
			_move_to = null
			if sees:
				_set_state("alerta")
			elif _state_t > 6.0 and not patrol.is_empty():
				_set_state("patrulha")
		"patrulha":
			_speed = walk
			if sees:
				_set_state("alerta")
			elif patrol.is_empty():
				_set_state("repouso")
			else:
				var pt: Vector3 = patrol[_patrol_i % patrol.size()]
				_move_to = pt
				if _flat_dist(pt) < 0.6:
					_patrol_i += 1
					if rng.randf() < 0.3:
						_set_state("repouso")
		"investigacao":
			_speed = walk * 1.3
			_move_to = last_seen
			if sees:
				_set_state("alerta")
			elif _flat_dist(last_seen) < 1.0 or _state_t > 8.0:
				_set_state("busca")
		"alerta":
			_move_to = null
			_face(last_seen)
			if _state_t > 0.6:
				_set_state("perseguicao" if sees else "busca")
		"cobertura":
			_speed = run
			if cover_point == null:
				_set_state("perseguicao")
			else:
				_move_to = cover_point
				if _flat_dist(cover_point as Vector3) < 0.7:
					_move_to = null
					_face(tp)
					if _state_t > 2.5:   # sai da cobertura para atirar
						cover_point = null
						_set_state("perseguicao")
		"perseguicao":
			_speed = run
			_move_to = last_seen
			if _is_ranged() and str(def.get("category", "")) == "humano" and hp < max_hp * 0.6 and cover_point == null and _state_t > 0.3:
				cover_point = find_cover(tp)
				if cover_point != null:
					_set_state("cobertura")
			if sees and _try_special(tp, dist):
				pass
			elif sees and dist <= float(def.get("attack_range", 1.6)) and (not _is_ranged() or _line_clear(tp)):
				if _is_ranged() or take_token():
					_set_state("ataque")
				else:
					_set_state("cercar")
			elif sees and not _is_ranged() and dist <= SURROUND_RADIUS + 1.5 and not has_token() and not _token_free():
				_set_state("cercar")
			elif not sees and _state_t > 0.5 and _flat_dist(last_seen) < 1.2:
				_set_state("busca")
		"cercar":
			# espera a vez rodando em volta do Caio, a uma distância segura (dá para ver todos na tela)
			_speed = walk * 1.5
			if not sees and _state_t > 1.0:
				_set_state("busca")
			elif take_token():
				_set_state("perseguicao")
			else:
				var away := global_position - tp
				away.y = 0.0
				if away.length() < 0.1:
					away = Vector3.BACK
				if rng.randf() < 0.04:
					_orbit_sign = -_orbit_sign
				var ang := atan2(away.x, away.z) + _orbit_sign * 0.55
				_move_to = tp + Vector3(sin(ang), 0, cos(ang)) * SURROUND_RADIUS
				if dist > SURROUND_RADIUS + 4.0:
					_set_state("perseguicao")
		"ataque":
			_move_to = null
			_face(tp)
			if dist > float(def.get("attack_range", 1.6)) + 0.6 or not sees:
				_set_state("perseguicao")
			elif _try_special(tp, dist):
				pass
			elif _attack_cd <= 0.0:
				_attack()
		"recuo":
			_speed = run
			var away := (global_position - tp)
			away.y = 0.0
			_move_to = global_position + away.normalized() * 4.0
			if _state_t > 4.0:
				_set_state("busca")
		"busca":
			_speed = walk
			if sees:
				_set_state("alerta")
			elif _state_t > 7.0:
				_set_state("patrulha" if not patrol.is_empty() else "repouso")
			elif _move_to == null or _flat_dist(_move_to as Vector3) < 0.8:
				_move_to = last_seen + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))


# ------------------------------------------------------------------ vez de atacar (hordas)

## Quantos batem ao mesmo tempo (dificuldade pode mudar: "attackers").
static func max_attackers() -> int:
	return int(Game.difficulty.get("attackers", 2)) if Game else 2


static func _clean_tokens() -> void:
	_tokens = _tokens.filter(func(e: Variant) -> bool:
		return is_instance_valid(e) and not (e as Enemy).is_dead() and (e as Enemy).is_inside_tree())


func has_token() -> bool:
	return _tokens.has(self)


func _token_free() -> bool:
	_clean_tokens()
	return _tokens.size() < max_attackers()


func take_token() -> bool:
	if _is_ranged() or flying:
		return true
	_clean_tokens()
	if _tokens.has(self):
		return true
	if _tokens.size() >= max_attackers():
		return false
	_tokens.append(self)
	return true


func release_token() -> void:
	_tokens.erase(self)


func _exit_tree() -> void:
	release_token()


static func attackers_now() -> int:
	_clean_tokens()
	return _tokens.size()


# ------------------------------------------------------------------ golpes especiais

## Bote (corredor) e investida (casca-grossa). true = começou um especial.
func _try_special(tp: Vector3, dist: float) -> bool:
	if _special_cd > 0.0 or _rush_t > 0.0 or telegraphing or is_staggered() or flying:
		return false
	if bool(def.get("charge", false)) and dist >= 5.0 and dist <= 12.0 and _line_clear(tp):
		_start_rush("charge", tp, CHARGE_WINDUP)
		return true
	if bool(def.get("lunge", false)) and dist >= 2.6 and dist <= 5.5 and _line_clear(tp) and take_token():
		_start_rush("lunge", tp, 0.35)
		return true
	return false


func _start_rush(kind: String, tp: Vector3, windup: float) -> void:
	_rush_kind = kind
	_special_cd = 7.0 if kind == "charge" else 3.5
	_attack_cd = maxf(_attack_cd, windup + 0.6)
	_face(tp)
	_move_to = null
	telegraphing = true
	_show_telegraph(windup)
	var dir := tp - global_position
	dir.y = 0.0
	dir = dir.normalized()
	if kind == "charge":
		_show_lane(dir, windup)
	if _model:
		var tw := create_tween()
		tw.tween_property(_model, "position", -_forward() * 0.25, windup * 0.9)
		tw.tween_property(_model, "position", Vector3.ZERO, 0.1)
	await get_tree().create_timer(windup).timeout
	telegraphing = false
	if is_dead() or is_staggered() or not is_inside_tree():
		_rush_kind = ""
		return
	# investida segue em linha reta (dá para desviar); o bote corrige a mira um pouco
	if kind == "lunge" and target:
		var d2 := target.global_position - global_position
		d2.y = 0.0
		dir = dir.slerp(d2.normalized(), 0.5).normalized()
	_rush_v = dir * (CHARGE_SPEED if kind == "charge" else LUNGE_SPEED)
	_rush_t = 1.1 if kind == "charge" else 0.35
	_rush_hit = false
	if _anim and _anim.has_animation("Run"):
		_anim.play("Run", 0.05)
		_anim.speed_scale = 1.6
		_action_t = _rush_t
	AudioManager.play_sfx("hit")


## Faixa vermelha no chão mostrando por onde a investida vai passar.
func _show_lane(dir: Vector3, t: float) -> void:
	if _lane == null:
		_lane = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.6, 12.0)
		q.orientation = PlaneMesh.FACE_Y
		_lane.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.25, 0.12, 0.38)
		_lane.material_override = m
		_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lane.top_level = true
		add_child(_lane)
	_lane.visible = true
	_lane.global_position = global_position + dir * 6.0 + Vector3(0, 0.2, 0)
	_lane.global_rotation = Vector3(0, atan2(dir.x, dir.z), 0)
	get_tree().create_timer(t + 0.4).timeout.connect(func() -> void:
		if is_instance_valid(_lane):
			_lane.visible = false)


func _tick_rush(delta: float) -> Vector3:
	_rush_t -= delta
	if target and not _rush_hit:
		var d := _flat_dist(target.global_position)
		if d <= (1.5 if _rush_kind == "charge" else 1.25):
			_rush_hit = true
			var mult := 1.6 if _rush_kind == "charge" else 1.0
			if target.has_method("receive_hit"):
				target.call("receive_hit", CombatLogic.damage_to_player(def) * mult, self)
			if _rush_kind == "lunge":
				_rush_t = 0.0
	if _rush_t <= 0.0:
		_end_rush(false)
	return _rush_v


func _end_rush(hit_wall: bool) -> void:
	_rush_t = 0.0
	_rush_v = Vector3.ZERO
	if _rush_kind == "lunge":
		release_token()
	if hit_wall and _rush_kind == "charge":
		stagger(1.6)                 # bateu na parede: tonto e de costas expostas
		if _model:
			var tw := create_tween()
			tw.tween_property(_model, "rotation:x", -0.25, 0.1)
			tw.tween_property(_model, "rotation:x", 0.0, 0.4)
		Events.noise.emit(global_position, 8.0)
	_rush_kind = ""


func is_rushing() -> bool:
	return _rush_t > 0.0


## Cobertura: ponto a até 6 m de onde a linha até o Caio fica bloqueada por algo sólido.
func find_cover(threat: Vector3) -> Variant:
	if not is_inside_tree():
		return null
	var space := get_world_3d().direct_space_state
	var best: Variant = null
	var best_d := INF
	for i in 12:
		var a := TAU * i / 12.0
		for r: float in [2.5, 4.5, 6.0]:
			var p := global_position + Vector3(cos(a), 0, sin(a)) * r
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), threat + Vector3(0, 1.0, 0))
			q.collision_mask = 1
			q.exclude = [get_rid()]
			if space.intersect_ray(q).is_empty():
				continue
			var q2 := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.8, 0), p + Vector3(0, 0.8, 0))
			q2.collision_mask = 1
			q2.exclude = [get_rid()]
			if not space.intersect_ray(q2).is_empty():
				continue   # não dá para chegar em linha reta
			var d := p.distance_to(global_position)
			if d < best_d:
				best_d = d
				best = p
	return best


## Navegação: antenas à frente; se houver parede/carro/árvore, escolhe o desvio livre mais próximo do rumo.
func _steer(dir: Vector3, delta: float) -> Vector3:
	if flying or not is_inside_tree():
		return dir
	_avoid_t -= delta
	if _avoid_t > 0.0:
		return _avoid
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 0.6, 0)
	if _ray_free(space, from, dir):
		return dir
	for ang: float in [0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
		var d2 := dir.rotated(Vector3.UP, ang)
		if _ray_free(space, from, d2):
			_avoid = d2
			_avoid_t = 0.35
			return d2
	return dir


func _ray_free(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * FEELER)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return space.intersect_ray(q).is_empty()


## Aviso visual do ataque: "!" laranja sobre a cabeça durante a preparação.
func _show_telegraph(t: float) -> void:
	_ensure_warn()
	if broken_t > 0.0:
		return
	_warn.text = "!"
	_warn.font_size = 96
	_warn.modulate = Color(1.0, 0.55, 0.1)
	_warn.visible = true
	var tw := create_tween()
	_warn.scale = Vector3.ONE * 0.6
	tw.tween_property(_warn, "scale", Vector3.ONE, t * 0.5)
	tw.tween_interval(t * 0.5)
	tw.tween_callback(func() -> void:
		if broken_t <= 0.0:
			_warn.visible = false)


func _ensure_warn() -> void:
	if _warn == null:
		_warn = Label3D.new()
		_warn.text = "!"
		_warn.font_size = 96
		_warn.pixel_size = 0.006
		_warn.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_warn.no_depth_test = true
		_warn.modulate = Color(1.0, 0.55, 0.1)
		_warn.outline_size = 12
		_warn.position.y = 2.45 if not flying else 0.9
		_warn.visible = false
		add_child(_warn)


func _target_hidden() -> bool:
	return target is PlayerController and MissaoMercado.is_inside(target.global_position) != MissaoMercado.is_inside(global_position)


func _is_ranged() -> bool:
	return bool(def.get("ranged", false))


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _face(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05 and _model:
		_model.rotation.y = atan2(d.x, d.z)


# ------------------------------------------------------------------ ataque

func _attack() -> void:
	_attack_cd = float(def.get("attack_cooldown", 1.5))
	CaixaPreta.marca("%s ataca" % type_id)
	if _anim and not flying and not bool(def.get("ranged", false)) and _anim.has_animation("Soco"):
		_anim.play("Soco", 0.08)
		_anim.speed_scale = 1.3
		_action_t = 0.6
	var windup := WINDUP_MELEE if not _is_ranged() else WINDUP_RANGED
	telegraphing = true
	_show_telegraph(windup)
	if _model:   # aviso: recua o corpo na preparação, depois avança no golpe
		var tw := create_tween()
		tw.tween_property(_model, "position", -_forward() * 0.15, windup * 0.8)
		tw.tween_property(_model, "position", _forward() * 0.35, 0.1)
		tw.tween_property(_model, "position", Vector3.ZERO, 0.2)
	await get_tree().create_timer(windup).timeout
	telegraphing = false
	if is_dead() or target == null:
		return
	var tp := target.global_position
	var reach := float(def.get("attack_range", 1.6)) + 0.5
	if target.has_method("attack_incoming") and not _is_ranged():   # esquiva perfeita: o Caio fica sabendo do golpe
		target.call("attack_incoming", self, _flat_dist(tp) <= reach + 1.6)
	var hit := _flat_dist(tp) <= reach and _line_clear(tp)   # parede no meio: o golpe não passa
	if is_staggered():
		hit = false
	if _is_ranged():
		hit = hit and _line_clear(tp) and rng.randf() < 0.7
		_tracer(tp + Vector3(0, 1.1, 0))
		Events.noise.emit(global_position, 10.0)
	if hit and target.has_method("receive_hit"):
		target.call("receive_hit", CombatLogic.damage_to_player(def), self)


func _tracer(to: Vector3) -> void:
	var im := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.8, 0.4)
	mi.material_override = m
	get_tree().current_scene.add_child(mi)
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	im.surface_add_vertex(global_position + Vector3(0, 1.3 if not flying else 0.0, 0))
	im.surface_add_vertex(to)
	im.surface_end()
	get_tree().create_timer(0.08).timeout.connect(mi.queue_free)


# ------------------------------------------------------------------ dano e morte

## Recebe um golpe. from: posição de quem bateu (empurra para longe).
func take_hit(amount: float, from: Vector3, knockback: float = 1.0, posture_dmg: float = -1.0) -> void:
	if is_dead():
		return
	var af := float(def.get("armor_front", 0.0))
	if af > 0.0:
		var to_from := from - global_position
		to_from.y = 0.0
		if to_from.length() > 0.05 and _forward().dot(to_from.normalized()) > 0.35:
			amount *= 1.0 - af        # crostas na frente: contorne e bata pelas costas
	hp = maxf(0.0, hp - amount)
	_flash()
	Events.enemy_damaged.emit(type_id, amount)
	_bar.visible = true
	if hp > 0.0:
		add_posture(amount * CombatLogic.tune_in("posture", "light", 1.0) if posture_dmg < 0.0 else posture_dmg)
	_update_bars()
	_flash_t = 0.12
	if _anim and not flying and hp > 0.0 and _anim.has_animation("Dano"):
		_anim.play("Dano", 0.05)      # reação ao impacto
		_anim.speed_scale = 1.5
		_action_t = 0.3
	var away := global_position - from
	away.y = 0.0
	_knock = away.normalized() * knockback * 2.0
	last_seen = from
	if state in ["repouso", "patrulha", "investigacao", "busca"]:
		_set_state("alerta")
	if hp <= 0.0:
		_die()


## Brilho curto no corpo (lê o acerto mesmo no meio da horda).
func _flash() -> void:
	for m: ShaderMaterial in _flash_mats:
		m.set_shader_parameter("emission_color", Vector3(0.75, 0.62, 0.5))
	get_tree().create_timer(0.09).timeout.connect(func() -> void:
		for m: ShaderMaterial in _flash_mats:
			m.set_shader_parameter("emission_color", Vector3.ZERO))


## Barra de vida à mostra (alvo do Caio).
func show_bar(on: bool) -> void:
	if _bar and not is_dead():
		_bar.visible = on or hp < max_hp


## Atordoado (golpe pesado, 3º golpe do combo, aparo): para de pensar e de atacar por `t` segundos.
func stagger(t: float) -> void:
	if is_dead():
		return
	_stagger_t = maxf(_stagger_t, t)
	_attack_cd = maxf(_attack_cd, t + 0.3)
	_move_to = null
	if _rush_t > 0.0:
		_end_rush(false)


func is_staggered() -> bool:
	return _stagger_t > 0.0


func _die() -> void:
	CaixaPreta.marca("morreu %s" % type_id)
	release_token()
	_rush_t = 0.0
	_set_state("morto")
	_move_to = null
	collision_layer = 0
	_bar.visible = false
	if _warn:
		_warn.visible = false
	broken_t = 0.0
	remove_from_group(GROUP)
	var drops := CombatLogic.roll_drops(def, rng)
	var got: PackedStringArray = []
	for it: String in drops:
		var left := Game.inventory.add(it, int(drops[it]))
		if left > 0:
			Game.drop_to_storage(it, left)
		got.append("%s ×%d" % [DB.item_name(it), int(drops[it])])
	Game.party.give_xp(int(def.get("xp", 15)))
	Events.enemy_killed.emit(type_id)
	if not got.is_empty():
		Events.toast("Saque: " + ", ".join(got), "info")
	var tw := create_tween()
	if _anim and _anim.has_animation("Morte"):
		_anim.speed_scale = 1.2
		_anim.play("Morte", 0.1)      # queda animada (CC0, Universal Animation Library)
		tw.tween_interval(1.4)
	elif _anim:
		_anim.stop()
	if flying:
		tw.tween_property(self, "position:y", 0.2, 0.6)
	elif _anim == null or not _anim.has_animation("Morte"):
		tw.tween_property(_model, "rotation:x", -PI * 0.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(6.0)
	tw.tween_property(_model, "position:y", -1.0, 1.5)
	tw.tween_callback(queue_free)
	died.emit(self)


# ------------------------------------------------------------------ quadro a quadro

func _physics_process(delta: float) -> void:
	if is_dead():
		return
	_attack_cd -= delta
	_special_cd -= delta
	if broken_t > 0.0:
		broken_t -= delta
		if broken_t <= 0.0:
			posture = 0.0
			_update_bars()
	elif posture > 0.0:
		_posture_idle += delta
		if _posture_idle > CombatLogic.tune_in("posture", "regen_delay", 2.5):
			posture = maxf(0.0, posture - max_posture * CombatLogic.tune_in("posture", "regen_per_s", 0.18) * delta)
			_update_bars()
	_state_t += delta
	_think_t -= delta
	_stagger_t -= delta
	if _stagger_t > 0.0:
		_think_t = maxf(_think_t, 0.05)
	elif _think_t <= 0.0:
		var far := target != null and global_position.distance_to(target.global_position) > 35.0
		_think_t = 1.0 if far else think_every
		think()
	var hv := Vector3.ZERO
	var rushing := _rush_t > 0.0
	if rushing:
		hv = _tick_rush(delta)
	elif _move_to != null and state not in ["ataque", "alerta", "repouso"] and _stagger_t <= 0.0:
		var to: Vector3 = _nav_goal(_move_to as Vector3, delta) - global_position
		to.y = 0.0
		if to.length() > 0.3:
			hv = _steer(to.normalized(), delta) * _speed
			if _model:
				var face_to := atan2(hv.x, hv.z)
				if state == "cercar" and target:   # anda de lado olhando para o Caio
					var tt := target.global_position - global_position
					face_to = atan2(tt.x, tt.z)
				_model.rotation.y = lerp_angle(_model.rotation.y, face_to, clampf(8.0 * delta, 0.0, 1.0))
	hv += _knock
	_knock = _knock.move_toward(Vector3.ZERO, 12.0 * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	if flying:
		var hover := home.y if home.y > 1.0 else home.y + 2.6
		velocity.y = (hover - global_position.y) * 2.0
		if _rotors:
			_rotors.rotate_y(30.0 * delta)
	elif not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = -0.5
	var before := global_position
	move_and_slide()
	if rushing and _rush_kind == "charge" and get_slide_collision_count() > 0:
		for i in get_slide_collision_count():
			var col := get_slide_collision(i)
			if absf(col.get_normal().y) < 0.5 and col.get_collider() is StaticBody3D:
				_end_rush(true)
				break
	if not rushing and hv.length() > 0.5 and global_position.distance_to(before) < hv.length() * delta * 0.2 and _model:
		_knock = hv.normalized().rotated(Vector3.UP, PI * 0.5) * 2.0   # preso: desvia de lado
	_flash_t -= delta
	_action_t -= delta
	_update_anim(Vector2(hv.x, hv.z).length())


## Em lugar fechado (Mercado), contorna obstáculos pelo mapa de caminhos; na rua segue reto com as antenas.
var _nav_t: float = 0.0
var _nav_next: Variant = null

func _nav_goal(goal: Vector3, delta: float) -> Vector3:
	if flying or global_position.y > -20.0:
		return goal
	_nav_t -= delta
	if _nav_t <= 0.0:
		_nav_t = 0.25
		_nav_next = null
		var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, goal, true)
		for i in range(1, path.size() - 1):
			if Vector2(path[i].x - global_position.x, path[i].z - global_position.z).length() > 0.45:
				_nav_next = path[i]
				break
	return _nav_next if _nav_next is Vector3 else goal


func _update_anim(spd: float) -> void:
	if _anim == null or state == "morto" or _action_t > 0.0:
		return
	var a := "Idle" if spd < 0.3 else ("Walk" if spd < 2.6 else "Run")
	if _anim.current_animation != a and _anim.has_animation(a):
		_anim.play(a, 0.2)
	_anim.speed_scale = 1.0 if a == "Idle" else clampf(spd / (1.4 if a == "Walk" else 4.0), 0.6, 1.5)
