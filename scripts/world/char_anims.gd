class_name CharAnims
extends RefCounted
## Animações do esqueleto do Caio (Caio, inimigos humanos, lobby).
##
## CORREÇÃO (2026-12-09): a biblioteca `ual_anims.res` gravada na sessão do Caio v3 saiu com TODAS as chaves iguais
## (pose T parada: braços abertos e nada mexendo). Agora:
## - Idle/Walk/Run são as do próprio GLB (feitas por chaves, funcionando).
## - Da biblioteca só entra animação que mexe de verdade (`_is_static` descarta as quebradas). Se o retarget da
##   UAL for refeito certo, ela volta a valer sozinha.
## - As ações (Soco, Esquiva, Dano, Morte, Chute) e o Sprint são montados aqui por chaves (originais), a partir da pose do
##   Idle do próprio modelo. Eixos medidos no esqueleto: X local negativo leva braço/perna para a FRENTE; Z abre o
##   braço (direito +, esquerdo −); X positivo na coluna inclina para a frente.

const PATH := "res://assets/animations/ual_anims.res"
static var _lib: AnimationLibrary
static var _lib_checked: bool = false
static var _built: Dictionary = {}      ## prefixo do esqueleto -> {nome: Animation}


static func apply(model: Node) -> bool:
	if model == null:
		return false
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null or model.find_children("*", "Skeleton3D", true, false).is_empty():
		return false
	var lib: AnimationLibrary = ap.get_animation_library("")
	if lib == null:
		return false
	_load_lib()
	if _lib:
		for an: StringName in _lib.get_animation_list():
			var a := _lib.get_animation(an)
			if _is_static(a):
				continue
			if lib.has_animation(an):
				lib.remove_animation(an)
			lib.add_animation(an, a)
	if not lib.has_animation("Idle"):
		return false
	var made := _actions(lib)
	for an: String in made:
		if not lib.has_animation(an):
			lib.add_animation(an, made[an])
	for n: String in ["Idle", "Walk", "Run", "Sprint"]:
		if lib.has_animation(n):
			lib.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	return true


static func _load_lib() -> void:
	if _lib_checked:
		return
	_lib_checked = true
	if ResourceLoader.exists(PATH):
		_lib = load(PATH)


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
	# Soco / golpe: prepara (braço atrás, tronco gira), acerta (braço à frente), volta.
	out["Soco"] = _make(prefix, base, hips_pos, 0.8, [
		[0.0, {}],
		[0.22, {"upper_arm_R": Vector3(55, 0, 20), "forearm_R": Vector3(-70, 0, 0), "spine": Vector3(-6, -22, 0), "chest": Vector3(0, -12, 0),
			"upper_arm_L": Vector3(-25, 0, -10), "forearm_L": Vector3(-40, 0, 0)}],
		[0.36, {"upper_arm_R": Vector3(-95, 0, 8), "forearm_R": Vector3(-8, 0, 0), "spine": Vector3(12, 18, 0), "chest": Vector3(4, 10, 0),
			"upper_arm_L": Vector3(20, 0, -12), "forearm_L": Vector3(-50, 0, 0), "thigh_L": Vector3(-20, 0, 0), "shin_L": Vector3(15, 0, 0)}],
		[0.55, {"upper_arm_R": Vector3(-70, 0, 8), "forearm_R": Vector3(-20, 0, 0), "spine": Vector3(8, 10, 0)}],
		[0.8, {}],
	], {0.36: -0.05})
	# Esquiva: agacha encolhido e projeta o corpo (o PlayerController dá o impulso).
	out["Esquiva"] = _make(prefix, base, hips_pos, 0.7, [
		[0.0, {}],
		[0.12, {"spine": Vector3(40, 0, 0), "chest": Vector3(15, 0, 0), "head": Vector3(10, 0, 0),
			"thigh_L": Vector3(-75, 0, 0), "shin_L": Vector3(95, 0, 0), "thigh_R": Vector3(-55, 0, 0), "shin_R": Vector3(85, 0, 0),
			"upper_arm_L": Vector3(-60, 0, -15), "forearm_L": Vector3(-70, 0, 0), "upper_arm_R": Vector3(-60, 0, 15), "forearm_R": Vector3(-70, 0, 0)}],
		[0.42, {"spine": Vector3(35, 0, 0), "chest": Vector3(12, 0, 0),
			"thigh_L": Vector3(-60, 0, 0), "shin_L": Vector3(80, 0, 0), "thigh_R": Vector3(-70, 0, 0), "shin_R": Vector3(90, 0, 0),
			"upper_arm_L": Vector3(-50, 0, -20), "forearm_L": Vector3(-60, 0, 0), "upper_arm_R": Vector3(-50, 0, 20), "forearm_R": Vector3(-60, 0, 0)}],
		[0.7, {}],
	], {0.12: -0.38, 0.42: -0.34})
	# Dano: tranco para trás, cabeça e braços reagem.
	out["Dano"] = _make(prefix, base, hips_pos, 0.45, [
		[0.0, {}],
		[0.1, {"spine": Vector3(-16, 6, 0), "chest": Vector3(-8, 0, 0), "head": Vector3(-18, 0, 0),
			"upper_arm_L": Vector3(-20, 0, -25), "upper_arm_R": Vector3(-20, 0, 25), "forearm_L": Vector3(-40, 0, 0), "forearm_R": Vector3(-40, 0, 0)}],
		[0.45, {}],
	], {0.1: -0.04})
	# Morte: joelhos cedem e cai de costas; fica no chão.
	out["Morte"] = _make(prefix, base, hips_pos, 1.6, [
		[0.0, {}],
		[0.35, {"spine": Vector3(15, 0, 0), "head": Vector3(15, 0, 0), "thigh_L": Vector3(-40, 0, 0), "shin_L": Vector3(70, 0, 0),
			"thigh_R": Vector3(-35, 0, 0), "shin_R": Vector3(65, 0, 0), "upper_arm_L": Vector3(-10, 0, -20), "upper_arm_R": Vector3(-10, 0, 20)}],
		[0.9, {"hips": Vector3(-82, 0, 0), "spine": Vector3(-5, 0, 0), "head": Vector3(-20, 0, 0), "thigh_L": Vector3(-70, 0, 0), "shin_L": Vector3(40, 0, 0),
			"thigh_R": Vector3(-85, 0, 8), "shin_R": Vector3(20, 0, 0), "upper_arm_L": Vector3(-30, 0, -60), "upper_arm_R": Vector3(-20, 0, 70),
			"forearm_L": Vector3(-20, 0, 0), "forearm_R": Vector3(-10, 0, 0)}],
		[1.6, {"hips": Vector3(-88, 0, 0), "spine": Vector3(-3, 0, 0), "head": Vector3(-25, 8, 0), "thigh_L": Vector3(-80, 0, 0), "shin_L": Vector3(30, 0, 0),
			"thigh_R": Vector3(-90, 0, 8), "shin_R": Vector3(15, 0, 0), "upper_arm_L": Vector3(-30, 0, -70), "upper_arm_R": Vector3(-20, 0, 75),
			"forearm_L": Vector3(-15, 0, 0), "forearm_R": Vector3(-10, 0, 0)}],
	], {0.35: -0.25, 0.9: -0.78, 1.6: -0.8})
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
	if lib.has_animation("Run"):
		var sp := lib.get_animation("Run").duplicate() as Animation
		out["Sprint"] = sp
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
