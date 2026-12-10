extends Node
## Captura de tela da cena de teste (uso local com Xvfb; não vai no APK).
## godot --path . res://tests/screenshot.tscn -- --out=/caminho.png [--walk=1.5] [--size=1280x720]

func _ready() -> void:
	var out := "user://shot.png"
	var walk := 0.0
	var dist := 0.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--walk="):
			walk = float(a.substr(7))
		elif a.begins_with("--dist="):
			dist = float(a.substr(7))
	var scene: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	add_child(scene)
	if dist > 0.0:
		var cam: CameraRig = scene.get_node("Camera")
		cam.min_distance = 2.0
		cam.distance = dist
		cam.look_height = 1.1
	await get_tree().create_timer(0.5).timeout
	if OS.get_cmdline_user_args().has("--lights"):
		var ms: MissaoMercado = scene.get_node("Missao")
		Game.set_flag("orion_ativo")
		ms.apply_state()
		ms._set_lights(true)
		(scene.get_node("Jogador") as Node3D).global_position = Vector3(8.0, 0.2, -3.0)
	if walk > 0.0:
		var joy: VirtualJoystick = scene.get_node("UI/Joystick")
		joy._center = Vector2(150, 500)
		var hold := OS.get_cmdline_user_args().has("--hold")   # captura ainda correndo
		joy._move(Vector2(150 + joy.radius * (1.0 if hold else 0.7), 500 - joy.radius * 0.3))
		await get_tree().create_timer(walk).timeout
		if not hold:
			joy._reset()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			var xz: PackedStringArray = a.substr(5).split(",")
			(scene.get_node("Jogador") as Node3D).global_position = Vector3(float(xz[0]), 0.3, float(xz[1]))
			await get_tree().create_timer(0.6).timeout
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--anim="):   # --anim=Soco@0.36 : congela o Caio nesse quadro da animação
			var pp: PlayerController = scene.get_node("Jogador")
			var parts: PackedStringArray = a.substr(7).split("@")
			pp.set_physics_process(false)
			pp.anim.play(parts[0])
			pp.anim.seek(float(parts[1]) if parts.size() > 1 else 0.0, true)
			pp.anim.pause()
			await get_tree().create_timer(0.2).timeout
	if OS.get_cmdline_user_args().has("--horda"):   # combate em grupo: 2 batem, o resto cerca; casca-grossa investindo
		var pp: PlayerController = scene.get_node("Jogador")
		var cb: PlayerCombat = scene.get_node("Combate")
		cb.invulnerable_t = 99.0
		for i in 5:
			var ang := TAU * i / 5.0
			var e := Enemy.create("silente" if i % 2 == 0 else "corredor", pp.global_position + Vector3(cos(ang), 0, sin(ang)) * 5.0)
			e.target = pp
			scene.add_child(e)
			e.last_seen = pp.global_position
			e.state = "perseguicao"
		var b := Enemy.create("brutamontes", pp.global_position + Vector3(9, 0, -2))
		b.target = pp
		scene.add_child(b)
		b.last_seen = pp.global_position
		b.state = "perseguicao"
		await get_tree().create_timer(2.2).timeout
		cb.invulnerable_t = 99.0
		if OS.get_cmdline_user_args().has("--combate"):   # mostra postura quebrada, sequência, recarga e adrenalina
			var near: Enemy = cb.nearest_enemy(8.0)
			if near:
				near.add_posture(near.max_posture)
			for n: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
				var e2 := n as Enemy
				if e2 != near and not e2.is_dead():
					e2.add_posture(e2.max_posture * 0.5)
					e2.show_bar(true)
			for i in 7:
				cb._on_landed(1)
			cb.kick_cd = 3.5
			cb.fury = 80.0
			cb.fury_changed.emit(80.0, false)
			var hd: GameHUD = scene.get("hud")
			await get_tree().create_timer(0.3).timeout

	if OS.get_cmdline_user_args().has("--interior"):
		for f: String in ["orion_encontrado", "orion_ativo", "mercado_aberto", "luzes_mercado"]:
			Game.set_flag(f)
		var ms: MissaoMercado = scene.get_node("Missao")
		ms.apply_state()
		ms.teleport(MissaoMercado.INTERIOR + Vector3(0.5, 0.05, 1.5))
		await get_tree().create_timer(0.8).timeout
	if OS.get_cmdline_user_args().has("--oficina") or OS.get_cmdline_user_args().has("--fabricar"):
		for f: String in ["orion_encontrado", "orion_ativo", "mercado_aberto", "luzes_mercado", "assentamento_fundado"]:
			Game.set_flag(f)
		Game.settlement.create(MissaoMercado.SETTLEMENT_ID, "Mercado Público", "trapiche")
		Game.knowledge.learn("mecanica_basica", true)
		for it: String in ["madeira", "sucata", "pregos"]:
			Game.inventory.add(it, 8)
		var mo: MissaoMercado = scene.get_node("Missao")
		mo.apply_state()
		mo.build_station("oficina")
		mo.teleport(MissaoMercado.OFICINA_POS + Vector3(1.2, 0.05, -1.4))
		await get_tree().create_timer(0.8).timeout
		if OS.get_cmdline_user_args().has("--fabricar"):
			Game.research.start("pesquisa_alavancas", "bancada")
			Game.advance_minutes(12.0)
			mo.use_station("oficina")
	var tab := ""
	var pz := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tablet="):
			tab = a.substr(9)
		elif a.begins_with("--puzzle="):
			pz = a.substr(9)
	if OS.get_cmdline_user_args().has("--orion") or tab != "" or pz != "":
		Game.set_flag("orion_ativo")
		(scene.get_node("Missao") as MissaoMercado).apply_state()
		(scene.get_node("Jogador") as Node3D).global_position = Vector3(5.6, 0.3, 3.8)
		await get_tree().create_timer(0.8).timeout
		var ctl: OrionController = scene.get_node("OrionCtl")
		ctl.scan_time = 0.2
		await ctl.scan()
	var hud: GameHUD = scene.get_node("UI/HUD")
	if tab != "":
		hud.tablet.open(tab)
	if pz != "":
		hud.open_puzzle(pz)
		if OS.get_cmdline_user_args().has("--hint"):
			hud.puzzle.ask_hint()
	await get_tree().create_timer(1.6).timeout
	if OS.get_cmdline_user_args().has("--combate"):
		hud.show_combat_event("GOLPE DE MISERICÓRDIA!")
		await get_tree().create_timer(0.15).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(out)
	print("screenshot: ", out)
	get_tree().quit()
