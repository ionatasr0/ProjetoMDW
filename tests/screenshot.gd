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
	var img := get_viewport().get_texture().get_image()
	img.save_png(out)
	print("screenshot: ", out)
	get_tree().quit()
