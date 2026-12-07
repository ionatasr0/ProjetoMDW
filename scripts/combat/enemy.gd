class_name Enemy
extends CharacterBody3D
## Inimigo (LAB 04) com IA de estados: repouso, patrulha, investigação, alerta, perseguição, ataque, recuo, busca.
## Percepção: visão (alcance, campo de visão, linha de visão; pior à noite) e audição (Events.noise).
## A IA "pensa" a cada 0,2 s (1 s se longe do jogador); o movimento roda por quadro. Dados: enemies.json.

signal died(enemy: Enemy)

const MODELS := {
	"couracado":"res://assets/models/astra/couracado.glb",
	"silente": "res://assets/models/inimigos/silente.glb",
	"corredor": "res://assets/models/inimigos/corredor.glb",
	"brutamontes": "res://assets/models/inimigos/brutamontes.glb",
	"saqueador": "res://assets/models/inimigos/saqueador.glb",
	"drone": "res://assets/models/inimigos/drone.glb",
}
const BODY_SCALE := {"corredor": Vector3(0.9, 0.97, 0.9), "brutamontes": Vector3(1.32, 1.22, 1.32)}
const GROUP := "inimigo"

var ammo_budget := -1  ## Negative selects the original campaign behavior.
var type_id: String = "silente"
var spawn_id: String = ""
var def: Dictionary = {}
var hp: float = 60.0
var max_hp: float = 60.0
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
		CharAnims.apply(_model)
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if str(def.get("category", "")) == "infectado":
		_add_glowing_eyes(Color.from_string(str(def.get("eyes", "#9fd8d0")), Color(0.6, 0.9, 0.85)))
	_rotors = _model.find_child("Rotores", true, false) as Node3D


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
	for side: float in [1.0, -1.0]:
		var e := MeshInstance3D.new()
		e.mesh = sph
		e.material_override = mat
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.position = inv * Vector3(0.037 * side, 1.748, 0.112)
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
	_bar.visible = false


func is_dead() -> bool:
	return state == "morto"


func _set_state(s: String) -> void:
	if state == s:
		return
	var calm := state in ["repouso", "patrulha", "investigacao", "busca", ""]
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
			if sees and dist <= _reach() and (not _is_ranged() or _line_clear(tp)):
				_set_state("ataque")
			elif not sees and _state_t > 0.5 and _flat_dist(last_seen) < 1.2:
				_set_state("busca")
		"ataque":
			_move_to = null
			_face(tp)
			if dist > float(def.get("attack_range", 1.6)) + 0.6 or not sees:
				_set_state("perseguicao")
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
		add_child(_warn)
	_warn.visible = true
	var tw := create_tween()
	_warn.scale = Vector3.ONE * 0.6
	tw.tween_property(_warn, "scale", Vector3.ONE, t * 0.5)
	tw.tween_interval(t * 0.5)
	tw.tween_callback(func() -> void: _warn.visible = false)


func _target_hidden() -> bool:
	return target is PlayerController and MissaoMercado.is_inside(target.global_position) != MissaoMercado.is_inside(global_position)


func _is_ranged() -> bool:
	return bool(def.get("ranged", false)) and ammo_budget != 0


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _face(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05 and _model:
		_model.rotation.y = atan2(d.x, d.z)


# ------------------------------------------------------------------ ataque

func _attack() -> void:
	_attack_cd = float(def.get("attack_cooldown", 1.5))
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
	var reach := _reach() + 0.5
	var hit := _flat_dist(tp) <= reach and _line_clear(tp)   # parede no meio: o golpe não passa
	if is_staggered():
		hit = false
	if _is_ranged():
		if ammo_budget > 0:
			ammo_budget -= 1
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
func take_hit(amount: float, from: Vector3, knockback: float = 1.0) -> void:
	if is_dead():
		return
	hp = maxf(0.0, hp - amount)
	Events.enemy_damaged.emit(type_id, amount)
	_bar.visible = true
	_bar_fg.scale.x = hp / max_hp
	_bar_fg.position.x = -0.43 * (1.0 - hp / max_hp)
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


## Atordoado (golpe pesado, 3º golpe do combo, aparo): para de pensar e de atacar por `t` segundos.
func stagger(t: float) -> void:
	if is_dead():
		return
	_stagger_t = maxf(_stagger_t, t)
	_attack_cd = maxf(_attack_cd, t + 0.3)
	_move_to = null


func is_staggered() -> bool:
	return _stagger_t > 0.0


func _die() -> void:
	_set_state("morto")
	_move_to = null
	collision_layer = 0
	_bar.visible = false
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
	if _move_to != null and state not in ["ataque", "alerta", "repouso"] and _stagger_t <= 0.0:
		var to: Vector3 = (_move_to as Vector3) - global_position
		to.y = 0.0
		if to.length() > 0.3:
			hv = _steer(to.normalized(), delta) * _speed
			if _model:
				_model.rotation.y = lerp_angle(_model.rotation.y, atan2(hv.x, hv.z), clampf(8.0 * delta, 0.0, 1.0))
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
	if hv.length() > 0.5 and global_position.distance_to(before) < hv.length() * delta * 0.2 and _model:
		_knock = hv.normalized().rotated(Vector3.UP, PI * 0.5) * 2.0   # preso: desvia de lado
	_flash_t -= delta
	_action_t -= delta
	_update_anim(Vector2(hv.x, hv.z).length())


func _update_anim(spd: float) -> void:
	if _anim == null or state == "morto" or _action_t > 0.0:
		return
	var a := "Idle" if spd < 0.3 else ("Walk" if spd < 2.6 else "Run")
	if _anim.current_animation != a and _anim.has_animation(a):
		_anim.play(a, 0.2)
	_anim.speed_scale = 1.0 if a == "Idle" else clampf(spd / (1.4 if a == "Walk" else 4.0), 0.6, 1.5)


func _reach() -> float:
	return 1.6 if ammo_budget == 0 else float(def.get("attack_range",1.6))
