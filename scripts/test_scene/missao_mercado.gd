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
	"painel_eletrico": Vector3(7.75, 1.45, -6.32),
	"caderno_marquise": Vector3(12.4, 4.7, -6.05),
}

## Posições no mundo (Godot). Mercado = prédio B (fachada em z = -6.5, x 2.5..15.5).
const ORION_REST := Vector3(4.6, 0.15, 4.8)
const PANEL_POS := Vector3(7.75, 1.45, -6.32)
const GEN_POS := Vector3(17.2, 0.0, -7.6)
const PICKUPS := {
	"pk_vela": {"item": "vela_ignicao", "qty": 1, "pos": Vector3(10.6, 0.0, 1.0)},
	"pk_fio1": {"item": "fio_cobre", "qty": 1, "pos": Vector3(-12.0, 0.15, -4.9)},
	"pk_fio2": {"item": "fio_cobre", "qty": 1, "pos": Vector3(0.6, 0.0, -9.5)},
	"pk_comb": {"item": "combustivel", "qty": 1, "pos": Vector3(15.6, 0.0, 3.4)},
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
			Events.orion_say.emit("Luz! O mercado voltou a respirar. As pessoas vão ver isso de longe.", "happy"))
	apply_state()


func world_state() -> Dictionary:
	if not Game.world.has("cena_teste"):
		Game.world["cena_teste"] = {"picked": [], "player": []}
	return Game.world["cena_teste"]


## Reconstrói a cena a partir do estado salvo (novo jogo ou carregamento).
func apply_state() -> void:
	if not Game.quests.is_active(QUEST) and not Game.quests.is_completed(QUEST):
		Game.quests.start(QUEST)
		Events.orion_say.emit("…sinal fraco… alguém aí? Estou perto do carro velho…", "sad")
	var ws := world_state()
	for pid: String in PICKUPS:
		(_pickup_nodes[pid] as Node3D).visible = not (ws["picked"] as Array).has(pid)
	var pp: Array = ws.get("player", [])
	if pp.size() == 3:
		player.global_position = Vector3(float(pp[0]), float(pp[1]), float(pp[2]))
	if Game.get_flag("orion_ativo"):
		orion.wake()
		orion.global_position = player.global_position + Vector3(-1.0, 1.5, 1.0)
	else:
		orion.sleep_at(ORION_REST)
	_set_lights(Game.get_flag("energia_mercado"))
	Game.quests.refresh_state_objectives()
	hud.refresh_quest()


func _spawn_props() -> void:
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


## Interações disponíveis perto do jogador: [id, rótulo, posição]
func _candidates() -> Array:
	var out: Array = []
	var ws := world_state()
	if not Game.get_flag("orion_ativo"):
		out.append(["orion", "Religar o Orion", ORION_REST])
	for pid: String in PICKUPS:
		if not (ws["picked"] as Array).has(pid):
			var it := str(PICKUPS[pid]["item"])
			out.append([pid, "Pegar: " + str(DB.items.get(it, {}).get("name", it)), PICKUPS[pid]["pos"]])
	if not MachineRepair.is_diagnosed(MACHINE):
		out.append(["painel", "Analisar painel elétrico (Orion)", Vector3(PANEL_POS.x, 0.15, PANEL_POS.z + 0.6)])
	if not Game.is_machine_repaired(MACHINE):
		out.append(["gerador", "Reparar gerador", GEN_POS])
	elif not Game.get_flag("postes_ligados"):
		out.append(["postes", "Religar os postes (quadro)", Vector3(PANEL_POS.x, 0.15, PANEL_POS.z + 0.6)])
	return out


func _process(delta: float) -> void:
	if player == null:
		return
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
		var d := Vector2(p.x - (c[2] as Vector3).x, p.z - (c[2] as Vector3).z).length()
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
	if not Game.get_flag("orion_ativo"):
		return ORION_REST
	var ws := world_state()
	for pid: String in PICKUPS:
		if not (ws["picked"] as Array).has(pid):
			return PICKUPS[pid]["pos"]
	if not MachineRepair.is_diagnosed(MACHINE):
		return PANEL_POS
	if not Game.is_machine_repaired(MACHINE):
		return GEN_POS
	return null


func interact() -> void:
	_refresh_current()
	if _busy or _current == "":
		return
	match _current:
		"orion":
			_wake_orion()
		"painel":
			_analyze_panel()
		"gerador":
			_repair_generator()
		"postes":
			_open_posts_puzzle()
		_:
			_pick(_current)


func _wake_orion() -> void:
	Game.set_flag("orion_ativo")
	orion.wake()
	orion.global_position = ORION_REST + Vector3(0, 1.4, 0)
	Events.orion_say.emit("Sistema… online! Obrigado. Eu sou o Orion. Preciso de peças para o gerador do mercado: vela, fios, combustível e uma chave inglesa.", "happy")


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
		Events.toast("Você precisa de alguém que entenda de circuitos… procure o Orion.", "info")
		return
	if not _components_ready():
		Events.orion_say.emit("O painel está inteiro, mas o gerador está sem peças. Traga tudo primeiro e eu faço o diagnóstico completo.", "curious")
		return
	_busy = true
	orion.hold_point = PANEL_POS + Vector3(0, 0.25, 0.9)
	orion.set_expression(6)
	Events.orion_say.emit("Analisando o quadro de força… disjuntores, barramento, aterramento…", "curious")
	await get_tree().create_timer(2.6).timeout
	MachineRepair.diagnose(MACHINE)
	Events.scanned.emit("machine", "painel_mercado")
	orion.set_expression(1)
	orion.hold_point = null
	Events.orion_say.emit("Diagnóstico: o painel está bom! O problema é o gerador ao lado do mercado: vela gasta, fios podres, tanque seco.", "happy")
	_busy = false


func _repair_generator() -> void:
	if not MachineRepair.is_diagnosed(MACHINE):
		Events.toast("Peça ao Orion para analisar o painel elétrico do mercado primeiro.", "info")
		return
	if not Game.get_flag(str(DB.puzzles[INSULATION_PUZZLE].get("flag", ""))):
		var pz := hud.open_puzzle(INSULATION_PUZZLE)
		if pz:
			Events.orion_say.emit("Espera! A fiação está descascada. Antes da partida, precisamos isolar esses fios.", "worried")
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
		_set_lights(true)
		Game.set_flag("luzes_mercado")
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
