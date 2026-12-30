class_name CharAnims
extends RefCounted
## Animações do esqueleto do Caio (Caio, inimigos humanos, lobby).
##
## Biblioteca `assets/animations/ual.glb` (Universal Animation Library, Quaternius, CC0), adaptada ao nosso esqueleto por
## `tools/blender/build_animacoes.py`: Idle, Walk, Run, Sprint, Esquiva, Soco, Golpe (arma), Dano, Morte, Consertar, Pegar,
## Usar, Empurrar, Lanterna, Sentado, Levantar, Agachado, Mirar, Atirar. Infectados usam as versões Inf* (originais).
## O Chute continua montado aqui por chaves, a partir da pose do Idle.

const PATH := "res://assets/animations/ual.glb"
const INFECTED := {"Idle": "InfIdle", "Walk": "InfWalk", "Run": "InfRun", "Sprint": "InfRun", "Soco": "InfSoco"}
const LOOPS: Array[String] = ["Idle", "Walk", "Run", "Sprint", "Consertar", "Empurrar", "Lanterna", "Sentado", "Agachado", "Mirar"]
static var _lib: AnimationLibrary
static var _lib_checked: bool = false
static var _lib_hips: float = 0.95      ## altura do quadril no esqueleto da biblioteca
static var _built: Dictionary = {}      ## prefixo do esqueleto -> {nome: Animation}


static func apply(model: Node, infected: bool = false) -> bool:
	if model == null:
		return false
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if ap == null or sks.is_empty():
		return false
	# cópia própria: cada GLB divide a biblioteca entre instâncias, e aqui ela muda
	var shared: AnimationLibrary = ap.get_animation_library("")
	if shared == null:
		return false
	var lib := AnimationLibrary.new()
	for an: StringName in shared.get_animation_list():
		lib.add_animation(an, shared.get_animation(an))
	ap.remove_animation_library("")
	ap.add_animation_library("", lib)
	_load_lib()
	if _lib:
		var sk := sks[0] as Skeleton3D
		var hb := sk.find_bone("hips")
		var dy := sk.get_bone_rest(hb).origin.y - _lib_hips if hb >= 0 else 0.0
		for an: StringName in _lib.get_animation_list():
			var nm := String(an)
			if nm.begins_with("Inf"):
				continue
			var srcn: String = INFECTED.get(nm, nm) if infected else nm
			var a: Animation = _lib.get_animation(srcn if _lib.has_animation(srcn) else nm)
			if _is_static(a):
				continue
			if absf(dy) > 0.004:
				a = _shift_hips(a, dy)
			if lib.has_animation(an):
				lib.remove_animation(an)
			lib.add_animation(an, a)
	if not lib.has_animation("Idle"):
		return false
	var made := _actions(lib)
	for an: String in made:
		if not lib.has_animation(an):
			lib.add_animation(an, made[an])
	for n: String in LOOPS:
		if lib.has_animation(n):
			lib.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	return true


## Mesmo movimento num corpo mais alto ou mais baixo.
static func _shift_hips(a: Animation, dy: float) -> Animation:
	var out := a.duplicate(true) as Animation
	for i in out.get_track_count():
		if out.track_get_type(i) == Animation.TYPE_POSITION_3D and str(out.track_get_path(i)).ends_with(":hips"):
			for k in out.track_get_key_count(i):
				out.track_set_key_value(i, k, (out.track_get_key_value(i, k) as Vector3) + Vector3(0, dy, 0))
	return out


static func _load_lib() -> void:
	if _lib_checked:
		return
	_lib_checked = true
	if not ResourceLoader.exists(PATH):
		return
	var n: Node = (load(PATH) as PackedScene).instantiate()
	var ap := n.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var sks := n.find_children("*", "Skeleton3D", true, false)
	if ap and not sks.is_empty():
		_lib = ap.get_animation_library("")
		var sk := sks[0] as Skeleton3D
		_lib_hips = sk.get_bone_rest(sk.find_bone("hips")).origin.y
	n.free()


