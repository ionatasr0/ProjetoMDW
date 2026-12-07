class_name MissaoMercado
extends Node3D
## Primeira missão jogável: "Reativar o Mercado Público" (dados: quests.json → lab_mercado,
## machines.json → gerador_mercado). Usa os sistemas existentes: QuestSystem, Inventory,
## MachineRepair, Game (flags/estado do mundo) e SaveManager.
## Fluxo: encontrar Orion → coletar 5 componentes → Orion analisa o painel → reparar o
## gerador → luzes do mercado acendem.

const QUEST := "lab_mercado"
const MACHINE := "gerador_mercado"
const SAVE_SLOT := "slot1"
const CAIXA := "res://assets/models/props/caixa_item.glb"
const GERADOR := "res://assets/models/props/gerador.glb"
const PAINEL := "res://assets/models/props/painel_eletrico.glb"
const INTERACT_RANGE := 2.0
const INSULATION_PUZZLE := "isolante_gerador"
const POSTS_PUZZLE := "circuito_postes"
## LAB 03: pontos que o Orion pode analisar (conteúdo em data/knowledge/scan_targets.json).
const SCAN_SPOTS := {
	"carro_velho": Vector3(7.5, 0.8, 2.15),
	"placa_mercado": Vector3(9.0, 3.6, -6.3),
	"trepadeira_fachada": Vector3(13.8, 2.0, -6.3),
	"poste_rua": Vector3(-8.0, 1.2, -3.9),
	"calcada_pedras": Vector3(-4.0, 0.1, -5.0),
	"painel_eletrico": INTERIOR + Vector3(2.6, 1.45, -4.84),
	"caderno_marquise": Vector3(12.4, 4.7, -6.05),
}

## Posições no mundo (Godot). Mercado = prédio B (fachada em z = -6.5, x 2.5..15.5).
const ORION_REST := Vector3(4.6, 0.15, 4.8)
## Interior do Mercado Público: área separada (abaixo da rua), entrada pela porta da fachada.
const INTERIOR_GLB := "res://assets/models/interiores/mercado_interior.glb"
const INTERIOR := Vector3(0, -50, 0)
const DOOR_OUT := Vector3(9.0, 0.0, -5.6)          ## na calçada, diante da porta
const DOOR_IN := INTERIOR + Vector3(0, 0.05, 3.9)
const EXIT_SPOT := INTERIOR + Vector3(0, 0, 4.4)
const PANEL_POS := INTERIOR + Vector3(2.6, 1.45, -4.84)
const SOCKET_POS := INTERIOR + Vector3(1.2, 0.45, -4.86)
const GEN_POS := INTERIOR + Vector3(4.9, 0.0, -3.5)
const SETTLE_POS := INTERIOR + Vector3(1.6, 0.0, 0.8)
const SETTLEMENT_ID := "mercado_publico"
## LAB 05: bancadas do assentamento e pontos de desmanche (conteúdo em data/config/salvage.json).
const BANCADAS_GLB := "res://assets/models/props/bancadas.glb"
const OFICINA_POS := INTERIOR + Vector3(-3.4, 0.0, 3.7)
const ELETRONICA_POS := INTERIOR + Vector3(4.4, 0.0, 3.7)
const SALVAGE := {
	"sv_caixote_1": {"kind": "caixote", "pos": INTERIOR + Vector3(-6.2, 0.0, 2.9)},
	"sv_caixote_2": {"kind": "caixote", "pos": INTERIOR + Vector3(-5.2, 0.0, 3.3)},
	"sv_estante": {"kind": "estante", "pos": INTERIOR + Vector3(-6.0, 0.0, -1.2)},
	"sv_escritorio": {"kind": "escritorio", "pos": INTERIOR + Vector3(-2.6, 0.0, -4.3)},
	"sv_carro": {"kind": "carro_velho", "pos": Vector3(7.5, 0.0, 3.7)},
	"sv_sucata_1": {"kind": "sucata_rua", "pos": Vector3(-9.0, 0.0, -4.6)},
	"sv_sucata_2": {"kind": "sucata_rua", "pos": Vector3(13.5, 0.0, 4.6)},
}
const PICKUPS := {
	"pk_pe_cabra": {"item": "pe_de_cabra", "qty": 1, "pos": Vector3(3.2, 0.15, -4.8)},
	"pk_vela": {"item": "vela_ignicao", "qty": 1, "pos": INTERIOR + Vector3(-2.4, 0.0, -0.9)},
	"pk_fio1": {"item": "fio_cobre", "qty": 1, "pos": Vector3(-12.0, 0.15, -4.9)},
	"pk_fio2": {"item": "fio_cobre", "qty": 1, "pos": Vector3(0.6, 0.0, -9.5)},
	"pk_comb": {"item": "combustivel", "qty": 1, "pos": INTERIOR + Vector3(5.6, 0.0, 1.2)},
	"pk_chave": {"item": "chave_inglesa", "qty": 1, "pos": Vector3(-15.0, 0.15, 4.6)},
}

