extends Node
## Joga a abertura inteira sozinho (jogo novo → assentamento) e fotografa cada etapa. Uso local com Xvfb.
## godot --path . --resolution 1600x900 res://tests/historia.tscn -- --out=/tmp/h
## Sem "--out" roda só a verificação (serve com --headless). Código de saída 1 se algum passo não acontecer.

var out := ""
var scene: Node
var player: PlayerController
var mission: MissaoMercado
var hud: GameHUD
var combat: PlayerCombat
var fails := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var saved_scale: float = float(Settings.get_value("render_scale"))
	if out != "":
		Settings.data["render_scale"] = 1.0
	Game.new_game("sobrevivente")
	Game.hour = 16.0
	Game.set_flag("abertura_pendente")
	scene = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	add_child(scene)
	player = scene.get_node("Jogador")
	mission = scene.get_node("Missao")
	hud = scene.get_node("UI/HUD")
	combat = scene.get_node("Combate")
	await _run()
	Settings.data["render_scale"] = saved_scale
	print("HISTÓRIA: %s" % ("OK" if fails == 0 else "%d FALHA(S)" % fails))
	get_tree().quit(0 if fails == 0 else 1)


func check(c: bool, what: String) -> void:
	print("  ", "ok " if c else "FALHOU ", what)
	if not c:
		fails += 1


func snap(n: String) -> void:
	if out == "":
		return
	RenderingServer.render_loop_enabled = true      # só desenha para fotografar (rodar com --fixed-fps 60)
	for i in 6:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, n])
	RenderingServer.render_loop_enabled = false


func secs(t: float) -> void:
	if combat and Game.get_flag("abertura_vista"):
		combat.invulnerable_t = maxf(combat.invulnerable_t, t + 5.0)
	await get_tree().create_timer(t).timeout


func until(c: Callable, limit: float) -> bool:
	var t := 0.0
	while t < limit:
		if c.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return false


## Vai até o ponto (teletransporte: aqui o que se testa é a história, não a caminhada) e usa o que houver.
func use(p: Vector3, wait: float = 0.3) -> void:
	player.global_position = Vector3(p.x, MissaoMercado._floor_of(p).y + 0.1, p.z)
	player.velocity = Vector3.ZERO
	(scene.get_node("Camera") as CameraRig).snap()
	await secs(0.35)
	mission.interact()
	await secs(wait)


func kill_near(limit: float) -> bool:
	return await until(func() -> bool:
		combat.invulnerable_t = 5.0
		var left := 0
		for n: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
			var e := n as Enemy
			if e and not e.is_dead() and e.global_position.distance_to(player.global_position) < 16.0:
				left += 1
				if e.global_position.distance_to(player.global_position) < 2.6:
					e.take_hit(3.0, e.global_position - e.global_basis.z)
		return left == 0, limit)