## Animação "parada": nenhuma trilha de rotação varia mais que 1° (retarget quebrado).
static func _is_static(a: Animation) -> bool:
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_ROTATION_3D or a.track_get_key_count(i) < 2:
			continue
		var q0: Quaternion = a.track_get_key_value(i, 0)
		for k in range(1, a.track_get_key_count(i)):
			if rad_to_deg(q0.angle_to(a.track_get_key_value(i, k))) > 1.0:
				return false
	return true


## Ações por chaves a partir da pose base (Idle, quadro 0) — guardadas por esqueleto.
static func _actions(lib: AnimationLibrary) -> Dictionary:
	var idle := lib.get_animation("Idle")
	var prefix := ""
	var base: Dictionary = {}
	var hips_pos := Vector3(0, 0.95, 0)
	for i in idle.get_track_count():
		var path := str(idle.track_get_path(i))
		prefix = path.get_slice(":", 0)
		var bone := path.get_slice(":", 1)
		if idle.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			base[bone] = idle.track_get_key_value(i, 0)
		elif idle.track_get_type(i) == Animation.TYPE_POSITION_3D and bone == "hips":
			hips_pos = idle.track_get_key_value(i, 0)
	if _built.has(prefix):
		return _built[prefix]
	var out := {}
	# Chute frontal: dobra o joelho, estica a perna à frente, tronco para trás, braços abrem para equilibrar.
	out["Chute"] = _make(prefix, base, hips_pos, 0.6, [
		[0.0, {}],
		[0.14, {"thigh_R": Vector3(-45, 0, 0), "shin_R": Vector3(95, 0, 0), "spine": Vector3(-6, 0, 0),
			"upper_arm_L": Vector3(-20, 0, -30), "upper_arm_R": Vector3(10, 0, 30), "forearm_L": Vector3(-50, 0, 0), "forearm_R": Vector3(-50, 0, 0)}],
		[0.24, {"thigh_R": Vector3(-92, 0, 0), "shin_R": Vector3(4, 0, 0), "spine": Vector3(-18, 0, 0), "chest": Vector3(-6, 0, 0),
			"thigh_L": Vector3(-8, 0, 0), "shin_L": Vector3(12, 0, 0),
			"upper_arm_L": Vector3(-10, 0, -45), "upper_arm_R": Vector3(20, 0, 45), "forearm_L": Vector3(-30, 0, 0), "forearm_R": Vector3(-30, 0, 0)}],
		[0.38, {"thigh_R": Vector3(-70, 0, 0), "shin_R": Vector3(30, 0, 0), "spine": Vector3(-10, 0, 0)}],
		[0.6, {}],
	], {0.24: -0.04})
	_built[prefix] = out
	return out


## Monta uma animação: chaves = [[tempo, {osso: graus XYZ em cima da pose base}], …]; hips_drop = {tempo: Δy}.
static func _make(prefix: String, base: Dictionary, hips_pos: Vector3, length: float, keys: Array, hips_drop: Dictionary = {}) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_NONE
	var bones: Dictionary = {}
	for k: Array in keys:
		for b: String in (k[1] as Dictionary):
			bones[b] = true
	for b: String in bones:
		if not base.has(b):
			continue
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, NodePath("%s:%s" % [prefix, b]))
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
		for k: Array in keys:
			var off: Vector3 = (k[1] as Dictionary).get(b, Vector3.ZERO)
			var q: Quaternion = base[b]
			q = q * Quaternion(Vector3.RIGHT, deg_to_rad(off.x)) * Quaternion(Vector3.UP, deg_to_rad(off.y)) * Quaternion(Vector3.BACK, deg_to_rad(off.z))
			a.rotation_track_insert_key(t, float(k[0]), q)
	if not hips_drop.is_empty():
		var tp := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(tp, NodePath("%s:hips" % prefix))
		a.position_track_insert_key(tp, 0.0, hips_pos)
		for tm: float in hips_drop:
			a.position_track_insert_key(tp, tm, hips_pos + Vector3(0, float(hips_drop[tm]), 0))
		if not hips_drop.has(length):
			a.position_track_insert_key(tp, length, hips_pos)
	return a