var player: PlayerController
var orion: OrionFollower
var hud: GameHUD
var env_root: Node3D
var _pickup_nodes: Dictionary = {}
var _busy: bool = false
var _current: String = ""
var _market_light: OmniLight3D
var _interior: Node3D
var _interior_lights: Array[OmniLight3D] = []
var _busy_plug: bool = false
var _station_meshes: Dictionary = {}
var _salvage_nodes: Dictionary = {}


func setup(p_player: PlayerController, p_orion: OrionFollower, p_hud: GameHUD, p_env: Node3D) -> void:
	player = p_player
	orion = p_orion
	hud = p_hud
	env_root = p_env
	_spawn_props()
	hud.interact_pressed.connect(interact)
	hud.save_pressed.connect(save_game)
	hud.load_pressed.connect(load_game)
	Events.quest_completed.connect(func(q: String) -> void:
		if q == QUEST:
			Events.orion_say.emit("Temos um lar. O Mercado Público é o nosso primeiro assentamento — quem vir a luz vai saber onde nos achar.", "happy"))
	apply_state()


func world_state() -> Dictionary:
	if not Game.world.has("cena_teste"):
		Game.world["cena_teste"] = {"picked": [], "player": []}
	return Game.world["cena_teste"]


## Reconstrói a cena a partir do estado salvo (novo jogo ou carregamento).
func apply_state() -> void:
	if not Game.quests.is_active(QUEST) and not Game.quests.is_completed(QUEST):
		Game.quests.start(QUEST)
		Events.orion_say.emit("…bateria… quase zero… alguém aí? Estou perto do carro velho…", "sad")
	var ws := world_state()
	for pid: String in PICKUPS:
		(_pickup_nodes[pid] as Node3D).visible = not (ws["picked"] as Array).has(pid)
	var pp: Array = ws.get("player", [])
	if pp.size() == 3:
		player.global_position = Vector3(float(pp[0]), float(pp[1]), float(pp[2]))
	if Game.get_flag("orion_ativo"):
		orion.wake()
		orion.global_position = player.global_position + Vector3(-1.0, 1.5, 1.0)
	elif Game.get_flag("orion_encontrado"):
		orion.sleep_at(player.global_position)   # vai nas costas do Caio (ver _process)
	else:
		orion.sleep_at(ORION_REST)
	_set_lights(Game.get_flag("luzes_mercado"))
	if not _station_meshes.is_empty():
		_refresh_stations()
	var cam := get_viewport().get_camera_3d() as CameraRig
	if cam:
		cam.snap()
	Game.quests.refresh_state_objectives()
	hud.refresh_quest()


