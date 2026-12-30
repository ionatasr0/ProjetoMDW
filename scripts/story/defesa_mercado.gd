class_name DefesaMercado
extends Node3D
## "A luz chama": quando o Mercado acende, os infectados da rua vêm. 3 ondas pela porta.
## Preparo: barricar a porta (segura a onda) e ligar o fio do quadro na soleira (choque em quem pisa).
## Conhecimento vale tanto quanto força: com as duas coisas prontas a defesa fica bem mais fácil.

signal won

const WAVES := [
	["silente", "silente", "silente"],
	["corredor", "corredor", "silente"],
	["brutamontes", "corredor"],
]
const PREP := 26.0
const BARRICADE_HOLD := 9.0

var mission: MissaoMercado
var active: bool = false
var phase: String = ""                 ## preparo | onda | pausa
var wave: int = 0
var barricade: bool = false
var wired: int = 0                     ## cargas do choque na soleira
var alive: Array[Enemy] = []
var _t: float = 0.0
var _queue: Array = []
var _barr_node: Node3D
var _wire_node: MeshInstance3D
var _pound_t: float = 0.0


func door() -> Vector3:
	return MissaoMercado.INTERIOR + Vector3(0, 0.05, 4.7)


func start() -> void:
	if active:
		return
	active = true
	wave = 0
	_prep(PREP)
	AudioManager.set_music("tension", 2.0)
	Events.orion_say.emit("Caio… a luz vaza pela porta. Dá pra ver do porto. Eles vêm para cá. Barrica a porta e puxa um fio do quadro até a soleira!", "worried")
	mission.hud.toast("Prepare a defesa do Mercado", "quest")
	if not Game.get_flag("kit_da_defesa"):      # ninguém entra na primeira horda sem curativo
		Game.set_flag("kit_da_defesa")
		Game.inventory.add("bandagem", 3)
		mission.hud.toast("+3 Bandagem (caixa de socorro do Mercado)", "item")


func _prep(t: float) -> void:
	phase = "preparo"
	_t = t


func time_left() -> float:
	return maxf(0.0, _t)


func build_barricade() -> void:
	if barricade:
		return
	barricade = true
	mission.player.play_action("Empurrar", 1.2)
	AudioManager.play_sfx("wood_crack", door())
	if _barr_node == null:
		_barr_node = Node3D.new()
		add_child(_barr_node)
		_barr_node.global_position = door() + Vector3(0, 0, 0.1)
		var wood := StandardMaterial3D.new()
		wood.albedo_texture = load("res://assets/models/interiores/mercado_interior_madeira_velha.jpg")
		for i in 6:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(2.3 - 0.12 * (i % 2), 0.2, 0.06) if i < 4 else Vector3(0.14, 1.6, 0.08)
			mi.mesh = bm
			mi.material_override = Stylize.material_from(wood, 0.1, 0.2)
			_barr_node.add_child(mi)
			mi.position = Vector3(0.03 * (i % 3), 0.3 + i * 0.36, 0.0) if i < 4 else Vector3(-0.7 if i == 4 else 0.7, 0.8, -0.08)
			mi.rotation.z = [0.05, -0.08, 0.06, -0.04, 0.1, -0.12][i]
	_barr_node.visible = true


func wire_door() -> void:
	if wired > 0:
		return
	wired = 4
	mission.player.play_action("Consertar", 1.4, 1.2)
	AudioManager.play_sfx("spark", door())
	if _wire_node == null:
		_wire_node = MeshInstance3D.new()
		var im := BoxMesh.new()
		im.size = Vector3(1.9, 0.012, 0.36)
		_wire_node.mesh = im
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.45, 0.8, 1.0, 0.35)
		_wire_node.material_override = m
		add_child(_wire_node)
		_wire_node.global_position = door() + Vector3(0, 0.0, -0.75)
	_wire_node.visible = true
	Events.orion_say.emit("Metal molhado conduz: quem pisar na chapa fecha o circuito. Tu não pisa, tá?", "happy")


func _process(delta: float) -> void:
	if not active:
		return
	_t -= delta
	if _wire_node and _wire_node.visible:
		(_wire_node.material_override as StandardMaterial3D).albedo_color.a = 0.25 + 0.2 * randf()
	match phase:
		"preparo":
			if _t <= 0.0:
				_begin_wave()
		"onda":
			_tick_wave(delta)
		"pausa":
			if _t <= 0.0:
				wave += 1
				_begin_wave()