func _run() -> void:
	RenderingServer.render_loop_enabled = out == ""
	await secs(2.0)
	var ab: Abertura = scene.get_node_or_null("Abertura")
	check(ab != null and not hud.visible and not player.input_enabled, "abertura começa sem interface e sem controle")
	if out != "":
		await secs(4.4)
		await snap("01_cidade")
		await secs(6.6)
		await snap("02_mercado")
		await secs(5.0)
		await snap("03_caio")
		await secs(5.0)
		await snap("04_rosto")
		await until(func() -> bool: return Game.get_flag("abertura_vista"), 20.0)
	else:
		(scene.get_node("Cinema") as Cinema).skipped.emit()
	check(await until(func() -> bool: return Game.get_flag("abertura_vista"), 3.0), "abertura termina (e dá para pular)")
	await secs(1.2)
	var guide: TutorialGuide = scene.get_node("UI/Tutorial")
	check(player.input_enabled and hud.visible, "controle volta para o jogador")
	eq(guide.current(), "andar", "tutorial começa ensinando a andar")
	check(not hud._attack_btn.visible and not hud._menu_box.visible, "tela começa limpa")
	await secs(3.0)
	await snap("05_controle")
	eq(Game.survival.health, Game.survival.max_health, "ninguém bate no Caio durante a abertura")
	player.global_position = Vector3(1.2, 0.2, -3.0)
	combat.invulnerable_t = 60.0
	guide._clear()
	guide._done["correr"] = true
	guide._done["seguir"] = true
	check(await until(func() -> bool: return guide._done.has("furtivo") or guide.current() in ["furtivo", "lutar"], 5.0), "dica de furtividade perto do primeiro Silente")
	check(hud._attack_btn.visible, "botão de atacar aparece na hora da briga")
	await secs(0.7)
	combat.attack()
	await secs(0.22)
	await snap("06_primeira_luta")
	check(await until(func() -> bool:
		combat.invulnerable_t = 5.0
		var first := scene.find_child("Inimigo_silente_calcada", true, false) as Enemy
		if first == null or first.is_dead():
			return true
		if first.global_position.distance_to(player.global_position) < 2.6:
			first.take_hit(3.0, first.global_position - first.global_basis.z)
		return false, 30.0), "primeiro Silente cai")
	await use(MissaoMercado.ORION_REST)
	check(Game.get_flag("orion_encontrado"), "Orion encontrado")
	await snap("07_orion_nas_costas")
	await use(MissaoMercado.PICKUPS["pk_pe_cabra"]["pos"])
	await use(Vector3(10.6, 0, -5.9), 0.5)
	check(mission.paper.visible, "aviso da porta abre como papel")
	await snap("08_papel")
	mission.paper.close()
	await use(MissaoMercado.DOOR_OUT, 0.75)
	await snap("09_porta")
	check(await until(func() -> bool: return MissaoMercado.is_inside(player.global_position), 6.0), "arromba a porta e entra")
	check(not mission._boards[0].visible or mission._boards[0].global_position.y < 0.6, "tábuas caíram")
	await secs(1.6)
	player.model.rotation.y = PI * 0.9
	await secs(0.4)
	await snap("10_escuro")
	check(mission._lantern > 0.9 and scene.get("indoor"), "lanterna acende no escuro")
	await use(MissaoMercado.PICKUPS["pk_vela"]["pos"], 0.9)
	check(Game.get_flag("emboscada_mercado"), "emboscada ao pegar a vela")
	await snap("11_emboscada")
	check(await kill_near(40.0), "emboscada vencida")
	for pid: String in MissaoMercado.PICKUPS:
		if not (mission.world_state()["picked"] as Array).has(pid):
			await use(MissaoMercado.PICKUPS[pid]["pos"], 0.1)
	Game.set_flag(str(DB.puzzles[MissaoMercado.INSULATION_PUZZLE].get("flag", "")))
	await use(MissaoMercado.GEN_POS + Vector3(0, 0, 1.0), 0.8)
	await snap("12_gerador")
	await secs(1.0)
	check(Game.is_machine_repaired(MissaoMercado.MACHINE), "gerador consertado")
	await use(MissaoMercado._floor_of(MissaoMercado.SOCKET_POS) + Vector3(0, 0, 0.7), 3.0)
	check(Game.get_flag("orion_ativo"), "Orion acorda")
	await use(MissaoMercado._floor_of(MissaoMercado.PANEL_POS) + Vector3(0, 0, 0.7), 4.4)
	check(Game.get_flag("luzes_mercado") and mission.defense.active, "luz acende e chama a horda")
	player.global_position = MissaoMercado.INTERIOR + Vector3(0.4, 0.1, 0.8)
	await secs(1.2)
	await snap("13_luz")
	await use(MissaoMercado.EXIT_SPOT + Vector3(0, 0, -0.5), 1.3)
	check(mission.defense.barricade, "porta barricada")
	await use(MissaoMercado._floor_of(MissaoMercado.PANEL_POS) + Vector3(0, 0, 0.7), 1.0)
	check(mission.defense.wired > 0, "soleira eletrificada")
	player.global_position = MissaoMercado.INTERIOR + Vector3(0.6, 0.1, 0.6)
	mission.defense._t = 0.1
	check(await until(func() -> bool: return mission.defense.alive.size() >= 2, 25.0), "a barricada segura e depois cede")
	await secs(0.8)
	await snap("14_onda")
	check(mission.defense.wired < 4, "choque pega quem pisa na soleira")
	check(await until(func() -> bool:
		kill_tick()
		if mission.defense.phase in ["pausa"]:
			mission.defense._t = minf(mission.defense._t, 0.5)
		return mission.defense.wave == 2 and mission.defense.alive.size() >= 1, 60.0), "chega à última onda")
	await secs(1.6)
	await snap("15_casca_grossa")
	check(await until(func() -> bool:
		kill_tick()
		return Game.get_flag("mercado_defendido"), 60.0), "defesa vencida")
	await secs(1.4)
	await snap("16_vitoria")
	await use(MissaoMercado.SETTLE_POS, 0.4)
	mission.found_settlement()
	check(Game.quests.is_completed("lab_mercado"), "missão concluída")


var _dbg := 0.0

func kill_tick() -> void:
	combat.invulnerable_t = 5.0
	_dbg += get_process_delta_time()
	if _dbg > 4.0 and OS.get_cmdline_user_args().has("--detalhe"):
		_dbg = 0.0
		for e: Enemy in mission.defense.alive:
			if is_instance_valid(e):
				print("    ", e.type_id, " ", e.state, " ", e.global_position - MissaoMercado.INTERIOR, " fase ", mission.defense.phase, " onda ", mission.defense.wave, " fila ", mission.defense._queue.size(), " alvo ", player.global_position - MissaoMercado.INTERIOR)
	for e: Enemy in mission.defense.alive.duplicate():
		if is_instance_valid(e) and not e.is_dead() and e.global_position.z < MissaoMercado.INTERIOR.z + 3.6:
			e.take_hit(4.0, e.global_position - e.global_basis.z)


func eq(a: Variant, b: Variant, what: String) -> void:
	check(a == b, "%s (%s)" % [what, a])