func _spawn_interior() -> void:
	_interior = (load(INTERIOR_GLB) as PackedScene).instantiate()
	_interior.name = "MercadoInterior"
	add_child(_interior)
	_interior.global_position = INTERIOR
	Stylize.apply_tree(_interior, 0.12, 0.3)
	for lp: Vector3 in [Vector3(-4.0, 3.2, -1.0), Vector3(2.0, 3.2, -1.0), Vector3(0.0, 3.2, 2.6)]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.74, 0.45)
		l.omni_range = 6.0
		l.light_energy = 0.8
		_interior.add_child(l)
		l.position = lp
		_interior_lights.append(l)
	var d := DebrisScatter.new()
	d.name = "EntulhoInterior"
	d.seed_value = 77
	d.exclude = [[GEN_POS, 1.6], [SOCKET_POS, 1.2], [SETTLE_POS, 1.2], [DOOR_IN, 1.3], [PICKUPS["pk_vela"]["pos"], 1.0], [PICKUPS["pk_comb"]["pos"], 1.0]]
	var junk := {"Folhas": 2.0, "Papel": 3.0, "Jornal": 2.0, "Pedra_B": 1.5, "Reboco_Caido": 2.0, "Tijolo_Meio": 1.0, "Tabua": 0.8, "Lata": 1.0, "Garrafa": 1.0, "Saco_Lixo": 0.4}
	d.zones = [{"rect": Rect2(INTERIOR.x - 6.6, INTERIOR.z - 4.6, 13.2, 9.2), "count": 90, "items": junk, "scale": 1.2},
		{"rect": Rect2(INTERIOR.x - 6.7, INTERIOR.z - 4.7, 13.4, 0.6), "count": 30, "items": {"Reboco_Caido": 3.0, "Tijolo": 2.0, "Pedra_A": 1.0}, "tilt": 0.4, "scale": 1.3}]
	add_child(d)


func _spawn_props() -> void:
	_spawn_interior()
	_spawn_stations()
	var caixa: PackedScene = load(CAIXA)
	for pid: String in PICKUPS:
		var n := Node3D.new()
		n.name = pid
		add_child(n)
		n.global_position = PICKUPS[pid]["pos"]
		var m: Node3D = caixa.instantiate()
		m.rotation.y = randf() * TAU
		n.add_child(m)
		n.add_child(BlobShadow.make(0.7, 0.4))
		n.add_child(Scannable.make("item", str(PICKUPS[pid]["item"]), Vector3(0, 0.3, 0)))
		_pickup_nodes[pid] = n
	var gen: Node3D = (load(GERADOR) as PackedScene).instantiate()
	gen.name = "Gerador"
	add_child(gen)
	gen.global_position = GEN_POS
	gen.rotation.y = -0.4
	gen.add_child(BlobShadow.make(1.8, 0.5))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.15, 0.9, 0.75)
	cs.shape = box
	cs.position.y = 0.45
	body.add_child(cs)
	gen.add_child(body)
	gen.add_child(Scannable.make("machine", MACHINE, Vector3(0, 0.6, 0)))
	for tid: String in SCAN_SPOTS:
		add_child(Scannable.make("target", tid, SCAN_SPOTS[tid]))
	_spawn_notebook(SCAN_SPOTS["caderno_marquise"])
	var pan: Node3D = (load(PAINEL) as PackedScene).instantiate()
	pan.name = "Painel"
	add_child(pan)
	pan.global_position = PANEL_POS
	_market_light = OmniLight3D.new()
	_market_light.light_color = Color(1.0, 0.72, 0.4)
	_market_light.omni_range = 9.0
	_market_light.light_energy = 2.2
	_market_light.position = Vector3(9.0, 2.2, -4.8)
	add_child(_market_light)


## Caderno na marquise (só o Orion alcança). TEMPORÁRIO: caixa simples até existir o GLB.
func _spawn_notebook(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "CadernoMarquise"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.32, 0.06, 0.24)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.3, 0.16)
	mi.material_override = mat
	add_child(mi)
	mi.global_position = pos + Vector3(0, -0.1, 0)
	mi.rotation.y = 0.35