func _begin_wave() -> void:
	phase = "onda"
	_queue = WAVES[wave].duplicate()
	_t = BARRICADE_HOLD if barricade else 0.4
	_pound_t = 0.0
	mission.hud.show_combat_event("ONDA %d DE %d" % [wave + 1, WAVES.size()], Color(1.0, 0.6, 0.35))
	AudioManager.play_sfx("enemy_growl", door(), 2.0)
	if wave == WAVES.size() - 1:
		Events.orion_say.emit("Esse último é grande. Crosta na frente, nada nas costas. Contorna ele!", "worried")


func _tick_wave(delta: float) -> void:
	for e: Enemy in alive.duplicate():
		if not is_instance_valid(e) or e.is_dead():
			alive.erase(e)
			continue
		if e.global_position.y < MissaoMercado.INTERIOR.y - 1.5:      # rede de segurança: nunca trava a onda
			e.global_position = door() + Vector3(0, 0.1, -0.4)
			e.velocity = Vector3.ZERO
		e.last_seen = mission.player.global_position      # ninguém desiste no meio da invasão
		if e.state in ["repouso", "patrulha", "investigacao", "busca"]:
			e.state = "perseguicao"
		if wired > 0 and e.global_position.z < door().z - 0.35 and e.global_position.z > door().z - 1.25:
			_shock(e)
	if not _queue.is_empty():
		if barricade and _t > 0.0:
			_pound_t -= delta
			if _pound_t <= 0.0:
				_pound_t = randf_range(0.8, 1.5)
				AudioManager.play_sfx("build", door(), 1.0)
				_shake(0.05)
				if _barr_node:
					var tw := create_tween()
					tw.tween_property(_barr_node, "position:z", _barr_node.position.z - 0.07, 0.05)
					tw.tween_property(_barr_node, "position:z", _barr_node.position.z, 0.18)
		elif _t <= 0.0:
			if barricade:
				barricade = false
				_barr_node.visible = false
				AudioManager.play_sfx("wood_crack", door(), 4.0)
				_shake(0.16)
				mission.hud.toast("A barricada cedeu!", "warn")
			_spawn(str(_queue.pop_front()))
			_t = 1.7
	elif alive.is_empty():
		if wave >= WAVES.size() - 1:
			_win()
		else:
			phase = "pausa"
			_t = 7.0
			mission.hud.toast("Silêncio… vem mais. Dá tempo de refazer a barricada.", "info")


func _spawn(type: String) -> void:
	var e := Enemy.create(type, door() + Vector3(randf_range(-0.5, 0.5), 0.05, 0.1), [], "defesa_%d_%d" % [wave, _queue.size()])
	e.target = mission.player
	add_child(e)
	if type == "brutamontes":         # versão de estreia: menos vida, para ensinar a contornar
		e.max_hp *= 0.6
		e.hp = e.max_hp
	e.def = e.def.duplicate()          # invasão: ninguém foge
	e.def["flee_health"] = 0.0
	e.last_seen = mission.player.global_position
	e.state = "perseguicao"
	alive.append(e)


func _shock(e: Enemy) -> void:
	if e.has_meta("choque"):
		return
	e.set_meta("choque", true)
	wired -= 1
	AudioManager.play_sfx("spark", e.global_position, 3.0)
	_shake(0.08)
	e.add_posture(e.max_posture)
	e.take_hit(24.0, door())
	if wired <= 0 and _wire_node:
		_wire_node.visible = false


func _shake(a: float) -> void:
	var cam := get_viewport().get_camera_3d() as CameraRig
	if cam:
		cam.shake(a)


## O Caio caiu: a onda recomeça (o que já foi vencido continua vencido).
func retry() -> void:
	for e: Enemy in alive:
		if is_instance_valid(e):
			e.queue_free()
	alive.clear()
	_queue.clear()
	_prep(9.0)
	mission.hud.toast("Respire. Eles vão voltar.", "info")


func _win() -> void:
	active = false
	phase = ""
	AudioManager.play_sfx("bell")
	AudioManager.set_music("hope", 2.5)
	won.emit()