func _set_lights(on: bool) -> void:
	var mercado := env_root.find_child("LUZ_Mercado", true, false) as MeshInstance3D
	if mercado:
		mercado.visible = on
	var postes := env_root.find_child("LUZ_Postes", true, false) as MeshInstance3D
	if postes:
		postes.visible = on and Game.get_flag("postes_ligados")
	_market_light.visible = on
	for l in _interior_lights:
		l.visible = on


## Interações disponíveis perto do jogador: [id, rótulo, posição]
func _candidates() -> Array:
	var out: Array = []
	var ws := world_state()
	if not Game.get_flag("orion_encontrado") and not Game.get_flag("orion_ativo"):
		out.append(["orion", "Pegar o robô", ORION_REST])
	for pid: String in PICKUPS:
		if not (ws["picked"] as Array).has(pid):
			var it := str(PICKUPS[pid]["item"])
			out.append([pid, "Pegar: " + str(DB.items.get(it, {}).get("name", it)), PICKUPS[pid]["pos"]])
	if Game.get_flag("mercado_aberto"):
		out.append(["entrar", "Entrar no Mercado Público", DOOR_OUT])
	else:
		out.append(["porta", "Forçar a porta emperrada" if Game.inventory.has("pe_de_cabra") else "Porta emperrada", DOOR_OUT])
	out.append(["sair", "Sair para a rua", EXIT_SPOT])
	if not Game.is_machine_repaired(MACHINE):
		out.append(["gerador", "Reparar gerador", GEN_POS])
	elif is_carrying_orion():
		out.append(["tomada", "Ligar o Orion na tomada", _floor_of(SOCKET_POS) + Vector3(0, 0, 0.7)])
	if Game.get_flag("orion_ativo") and not Game.get_flag("painel_analisado"):
		out.append(["painel", "Orion analisa o quadro de força", _floor_of(PANEL_POS) + Vector3(0, 0, 0.7)])
	if Game.get_flag("luzes_mercado") and not Game.get_flag("postes_ligados"):
		out.append(["postes", "Religar os postes da rua (quadro)", _floor_of(PANEL_POS) + Vector3(-0.9, 0, 0.7)])
	if Game.get_flag("luzes_mercado") and not Game.get_flag("assentamento_fundado"):
		out.append(["assentamento", "Escolher o lugar do assentamento", SETTLE_POS])
	_station_candidates(out)
	return out


static func _floor_of(p: Vector3) -> Vector3:
	return Vector3(p.x, INTERIOR.y if p.y < -20.0 else 0.0, p.z)


static func is_inside(p: Vector3) -> bool:
	return p.y < -20.0


func is_carrying_orion() -> bool:
	return Game.get_flag("orion_encontrado") and not Game.get_flag("orion_ativo") and not _busy_plug


func _process(delta: float) -> void:
	if player == null:
		return
	if is_carrying_orion() and player.model:   # o Caio leva o Orion nas costas, por cima da mochila
		orion.global_transform = player.model.global_transform * Transform3D(Basis(Vector3(1, 0, 0), -0.25), Vector3(0, 1.2, -0.42))
	_refresh_current()
	hud.objective_pos = next_objective_position()
	for pid: String in _pickup_nodes:
		var n: Node3D = _pickup_nodes[pid]
		if n.visible:
			var m: Node3D = n.get_child(0)
			m.position.y = 0.08 + sin(Time.get_ticks_msec() * 0.003 + n.position.x) * 0.06
			m.rotation.y += delta * 0.8


func _refresh_current() -> void:
	var best := ""
	var best_label := ""
	var best_d := INTERACT_RANGE
	var p := player.global_position
	for c: Array in _candidates():
		var cp: Vector3 = c[2]
		if is_inside(cp) != is_inside(p):
			continue
		var d := Vector2(p.x - cp.x, p.z - cp.z).length()
		if d < best_d:
			best_d = d
			best = c[0]
			best_label = c[1]
	_current = best
	hud.set_action("" if _busy else best_label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		interact()


func next_objective_position() -> Variant:
	var t: Variant = _objective_target()
	if t is Vector3 and player and is_inside(t as Vector3) != is_inside(player.global_position):
		return EXIT_SPOT if is_inside(player.global_position) else DOOR_OUT
	return t


func _objective_target() -> Variant:
	var ws := world_state()
	if not Game.get_flag("orion_encontrado") and not Game.get_flag("orion_ativo"):
		return ORION_REST
	if not (ws["picked"] as Array).has("pk_pe_cabra"):
		return PICKUPS["pk_pe_cabra"]["pos"]
	if not Game.get_flag("mercado_aberto"):
		return DOOR_OUT
	for pid: String in PICKUPS:
		if not (ws["picked"] as Array).has(pid):
			return PICKUPS[pid]["pos"]
	if not Game.is_machine_repaired(MACHINE):
		return GEN_POS
	if not Game.get_flag("orion_ativo"):
		return SOCKET_POS
	if not Game.get_flag("painel_analisado"):
		return PANEL_POS
	if not Game.get_flag("assentamento_fundado"):
		return SETTLE_POS
	return null


func interact() -> void:
	_refresh_current()
	if _busy or _current == "":
		return
	match _current:
		"orion":
			_take_orion()
		"porta":
			_force_door()
		"entrar":
			teleport(DOOR_IN)
		"sair":
			teleport(DOOR_OUT + Vector3(0, 0.1, 0.5))
		"tomada":
			_plug_orion()
		_ when _current.begins_with("montar:"):
			build_station(_current.substr(7))
		_ when _current.begins_with("usar:"):
			use_station(_current.substr(5))
		_ when _current.begins_with("sv_"):
			salvage(_current)
		"assentamento":
			_choose_settlement()
		"painel":
			_analyze_panel()
		"gerador":
			_repair_generator()
		"postes":
			_open_posts_puzzle()
		_:
			_pick(_current)


func _take_orion() -> void:
	Game.set_flag("orion_encontrado")
	Events.orion_say.emit("…obrigado… bateria em 2%… me leve a uma tomada… o mercado ali… tem gerador…", "sad")
	Game.quests.refresh_state_objectives()


func _force_door() -> void:
	if not Game.inventory.has("pe_de_cabra"):
		Events.toast("A porta está emperrada. Procure algo para fazer alavanca.", "info")
		return
	_busy = true
	AudioManager.play_sfx("repair")
	await get_tree().create_timer(1.0).timeout
	Game.set_flag("mercado_aberto")
	Events.toast("A porta cedeu com um rangido.", "quest")
	Game.quests.refresh_state_objectives()
	_busy = false
	teleport(DOOR_IN)


## Entra ou sai do interior (o interior é uma área separada; a câmera pula junto).
func teleport(pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	if Game.get_flag("orion_ativo"):
		orion.global_position = pos + Vector3(-1.0, 1.5, 1.0)
	var cam := get_viewport().get_camera_3d() as CameraRig
	if cam:
		cam.snap()
	if is_inside(pos):
		Events.toast("Mercado Público — Vila do Trapiche, 1931", "info")


func _plug_orion() -> void:
	_busy = true
	_busy_plug = true
	orion.sleep_at(_floor_of(SOCKET_POS) + Vector3(0, 0.15, 0.35))
	Events.toast("Orion conectado na tomada. Carregando…", "info")
	await get_tree().create_timer(2.4).timeout
	Game.set_flag("orion_ativo")
	_busy_plug = false
	orion.wake()
	orion.global_position = _floor_of(SOCKET_POS) + Vector3(0, 1.3, 0.6)
	Events.orion_say.emit("Bateria cheia! Sistema… online. Eu sou o Orion. Minha memória está voltando — deixa eu ver esse quadro de força.", "happy")
	Game.quests.refresh_state_objectives()
	_busy = false


func _choose_settlement() -> void:
	hud.show_choice("Onde fundar o assentamento?",
		"Um assentamento é onde os sobreviventes moram, plantam e guardam o que encontram. Novos lugares aparecem conforme você explora a cidade.",
		[{"label": "Mercado Público", "desc": "Central, paredes grossas, gerador funcionando.", "enabled": true},
		{"label": "Outros lugares", "desc": "Explore a Vila do Trapiche para descobrir.", "enabled": false}],
		func(i: int) -> void:
			if i == 0:
				found_settlement())


func found_settlement() -> void:
	if not Game.settlement.has("mercado_publico"):
		Game.settlement.create("mercado_publico", "Mercado Público", "trapiche")
	Game.set_flag("assentamento_fundado")
	Events.toast("Assentamento fundado: Mercado Público", "quest")
	Game.quests.refresh_state_objectives()


func _pick(pid: String) -> void:
	var d: Dictionary = PICKUPS[pid]
	var left: int = Game.inventory.add(str(d["item"]), int(d["qty"]))
	if left > 0:
		Events.toast("Mochila cheia!", "warn")
		return
	(world_state()["picked"] as Array).append(pid)
	(_pickup_nodes[pid] as Node3D).visible = false
	Events.toast("+%d %s" % [int(d["qty"]), str(DB.items.get(str(d["item"]), {}).get("name", d["item"]))], "item")
	Game.quests.refresh_state_objectives()


func _components_ready() -> bool:
	var req: Dictionary = MachineRepair.def(MACHINE).get("components", {})
	var st := Game.machine_state(MACHINE)
	var installed: Dictionary = st.get("installed", {})
	for k: String in req:
		if Game.inventory.count(k) + int(installed.get(k, 0)) < int(req[k]):
			return false
	return Game.inventory.has("chave_inglesa")


func _analyze_panel() -> void:
	if not Game.get_flag("orion_ativo"):
		Events.toast("Só o Orion entende esse quadro. Ligue-o primeiro.", "info")
		return
	_busy = true
	orion.hold_point = PANEL_POS + Vector3(0, 0.25, 0.9)
	orion.set_expression(6)
	Events.orion_say.emit("Analisando o quadro de força… disjuntores, barramento, aterramento…", "curious")
	await get_tree().create_timer(2.6).timeout
	Events.scanned.emit("machine", "painel_mercado")
	Game.set_flag("painel_analisado")
	orion.set_expression(1)
	orion.hold_point = null
	_set_lights(true)
	Game.set_flag("luzes_mercado")
	Events.orion_say.emit("Religuei os disjuntores do salão. Luz! Este lugar dá um bom abrigo… e tem um quadro separado para os postes da rua.", "happy")
	Game.quests.refresh_state_objectives()
	_busy = false


func _repair_generator() -> void:
	if not MachineRepair.is_diagnosed(MACHINE):
		MachineRepair.diagnose(MACHINE)   # o Caio olha de perto: vela gasta, fios podres, tanque seco
	if not Game.get_flag(str(DB.puzzles[INSULATION_PUZZLE].get("flag", ""))):
		var pz := hud.open_puzzle(INSULATION_PUZZLE)
		if pz:
			Events.toast("A fiação está descascada: isole os fios antes da partida.", "warn")
			pz.finished.connect(func(id: String, ok: bool) -> void:
				if ok and id == INSULATION_PUZZLE:
					_repair_generator(), CONNECT_ONE_SHOT)
		return
	MachineRepair.install_components(MACHINE)
	var reason := MachineRepair.block_reason(MACHINE)
	if reason != "":
		Events.toast(reason, "warn")
		return
	_busy = true
	if MachineRepair.repair(MACHINE):
		await get_tree().create_timer(1.2).timeout
		Events.toast("O gerador pegou! Há energia nas tomadas do mercado.", "quest")
	_busy = false


func _open_posts_puzzle() -> void:
	var pz := hud.open_puzzle(POSTS_PUZZLE)
	if pz == null:
		return
	if not Game.knowledge.is_discovered("document", "caderno_eletricista"):
		Events.orion_say.emit("Um quadro separado só para os postes… alguém deve ter anotado como ligá-lo.", "curious")
	pz.finished.connect(func(id: String, ok: bool) -> void:
		if ok and id == POSTS_PUZZLE:
			_set_lights(Game.get_flag("energia_mercado"))
			Events.toast("Os postes da rua acenderam.", "quest"), CONNECT_ONE_SHOT)


# ------------------------------------------------------------------ LAB 05: bancadas e desmanche

## Estações do assentamento (estruturas de data/config/structures.json) e onde ficam no mercado.
func _stations() -> Array:
	return [["oficina", "bancada", OFICINA_POS, "Oficina"], ["bancada_eletronica", "eletronica", ELETRONICA_POS, "Bancada_Eletronica"]]


func _spawn_stations() -> void:
	var glb: Node = (load(BANCADAS_GLB) as PackedScene).instantiate()
	var meshes := {}
	for n: Node in glb.find_children("*", "MeshInstance3D", true, false):
		meshes[String(n.name)] = (n as MeshInstance3D).mesh
	glb.free()
	for st: Array in _stations():
		for variant: String in ["Mesa_Quebrada", str(st[3])]:
			var mi := MeshInstance3D.new()
			mi.name = "%s_%s" % [st[0], variant]
			mi.mesh = meshes[variant]
			add_child(mi)
			mi.global_position = st[2]
			Stylize.apply_tree(mi, 0.15, 0.3)
			_station_meshes[mi.name] = mi
	# montes de sucata na rua (visual com peças do entulho)
	var ent: Node = (load(DebrisScatter.GLB) as PackedScene).instantiate()
	for sid: String in SALVAGE:
		if str(SALVAGE[sid]["kind"]) != "sucata_rua":
			continue
		var pile := Node3D.new()
		pile.name = sid
		add_child(pile)
		pile.global_position = SALVAGE[sid]["pos"]
		var k := 0
		for nm: String in ["Pneu", "Lata", "Concreto_Quebrado", "Asfalto_Lasca", "Lixeira_Tombada"]:
			var src := ent.find_child(nm, true, false) as MeshInstance3D
			if src:
				var mi := MeshInstance3D.new()
				mi.mesh = src.mesh
				pile.add_child(mi)
				mi.position = Vector3(cos(k * 1.7) * 0.35, 0, sin(k * 1.7) * 0.35)
				mi.rotation.y = k * 1.1
				k += 1
		Stylize.apply_tree(pile, 0.15, 0.3)
		_salvage_nodes[sid] = pile
	ent.free()
	_refresh_stations()


func _refresh_stations() -> void:
	var sid := SETTLEMENT_ID
	for st: Array in _stations():
		var built: bool = Game.settlement.has(sid) and Game.settlement.is_built(sid, str(st[0]))
		var broken: MeshInstance3D = _station_meshes.get("%s_Mesa_Quebrada" % st[0])
		var full: MeshInstance3D = _station_meshes.get("%s_%s" % [st[0], st[3]])
		if broken:
			broken.visible = not built
		if full:
			full.visible = built
	var ws := world_state()
	for sid2: String in _salvage_nodes:
		(_salvage_nodes[sid2] as Node3D).visible = not (ws.get("salvaged", []) as Array).has(sid2)


func _station_candidates(out: Array) -> void:
	if not Game.settlement.has(SETTLEMENT_ID):
		return
	for st: Array in _stations():
		var sname := str(DB.structures.get(str(st[0]), {}).get("name", st[0]))
		var spot: Vector3 = (st[2] as Vector3) + Vector3(0, 0, -0.9)
		if Game.settlement.is_built(SETTLEMENT_ID, str(st[0])):
			out.append(["usar:" + str(st[0]), "Usar: " + sname, spot])
		else:
			var req: Array = DB.structures.get(str(st[0]), {}).get("requires", [])
			var ok := true
			for r in req:
				ok = ok and Game.settlement.is_built(SETTLEMENT_ID, str(r))
			if ok:
				out.append(["montar:" + str(st[0]), "Montar: " + sname, spot])
	var ws := world_state()
	for sid: String in SALVAGE:
		if (ws.get("salvaged", []) as Array).has(sid):
			continue
		var d: Dictionary = DB.salvage.get(str(SALVAGE[sid]["kind"]), {})
		var tool := str(d.get("tool", ""))
		var lbl := "Desmontar: " + str(d.get("name", sid))
		if tool != "" and not Game.inventory.has(tool):
			lbl += " (precisa de " + DB.item_name(tool) + ")"
		out.append([sid, lbl, SALVAGE[sid]["pos"]])


func build_station(structure: String) -> bool:
	var reason := Game.settlement.build_block_reason(SETTLEMENT_ID, structure, Game.inventory, Game.knowledge)
	if reason != "":
		Events.toast(reason, "warn")
		return false
	Game.settlement.build(SETTLEMENT_ID, structure, Game.inventory, Game.knowledge)
	AudioManager.play_sfx("repair")
	Events.toast("Montado: " + str(DB.structures[structure].get("name", structure)), "quest")
	if Game.get_flag("orion_ativo"):
		Events.orion_say.emit("Agora sim! Com uma bancada dá para fabricar, consertar e pesquisar. Me chama quando quiser estudar alguma coisa nela.", "happy")
	_refresh_stations()
	return true


func use_station(structure: String) -> void:
	hud.open_crafting(str(DB.structures.get(structure, {}).get("station", "bancada")))


## Desmanche: caixotes, estantes, gavetas, carro velho e montes de sucata viram material.
func salvage(sid: String) -> bool:
	var ws := world_state()
	if not ws.has("salvaged"):
		ws["salvaged"] = []
	if (ws["salvaged"] as Array).has(sid):
		return false
	var d: Dictionary = DB.salvage.get(str(SALVAGE[sid]["kind"]), {})
	var tool := str(d.get("tool", ""))
	if tool != "" and not Game.inventory.has(tool):
		Events.toast("Precisa de %s para desmontar isso." % DB.item_name(tool), "info")
		return false
	_busy = true
	AudioManager.play_sfx("repair")
	await get_tree().create_timer(float(d.get("time", 1.0))).timeout
	var got: PackedStringArray = []
	var loot: Dictionary = d.get("loot", {})
	for it: String in loot:
		var left := Game.inventory.add(it, int(loot[it]))
		if left > 0:
			Game.drop_to_storage(it, left)
		got.append("%s ×%d" % [DB.item_name(it), int(loot[it])])
	(ws["salvaged"] as Array).append(sid)
	if str(d.get("blueprint", "")) != "":
		Game.unlock_blueprint(str(d["blueprint"]))
	Events.salvaged.emit(str(SALVAGE[sid]["kind"]))
	Events.toast("Achou: " + ", ".join(got), "info")
	_refresh_stations()
	_busy = false
	return true


func save_game() -> void:
	var p := player.global_position
	world_state()["player"] = [p.x, p.y, p.z]
	if SaveManager.save_game(SAVE_SLOT):
		Events.toast("Jogo salvo.", "info")
	else:
		Events.toast("Falha ao salvar: " + SaveManager.last_error, "warn")


func load_game() -> void:
	if not SaveManager.has_save(SAVE_SLOT):
		Events.toast("Nenhum jogo salvo ainda.", "warn")
		return
	if SaveManager.load_game(SAVE_SLOT):
		get_tree().reload_current_scene()
	else:
		Events.toast("Falha ao carregar: " + SaveManager.last_error, "warn")
