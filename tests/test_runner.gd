extends Node
## Executor de testes headless do MDW.
## Uso: godot --headless --path . res://tests/test_runner.tscn
## Sai com código 0 se tudo passar, 1 se houver falhas.

var passed := 0
var failed := 0
var failures: PackedStringArray = []
var _current := ""


func _ready() -> void:
	EnemySpawner.enabled = false   # só o teste de combate liga os inimigos
	await get_tree().process_frame
	var suites: Array[Callable] = [
		test_data_integrity, test_inventory, test_survival, test_knowledge, test_crafting,
		test_machine_repair, test_quests, test_settlement, test_party, test_dialogue,
		test_save_roundtrip, test_save_corruption, test_puzzles_solvable, test_regions_layout,
		test_cena_teste, test_missao_mercado, test_orion_brain, test_orion_cena, test_abandono_visual, test_fabricacao, test_combate, test_inventario_menu, test_combate2,
		test_mundo_setores, test_camera_visao, test_combate3, test_animacoes, test_combate4,
	]
	for s in suites:
		_current = s.get_method()
		Game.new_game("sobrevivente")
		await s.call()
	var smoke: bool = bool(ProjectSettings.get_setting("mdw/tests/skip_smoke", false))
	if not smoke and not OS.get_cmdline_user_args().has("--no-smoke"):
		_current = "test_world_smoke"
		await test_world_smoke()
	print("")
	print("==============================")
	print("MDW TESTES: %d passaram, %d falharam" % [passed, failed])
	for f in failures:
		print("  FALHA: " + f)
	print("==============================")
	get_tree().quit(1 if failed > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		failures.append("%s: %s" % [_current, msg])
		push_error("FALHA %s: %s" % [_current, msg])


func eq(a: Variant, b: Variant, msg: String) -> void:
	check(a == b, "%s (esperado %s, obtido %s)" % [msg, str(b), str(a)])


# ------------------------------------------------------------------ suites

func test_data_integrity() -> void:
	var errs := DB.validate()
	for e in errs:
		check(false, e)
	check(DB.items.size() > 50, "itens carregados")
	check(DB.recipes.size() > 30, "receitas carregadas")
	check(DB.knowledge_areas.size() == 11, "11 áreas de conhecimento")
	check(DB.chapters.size() == 7, "7 capítulos")
	check(DB.characters.size() == 5, "5 personagens jogáveis/controláveis")
	for rid in DB.REGION_IDS:
		check(not DB.region(rid).is_empty(), "região carregada: " + rid)
	# todas as receitas devem ser alcançáveis por algum conhecimento ou livres
	var unlocked := {}
	for k in DB.knowledge:
		for r in DB.knowledge[k].get("unlocks", {}).get("recipes", []):
			unlocked[r] = true
	for rid in DB.recipes:
		var kn: Array = DB.recipes[rid].get("knowledge", [])
		if not kn.is_empty():
			check(unlocked.has(rid), "receita %s desbloqueada por algum conhecimento" % rid)
	# fragmentos disponíveis por área devem cobrir o custo total da árvore (documentos + recompensas)
	var avail := {}
	for d in DB.documents:
		var kg: Dictionary = DB.documents[d].get("knowledge", {})
		for a in kg:
			avail[a] = int(avail.get(a, 0)) + int(kg[a])
	for q in DB.quests:
		var fr: Dictionary = DB.quests[q].get("rewards", {}).get("fragments", {})
		for a in fr:
			avail[a] = int(avail.get(a, 0)) + int(fr[a])
	var main_needs := ["primeiros_socorros", "eletricidade_basica", "mecanica_basica", "ondas_radio", "energia_solar", "imunologia", "contrassinal", "filtragem_agua", "horticultura", "engenharia_estrutural"]
	var cost := {}
	for k in main_needs:
		var a := str(DB.knowledge[k]["area"])
		cost[a] = int(cost.get(a, 0)) + int(DB.knowledge[k]["cost"])
	for k in ["patogenos", "microbiologia", "biologia_basica"]:
		var a2 := str(DB.knowledge[k]["area"])
		cost[a2] = int(cost.get(a2, 0)) + int(DB.knowledge[k]["cost"])
	for a in cost:
		check(int(avail.get(a, 0)) >= int(cost[a]), "fragmentos suficientes em %s para a campanha (%d/%d)" % [a, int(avail.get(a, 0)), int(cost[a])])


func test_inventory() -> void:
	var inv := Inventory.new(5, 10.0)
	eq(inv.add("sucata", 5), 0, "adiciona 5 sucatas")
	eq(inv.count("sucata"), 5, "conta sucata")
	eq(inv.slots.size(), 1, "empilha em um slot")
	eq(inv.add("sucata", 30), 15, "peso limita: cabem 20 no total (10kg / 0.5), sobram 15")
	eq(inv.count("sucata"), 20, "20 sucatas")
	check(inv.remove("sucata", 7), "remove 7")
	eq(inv.count("sucata"), 13, "sobram 13")
	check(not inv.remove("sucata", 99), "não remove mais do que tem")
	var inv2 := Inventory.new(3, 100.0)
	inv2.add("faca", 1)
	inv2.add("faca", 1)
	eq(inv2.slots.size(), 2, "itens com durabilidade não empilham")
	check(float(inv2.slots[0]["dur"]) > 0.0, "durabilidade inicial")
	inv2.add("faca", 5)
	eq(inv2.count("faca"), 3, "limite de slots")
	var moved := inv.transfer_slot(0, inv2, 5)
	eq(moved, 0, "transferência bloqueada sem slot livre")
	var inv3 := Inventory.new(10, 100.0)
	moved = inv.transfer_slot(0, inv3, 5)
	eq(moved, 5, "transfere 5")
	eq(inv3.count("sucata"), 5, "destino recebeu")
	var d := inv3.to_dict()
	var inv4 := Inventory.new()
	inv4.from_dict(d)
	eq(inv4.count("sucata"), 5, "serialização do inventário")
	check(inv.damage_slot_durability(0, 1.0) == false, "item sem durabilidade não quebra")


func test_survival() -> void:
	var s := Survival.new()
	s.set_difficulty(DB.difficulty("sobrevivente"))
	var h0 := s.hunger
	s.tick(10.0, {"ambient_temp": 26.0})
	check(s.hunger < h0, "fome diminui com o tempo")
	s.hunger = 0.0
	s.thirst = 0.0
	var hp := s.health
	s.tick(1.0, {})
	check(s.health < hp, "fome e sede zeradas causam dano")
	s.bleeding = 2
	s.apply_use(DB.item("bandagem")["use"])
	eq(s.bleeding, 0, "bandagem estanca sangramento")
	s.tick(2.0, {"ambient_temp": 5.0, "insulation": 0.0})
	check(s.body_temp < 36.5, "frio reduz temperatura corporal")
	var easy := Survival.new()
	easy.set_difficulty(DB.difficulty("explorador"))
	var hard := Survival.new()
	hard.set_difficulty(DB.difficulty("implacavel"))
	easy.tick(5.0, {})
	hard.tick(5.0, {})
	check(easy.hunger > hard.hunger, "dificuldade altera fome")
	s.contamination = 0.0
	s.tick(1.0, {"contam_rate": 20.0})
	check(s.contamination > 0.0, "zona contaminada aumenta contaminação")


func test_knowledge() -> void:
	var k := Game.knowledge
	check(not k.can_learn("primeiros_socorros"), "sem fragmentos não aprende")
	Game.read_document("manual_primeiros_socorros")
	check(k.frag("medicina") >= 2, "documento concede fragmentos")
	check(not Game.read_document("manual_primeiros_socorros"), "documento só concede na primeira leitura")
	check(k.can_learn("primeiros_socorros"), "pode aprender")
	check(Game.study("primeiros_socorros"), "aprende")
	check(k.is_learned("primeiros_socorros"), "aprendido")
	check(not k.can_learn("imunologia"), "requisitos bloqueiam")
	check(Game.recipe_known("r_bandagem"), "receita desbloqueada pelo conhecimento")
	var d := k.to_dict()
	var k2 := KnowledgeSystem.new()
	k2.from_dict(d)
	check(k2.is_learned("primeiros_socorros"), "serialização do conhecimento")


func test_crafting() -> void:
	check(Crafting.block_reason("r_bandagem", "none") != "", "sem conhecimento bloqueia")
	Game.knowledge.learn("primeiros_socorros", true)
	check(Crafting.block_reason("r_bandagem", "none").begins_with("Faltam"), "sem material bloqueia")
	Game.inventory.add("tecido", 4)
	eq(Crafting.block_reason("r_bandagem", "none"), "", "pode fabricar")
	check(Crafting.craft("r_bandagem", "none"), "fabrica bandagem")
	eq(Game.inventory.count("bandagem"), 2, "2 bandagens")
	eq(Game.inventory.count("tecido"), 2, "consumiu tecido")
	check(Crafting.block_reason("r_cano", "none").begins_with("Requer estação"), "estação exigida")
	Game.inventory.add("sucata", 3)
	check(Crafting.craft("r_cano", "bancada"), "fabrica na bancada")
	Game.inventory.add("radio_portatil", 1)
	var idx := -1
	for i in Game.inventory.slots.size():
		if Game.inventory.slots[i]["id"] == "radio_portatil":
			idx = i
	check(Crafting.dismantle(idx), "desmonta rádio")
	check(Game.inventory.has("antena"), "desmontagem gera antena")
	# reparo de equipamento
	Game.equipment["melee"]["dur"] = 10.0
	Game.inventory.add("sucata", 4)
	eq(Crafting.can_repair_equipped("melee"), "", "pode reparar arma")
	check(Crafting.repair_equipped("melee"), "repara arma")
	check(float(Game.equipment["melee"]["dur"]) > 10.0, "durabilidade restaurada")
	# usar item
	var t0 := Game.survival.thirst
	Game.survival.thirst = 10.0
	check(Game.use_item("agua_garrafa"), "bebe água")
	check(Game.survival.thirst > 10.0, "sede reduzida")
	check(Game.inventory.has("garrafa_vazia"), "garrafa vazia devolvida")
	Game.survival.thirst = t0


func test_machine_repair() -> void:
	var mid := "gerador_galpao"
	check(MachineRepair.block_reason(mid).begins_with("Peça ao Orion"), "requer diagnóstico")
	MachineRepair.diagnose(mid)
	check(MachineRepair.block_reason(mid).begins_with("Requer conhecimento"), "requer conhecimento")
	Game.knowledge.learn("eletricidade_basica", true)
	check(MachineRepair.block_reason(mid).begins_with("Componentes"), "requer componentes")
	Game.inventory.add("vela_ignicao", 1)
	Game.inventory.add("fio_cobre", 2)
	Game.inventory.add("combustivel", 1)
	eq(MachineRepair.install_components(mid), 4, "instala 4 componentes")
	check(MachineRepair.block_reason(mid).begins_with("Requer ferramenta"), "requer ferramenta")
	Game.inventory.add("chave_inglesa", 1)
	check(MachineRepair.block_reason(mid) != "", "requer enigma")
	Game.set_flag("puzzle_isolante_gerador")
	check(MachineRepair.repair(mid), "repara gerador")
	check(Game.get_flag("energia_galpao"), "flag de energia")
	check(Game.is_machine_repaired(mid), "máquina restaurada")


func test_quests() -> void:
	var q := Game.quests
	check(q.is_active("c1_despertar"), "campanha inicia com c1_despertar")
	Game.read_document("bilhete_caio")
	check(q.objective_done("c1_despertar", 0), "objetivo de leitura")
	Events.poi_reached.emit("van_mare")
	Game.read_document("relatorio_van_mare")
	check(not q.objective_done("c1_despertar", 3), "objetivo sequencial ainda pendente")
	Game.inventory.add("bateria", 1)
	MachineRepair.install_components("orion_case")
	Game.machine_state("orion_case")["diagnosed"] = true
	check(MachineRepair.repair("orion_case"), "repara a maleta")
	check(q.is_completed("c1_despertar"), "c1 concluída")
	check(q.is_active("c1_orion"), "próxima missão iniciada")
	eq(q.tracked, "c1_orion", "missão rastreada")
	for i in 3:
		Events.scanned.emit("item", "sucata")
	check(q.objective_done("c1_orion", 0), "3 análises")
	# coleta baseada em estado
	q.start("c6_cura")
	Game.inventory.add("amostra_silente", 3)
	check(q.objective_done("c6_cura", 1), "coleta de amostras por estado")
	var d := q.to_dict()
	var q2 := QuestSystem.new()
	q2.from_dict(d)
	check(q2.is_active("c1_orion") and q2.is_completed("c1_despertar"), "serialização das missões")


func test_settlement() -> void:
	var s := Game.settlement
	s.create("pontal", "Pontal", "pontal")
	eq(s.population("pontal"), 1, "população inicial")
	Game.inventory.add("madeira", 4)
	check(s.build("pontal", "fogueira_comunitaria", Game.inventory, Game.knowledge), "constrói fogueira")
	check(s.is_built("pontal", "fogueira_comunitaria"), "fogueira construída")
	check(s.build_block_reason("pontal", "abrigo", Game.inventory, Game.knowledge).begins_with("Requer conhecimento"), "abrigo exige conhecimento")
	Game.recruit_npc("joao")
	eq(s.population("pontal"), 2, "recrutamento aumenta população")
	check(s.indicator("pontal", "alimentacao") > 0.0, "indicador de alimentação")
	var before := float(s.get_s("pontal")["food"])
	s.daily_tick("pontal")
	check(float(s.get_s("pontal")["food"]) != before, "simulação diária altera estoque")


func test_party() -> void:
	var p := Game.party
	check(p.is_unlocked("caio"), "Caio desbloqueado")
	check(not p.is_unlocked("livia"), "Lívia bloqueada")
	Game.recruit_npc("livia")
	check(p.is_unlocked("livia"), "recrutar Lívia desbloqueia personagem")
	check(Game.switch_character("livia"), "troca para Lívia")
	check(Game.survival.max_health > 100.0, "atributos da Lívia aplicados")
	check(not p.set_active("orion"), "Orion não é personagem humano ativo")
	p.give_xp(500)
	check(int(p.members["livia"]["level"]) > 1, "subiu de nível")
	check(p.spend_point("livia", "forca"), "gasta ponto")
	Game.switch_character("caio")


func test_dialogue() -> void:
	var r := DialogueRunner.new()
	check(r.start("d_ravi", "ravi"), "inicia diálogo")
	var ch := r.visible_choices()
	check(ch.size() >= 2, "opções visíveis")
	r.choose(ch[0])
	check(Game.get_flag("ravi_conheceu"), "efeito de flag aplicado")
	r.start("d_ravi", "ravi")
	var has_food_option := false
	for c in r.visible_choices():
		if str(c.get("text", "")).begins_with("Trouxe"):
			has_food_option = true
	check(not has_food_option, "condição de item oculta opção")
	Game.inventory.add("enlatado", 2)
	r.start("d_ravi", "ravi")
	for c in r.visible_choices():
		if str(c.get("text", "")).begins_with("Trouxe"):
			r.choose(c)
	eq(Game.inventory.count("enlatado"), 0, "comida entregue")
	for c in r.visible_choices():
		r.choose(c)
		break
	check(Game.party.is_unlocked("ravi"), "Ravi recrutado e jogável")


func test_save_roundtrip() -> void:
	Game.inventory.add("sucata", 7)
	Game.knowledge.add_fragments("fisica", 3)
	Game.set_flag("teste_flag")
	Game.day = 4
	Game.world["player_pos"] = [1.0, 0.0, 2.0]
	check(SaveManager.save_game("slot3"), "salva no slot 3")
	var meta := SaveManager.slot_meta("slot3")
	eq(int(meta.get("day", 0)), 4, "meta do save")
	Game.new_game("explorador")
	check(Game.inventory.count("sucata") == 0, "nova sessão limpa")
	check(SaveManager.load_game("slot3"), "carrega")
	eq(Game.inventory.count("sucata"), 7, "inventário persistido")
	eq(Game.knowledge.frag("fisica"), 3, "fragmentos persistidos")
	check(Game.get_flag("teste_flag"), "flags persistidas")
	eq(Game.day, 4, "dia persistido")
	eq(Game.difficulty_id, "sobrevivente", "dificuldade persistida")
	check(Game.quests.is_active("c1_despertar"), "missões persistidas")


func test_save_corruption() -> void:
	check(SaveManager.save_game("slot2"), "salva slot 2")
	check(SaveManager.save_game("slot2"), "salva slot 2 novamente (gera .bak)")
	var f := FileAccess.open(SaveManager.slot_path("slot2"), FileAccess.WRITE)
	f.store_string("{corrompido")
	f.close()
	var d := SaveManager.read_slot("slot2")
	check(not d.is_empty(), "recupera do backup quando o principal corrompe")
	SaveManager.delete_slot("slot2")
	check(SaveManager.read_slot("slot2").is_empty(), "apaga slot")
	SaveManager.delete_slot("slot3")


func test_puzzles_solvable() -> void:
	for pid in DB.puzzles:
		var p: Dictionary = DB.puzzles[pid]
		match str(p.get("type", "")):
			"circuit":
				var grid: Array = p["grid"]
				var path: Array = p["path"]
				check(CircuitLogic.path_is_valid(grid, path), "circuito %s tem solução válida" % pid)
				var rots := CircuitLogic.solution_rotations(grid, path)
				check(CircuitLogic.is_solved(grid, rots), "circuito %s resolvido pelas rotações da solução" % pid)
				var scr := CircuitLogic.scramble(grid, int(p.get("seed", 1)))
				check(not CircuitLogic.is_solved(grid, scr), "circuito %s começa embaralhado" % pid)
			"keypad":
				check(str(p.get("code", "")) != "", "teclado %s tem código" % pid)
			"material":
				var n := 0
				for o in p["options"]:
					if o.get("correct", false):
						n += 1
				eq(n, 1, "enigma de material %s tem uma resposta" % pid)


func test_regions_layout() -> void:
	for rid in DB.REGION_IDS:
		var r := DB.region(rid)
		var half := Vector2(r["size"][0], r["size"][1]) * 0.5
		for key in ["default"]:
			check(r.get("spawns", {}).has(key), "%s tem spawn %s" % [rid, key])
		for e in r.get("exits", []):
			var target := DB.region(str(e["to"]))
			check(target.get("spawns", {}).has(str(e["spawn"])), "%s → %s: spawn %s existe" % [rid, e["to"], e["spawn"]])
		for list_key in ["pickups", "containers", "documents", "machines", "npcs", "enemies"]:
			for o in r.get(list_key, []):
				var p := Vector2(o["pos"][0], o["pos"][1])
				check(absf(p.x) <= half.x and absf(p.y) <= half.y, "%s/%s dentro dos limites" % [rid, list_key])
	# todos os POIs usados em missões existem
	var pois := {}
	for rid in DB.REGION_IDS:
		for p in DB.region(rid).get("pois", []):
			pois[str(p["id"])] = true
	for qid in DB.quests:
		for o in DB.quests[qid].get("objectives", []):
			if o.get("type", "") == "reach":
				check(pois.has(str(o["target"])), "POI %s da missão %s existe" % [o["target"], qid])
	# NPCs de missões estão posicionados em alguma região
	var placed := {}
	for rid in DB.REGION_IDS:
		for n in DB.region(rid).get("npcs", []):
			placed[str(n["id"])] = true
	for nid in DB.npcs:
		check(placed.has(nid), "NPC %s posicionado no mundo" % nid)
	for mid in DB.machines:
		var found := false
		for rid in DB.REGION_IDS:
			for m in DB.region(rid).get("machines", []):
				if m["id"] == mid:
					found = true
		check(found, "máquina %s posicionada" % mid)


func test_world_smoke() -> void:
	Game.new_game("sobrevivente")
	var scene: PackedScene = load("res://scenes/world/game_world.tscn")
	check(scene != null, "cena do mundo carrega")
	if scene == null:
		return
	var world: Node = scene.instantiate()
	get_tree().root.add_child(world)
	for i in 30:
		await get_tree().process_frame
	check(world.has_method("get_player") and world.get_player() != null, "jogador instanciado")
	var player: Node3D = world.get_player()
	var p0 := player.global_position
	Input.action_press("move_right")
	for i in 40:
		await get_tree().physics_frame
	Input.action_release("move_right")
	check(player.global_position.distance_to(p0) > 0.5, "jogador se move com entrada")
	for rid in ["trapiche", "cais", "cabranca", "pontal"]:
		world.change_region(rid, "default", false)
		for i in 10:
			await get_tree().process_frame
		eq(str(Game.world["region"]), rid, "troca para região " + rid)
		check(world.get_node("RegionRoot").get_child_count() > 0, "região %s construída" % rid)
	check(SaveManager.save_game("quick"), "quicksave dentro do mundo")
	world.queue_free()
	await get_tree().process_frame
	SaveManager.delete_slot("quick")


## LAB 01 — cena de teste: carrega o cenário GLB, jogador anda com o joystick virtual,
## Orion acompanha, lightmaps e materiais aplicados, painel de desempenho presente.
func test_cena_teste() -> void:
	var packed: PackedScene = load("res://scenes/test/cena_teste.tscn")
	check(packed != null, "cena de teste carrega")
	if packed == null:
		return
	var scene: Node = packed.instantiate()
	get_tree().root.add_child(scene)
	for i in 10:
		await get_tree().physics_frame
	var player: PlayerController = scene.get_player()
	check(player != null, "jogador instanciado")
	check(player.anim != null and player.anim.has_animation("Walk") and player.anim.has_animation("Run") and player.anim.has_animation("Idle"), "animações Idle/Walk/Run no GLB do Caio")
	var cen: Node = scene.get_node("Cenario")
	var baked := 0
	var with_lm := 0
	for mi: Node in cen.find_children("BK_*", "MeshInstance3D", true, false):
		baked += 1
		var m := (mi as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		if m and m.get_shader_parameter("lightmap_tex") != null:
			with_lm += 1
	check(baked >= 4 and with_lm == baked, "cenário com lightmap em todos os BK_* (%d/%d)" % [with_lm, baked])
	check(cen.find_children("*", "StaticBody3D", true, false).size() >= 3, "colisões importadas (-colonly)")
	check(scene.get_node("Orion").find_child("Tela", true, false) != null, "Orion tem malha Tela (rosto)")
	check(scene.get_node("UI/PainelDesempenho") != null, "painel de FPS presente")
	# chão sob o spawn
	await get_tree().physics_frame
	var p0: Vector3 = player.global_position
	check(p0.y > -0.5 and p0.y < 1.0, "jogador apoiado no chão (y=%.2f)" % p0.y)
	# move com o joystick virtual (simulado) — para a direita na tela
	var joy: VirtualJoystick = scene.get_node("UI/Joystick")
	joy._center = Vector2(150, 500)
	joy._move(Vector2(150 + joy.radius, 500))
	for i in 60:
		await get_tree().physics_frame
	var moved: float = player.global_position.distance_to(p0)
	check(moved > 2.0, "jogador anda com joystick (%.2f m em 1 s)" % moved)
	check(player._current_anim == "Run", "joystick no limite → corrida (%s)" % player._current_anim)
	joy._reset()
	var mission: MissaoMercado = scene.get_node("Missao")
	check(not Game.get_flag("orion_ativo"), "Orion começa desligado (missão)")
	player.global_position = MissaoMercado.ORION_REST + Vector3(0.8, 0.2, 0)
	await get_tree().physics_frame
	await get_tree().process_frame
	mission.interact()
	check(Game.get_flag("orion_encontrado") and not Game.get_flag("orion_ativo"), "pegar o Orion sem bateria")
	for i in 120:
		await get_tree().process_frame
	var orion: Node3D = scene.get_node("Orion")
	var d: float = orion.global_position.distance_to(player.global_position)
	check(d < 3.5, "Orion acompanha o jogador (%.2f m)" % d)
	check(orion.global_position.y > player.global_position.y + 0.8, "Orion voa acima do chão")
	var perf: PerfPanel = scene.get_node("UI/PainelDesempenho")
	perf.set_render_scale(0.6)
	eq(snappedf(scene.get_viewport().scaling_3d_scale, 0.01), 0.6, "escala 3D ajustável")
	perf.set_render_scale(0.75)
	var cam: CameraRig = scene.get_node("Camera")
	eq(cam.yaw_deg, -45.0, "câmera girada -45° (como a referência)")
	cam.set_zoom(99.0, true)
	check(cam.distance <= cam.max_distance, "zoom limitado")
	check(scene.get_node("UI/HUD") != null, "HUD presente")
	scene.queue_free()
	await get_tree().process_frame


## Missão "Reativar o Mercado Público" de ponta a ponta + salvar/carregar.
func test_missao_mercado() -> void:
	SaveManager.delete_slot(MissaoMercado.SAVE_SLOT)
	var scene: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	for i in 5:
		await get_tree().physics_frame
	var mission: MissaoMercado = scene.get_node("Missao")
	var player: PlayerController = scene.get_node("Jogador")
	var orion: OrionFollower = scene.get_node("Orion")
	var hud: GameHUD = scene.get_node("UI/HUD")
	check(Game.quests.is_active("lab_mercado"), "missão iniciada")
	eq(str(DB.quests["lab_mercado"]["title"]), "Entrar no Mercado Público", "primeira missão: entrar no mercado")
	var go := func(pos: Vector3) -> void:
		player.global_position = Vector3(pos.x + 0.4, pos.y + 0.3, pos.z + 0.3)
	var use := func(pos: Vector3) -> void:
		go.call(pos)
		await get_tree().physics_frame
		await get_tree().process_frame
		mission.interact()
	# 1. robô sem bateria: o Caio leva nas costas
	await use.call(MissaoMercado.ORION_REST)
	check(Game.get_flag("orion_encontrado") and not orion.awake, "robô encontrado, ainda desligado")
	check(mission.is_carrying_orion(), "Caio carrega o Orion")
	await get_tree().process_frame
	check(orion.global_position.distance_to(player.global_position) < 2.0, "Orion vai junto com o Caio")
	# 2. porta emperrada sem e com pé de cabra
	await use.call(MissaoMercado.DOOR_OUT)
	check(not Game.get_flag("mercado_aberto"), "porta não abre sem ferramenta")
	await use.call(MissaoMercado.PICKUPS["pk_pe_cabra"]["pos"])
	check(Game.inventory.has("pe_de_cabra"), "achou o pé de cabra")
	await use.call(MissaoMercado.DOOR_OUT)
	await get_tree().create_timer(4.2).timeout
	check(Game.get_flag("mercado_aberto") and Game.quests.objective_done("lab_mercado", 2), "porta forçada")
	check(MissaoMercado.is_inside(player.global_position), "entrou no Mercado Público")
	# 3. peças (dentro e fora) — salva no meio
	for pid: String in MissaoMercado.PICKUPS:
		await use.call(MissaoMercado.PICKUPS[pid]["pos"])
	eq(Game.inventory.count("fio_cobre"), 2, "coletou 2 fios")
	for i in 7:
		check(Game.quests.objective_done("lab_mercado", i), "objetivo %d concluído" % i)
	mission.save_game()
	check(SaveManager.has_save(MissaoMercado.SAVE_SLOT), "save gravado")
	# 4. gerador com enigma do isolante
	await use.call(MissaoMercado.GEN_POS + Vector3(0, 0, 1.0))
	check(hud.puzzle.is_open() and hud.puzzle.puzzle_id == MissaoMercado.INSULATION_PUZZLE, "enigma do isolante antes da partida")
	check(not hud.puzzle.choose(0), "material condutor é recusado")
	check(hud.puzzle.choose(1), "borracha isola")
	await get_tree().create_timer(2.8).timeout
	check(Game.is_machine_repaired("gerador_mercado"), "gerador reparado")
	check(not Game.get_flag("luzes_mercado"), "luzes ainda apagadas (falta o Orion)")
	# 5. Orion na tomada
	await use.call(MissaoMercado._floor_of(MissaoMercado.SOCKET_POS) + Vector3(0, 0, 0.7))
	await get_tree().create_timer(2.8).timeout
	check(Game.get_flag("orion_ativo") and orion.awake, "Orion carregou na tomada e acordou")
	# 6. quadro de força acende as luzes
	await use.call(MissaoMercado._floor_of(MissaoMercado.PANEL_POS) + Vector3(0, 0, 0.7))
	await get_tree().create_timer(4.6).timeout
	check(Game.get_flag("painel_analisado") and Game.get_flag("luzes_mercado"), "Orion religa as luzes")
	var luz := scene.get_node("Cenario").find_child("LUZ_Mercado", true, false) as Node3D
	check(luz != null and luz.visible, "malha das luzes do mercado visível")
	# postes (opcional)
	await use.call(MissaoMercado._floor_of(MissaoMercado.PANEL_POS) + Vector3(-0.9, 0, 0.7))
	check(hud.puzzle.is_open() and hud.puzzle.puzzle_id == MissaoMercado.POSTS_PUZZLE, "quadro dos postes abre o circuito")
	hud.puzzle.solve_circuit_for_test()
	await get_tree().create_timer(1.3).timeout
	var postes := scene.get_node("Cenario").find_child("LUZ_Postes", true, false) as Node3D
	check(postes.visible, "postes acesos depois do circuito")
	# 7. escolher o assentamento
	await use.call(MissaoMercado.SETTLE_POS)
	check(hud.choice_panel != null, "janela de escolha do assentamento")
	mission.found_settlement()
	check(Game.settlement.has("mercado_publico"), "assentamento fundado no Mercado Público")
	check(Game.quests.is_completed("lab_mercado"), "missão concluída")
	# sair do mercado
	await use.call(MissaoMercado.EXIT_SPOT)
	check(not MissaoMercado.is_inside(player.global_position), "saiu para a rua")
	scene.queue_free()
	await get_tree().process_frame
	# carregar: volta ao estado salvo (peças coletadas, Orion nas costas, gerador quebrado)
	check(SaveManager.load_game(MissaoMercado.SAVE_SLOT), "carrega save")
	var s2: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(s2)
	for i in 5:
		await get_tree().physics_frame
	var m2: MissaoMercado = s2.get_node("Missao")
	check(m2.is_carrying_orion() and not (s2.get_node("Orion") as OrionFollower).awake, "Orion nas costas após carregar")
	check(Game.get_flag("mercado_aberto"), "porta continua aberta após carregar")
	eq(Game.inventory.count("fio_cobre"), 2, "inventário restaurado")
	check(not Game.is_machine_repaired("gerador_mercado"), "gerador volta ao estado do save")
	var hidden := true
	for pid: String in MissaoMercado.PICKUPS:
		hidden = hidden and not (s2.get_node("Missao/" + pid) as Node3D).visible
	check(hidden, "caixas coletadas não reaparecem")
	s2.queue_free()
	await get_tree().process_frame
	SaveManager.delete_slot(MissaoMercado.SAVE_SLOT)


## LAB 03 — lógica do Orion (sem cena).
func test_orion_brain() -> void:
	var b := OrionBrain.new()
	eq(OrionBrain.expression_for("processing"), 6, "humor processando → expressão 6")
	eq(OrionBrain.expression_for("alert"), 4, "humor alerta → expressão 4")
	check(DB.scan_targets.size() >= 6, "alvos de análise carregados")
	var area := str(DB.items["fio_cobre"].get("area", ""))
	var f0 := Game.knowledge.frag(area)
	var bat0 := b.battery()
	var r := b.analyze("item", "fio_cobre")
	check(bool(r.get("ok", false)) and bool(r.get("new", false)), "primeira análise é nova")
	eq(Game.knowledge.frag(area), f0 + 1, "análise nova dá fragmento da área")
	check(Game.knowledge.is_discovered("item", "fio_cobre"), "análise registra descoberta")
	check(b.battery() < bat0, "análise gasta bateria")
	var r2 := b.analyze("item", "fio_cobre")
	check(bool(r2.get("ok", false)) and not bool(r2.get("new", true)), "reanálise não é nova")
	eq(Game.knowledge.frag(area), f0 + 1, "reanálise não repete fragmento")
	check(not bool(b.analyze("target", "nao_existe").get("ok", true)), "alvo inexistente falha")
	var rd := b.analyze("target", "caderno_marquise")
	check(bool(rd.get("ok", false)) and Game.knowledge.is_discovered("document", "caderno_eletricista"), "alvo com documento lê o documento")
	check(Game.get_flag("leu_caderno_eletricista"), "flag do documento")
	eq(OrionBrain.discoveries().size(), 2, "registro lista 2 análises (documento à parte)")
	Game.orion["battery"] = 1.0
	eq(str(b.analyze("item", "sucata").get("reason", "")), "bateria", "sem bateria não analisa")
	b.recharge(10.0)
	check(b.battery() > 1.0, "bateria recarrega voando")
	# dicas progressivas sem entregar a resposta
	var hints: Array = DB.puzzles["circuito_postes"]["hints"]
	for i in hints.size():
		eq(b.hint("circuito_postes"), str(hints[i]), "dica %d" % (i + 1))
	var extra := b.hint("circuito_postes")
	check(extra != "" and not hints.has(extra), "depois das dicas, só encorajamento")
	eq(b.hints_used("circuito_postes"), hints.size(), "dicas usadas contadas")
	var fe := Game.knowledge.frag("energia")
	check(b.reward_puzzle("circuito_postes"), "recompensa do enigma")
	check(Game.get_flag("postes_ligados"), "enigma marca a flag")
	eq(Game.knowledge.frag("energia"), fe + 1, "muitas dicas = 1 fragmento")
	check(not b.reward_puzzle("circuito_postes"), "recompensa só uma vez")
	# falas por regra com intervalo mínimo
	check(b.say("idle", 1000.0, false) != "", "fala contextual")
	eq(b.say("idle", 1010.0, false), "", "respeita o intervalo da fala")
	check(b.say("idle", 1100.0, false) != "", "fala de novo após o intervalo")
	# comunicação local + gancho opcional de IA
	check(b.ask("ambiente").begins_with("Dia "), "relatório ambiental local")
	b.responder = func(_t: String, _c: Dictionary) -> String: return "resposta externa"
	eq(b.ask("ambiente"), "resposta externa", "gancho de IA opcional")
	b.responder = func(_t: String, _c: Dictionary) -> String: return ""
	check(b.ask("ambiente").begins_with("Dia "), "sem resposta externa, volta ao local")
	# persistência
	var d: Dictionary = Game.to_dict()
	Game.new_game("sobrevivente")
	Game.load_from_dict(d)
	eq(b.hints_used("circuito_postes"), hints.size(), "dicas usadas sobrevivem ao save")


## LAB 03 — Orion no mundo: análise, tablet, controle direto e enigmas.
func test_orion_cena() -> void:
	var scene: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	for i in 5:
		await get_tree().physics_frame
	var mission: MissaoMercado = scene.get_node("Missao")
	var player: PlayerController = scene.get_node("Jogador")
	var ctl: OrionController = scene.get_node("OrionCtl")
	var hud: GameHUD = scene.get_node("UI/HUD")
	var orion: OrionFollower = scene.get_node("Orion")
	ctl.scan_time = 0.1
	check(get_tree().get_nodes_in_group(Scannable.GROUP).size() >= 13, "alvos de análise na cena")
	eq(str((await ctl.scan()).get("reason", "")), "indisponivel", "Orion desligado não analisa")
	Game.set_flag("orion_encontrado")
	Game.set_flag("orion_ativo")
	mission.apply_state()
	check(ctl.is_awake(), "Orion religado")
	# análise do carro velho
	player.global_position = Vector3(5.6, 0.3, 3.8)
	for i in 3:
		await get_tree().physics_frame
	check(ctl.scan_hint().contains("Carro"), "botão mostra o alvo próximo (%s)" % ctl.scan_hint())
	var fm := Game.knowledge.frag("mecanica")
	var r: Dictionary = await ctl.scan()
	check(bool(r.get("ok", false)) and str(r.get("name", "")) == "Carro abandonado", "Orion analisa o carro")
	eq(Game.knowledge.frag("mecanica"), fm + 1, "análise vira conhecimento")
	check(Game.quests.objective_done("lab_mercado", 0), "missão segue intacta")
	# tablet
	hud.open_window("orion")
	check(hud.tablet.visible and get_tree().paused, "tablet abre e pausa o jogo")
	for t: Array in OrionTablet.TABS:
		hud.tablet.open_tab(str(t[0]))
		check(hud.tablet._content.get_child_count() > 0, "aba %s tem conteúdo" % t[0])
	hud.tablet.open_tab("descobertas")
	var found := false
	for c in hud.tablet._content.get_children():
		if c is PanelContainer and str((c.get_child(0).get_child(0) as Label).text) == "Carro abandonado":
			found = true
	check(found, "descoberta aparece no tablet")
	var node := ""
	for k: String in DB.knowledge:
		if str(DB.knowledge[k].get("area", "")) == "eletronica" and (DB.knowledge[k].get("requires", []) as Array).is_empty():
			node = k
			break
	Game.knowledge.add_fragments("eletronica", 5)
	hud.tablet.select_node(node)
	check(hud.tablet.study_selected() and Game.knowledge.is_learned(node), "estudar pela árvore do tablet")
	hud.tablet.close()
	check(not get_tree().paused, "fechar o tablet despausa")
	# controle direto até o caderno na marquise
	player.global_position = Vector3(12.4, 0.3, -3.6)
	for i in 3:
		await get_tree().physics_frame
	check(ctl.set_control(true), "entra no controle direto")
	check(not player.input_enabled and ctl.camera.target == orion, "joystick e câmera passam para o Orion")
	var goal: Vector3 = MissaoMercado.SCAN_SPOTS["caderno_marquise"]
	var yaw: float = ctl.camera.global_rotation.y
	for i in 300:
		var to := goal - ctl.control_position()
		if to.length() < 0.6:
			break
		var v := Vector3(to.x, 0, to.z).rotated(Vector3.UP, -yaw)
		ctl.control_step(Vector2(v.x, v.z).limit_length(1.0), clampf(to.y, -1.0, 1.0), 1.0 / 30.0)
		if i % 10 == 0:
			await get_tree().process_frame
	check(ctl.control_position().distance_to(goal) < 1.0, "Orion voou até a marquise (%.2f m)" % ctl.control_position().distance_to(goal))
	for i in 40:
		await get_tree().process_frame
	var rc: Dictionary = await ctl.scan()
	check(bool(rc.get("ok", false)) and Game.knowledge.is_discovered("document", "caderno_eletricista"), "Orion lê o caderno que só ele alcança")
	check(ctl.brain.battery() < 100.0, "pilotar gasta bateria")
	for i in 400:
		ctl.control_step(Vector2(1, 0), 0.0, 1.0 / 30.0)
	var off := ctl.control_position() - player.global_position
	check(Vector2(off.x, off.z).length() <= OrionController.CONTROL_MAX_DIST + 0.01, "limite de sinal do controle")
	check(ctl.set_control(false) and player.input_enabled and ctl.camera.target == player, "volta ao jogador")
	# enigma de teclado e dica
	var pz := hud.open_puzzle("teclado_farmacia")
	check(pz != null and pz.is_open(), "teclado abre")
	check(pz.ask_hint() == str(DB.puzzles["teclado_farmacia"]["hints"][0]), "dica do Orion no enigma")
	check(not pz.enter_code("0000"), "senha errada recusada")
	check(pz.enter_code(str(DB.puzzles["teclado_farmacia"]["code"])) and Game.inventory.count("antibiotico") >= 1, "senha certa dá a recompensa")
	await get_tree().create_timer(1.2).timeout
	check(not pz.is_open(), "enigma fecha sozinho depois de resolvido")
	scene.queue_free()
	await get_tree().process_frame


## Estilo / abandono: entulho determinístico, longe dos pontos da missão, e materiais de desgaste.
func test_abandono_visual() -> void:
	var scene: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	for i in 6:
		await get_tree().physics_frame
	var debris: DebrisScatter = scene.get_node("Entulho")
	var n := debris.total_placed()
	check(n > 300, "entulho espalhado (%d peças)" % n)
	check(debris.placed.size() >= 12, "variedade de entulho (%d tipos)" % debris.placed.size())
	check(debris.get_node_or_null("Pocas") != null, "plano de poças criado")
	var bad := 0
	for c: Node in debris.get_children():
		if c is MultiMeshInstance3D:
			var mm: MultiMesh = (c as MultiMeshInstance3D).multimesh
			for i in mm.instance_count:
				var p: Vector3 = mm.get_instance_transform(i).origin
				for e: Array in debris.exclude:
					var cc: Vector3 = e[0]
					if Vector2(p.x - cc.x, p.z - cc.z).length() < float(e[1]) - 0.01:
						bad += 1
	eq(bad, 0, "nenhum entulho em cima de objetivo, caixa ou Orion")
	var counts: Dictionary = debris.placed.duplicate()
	scene.queue_free()
	await get_tree().process_frame
	var scene2: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene2)
	for i in 6:
		await get_tree().physics_frame
	eq((scene2.get_node("Entulho") as DebrisScatter).placed, counts, "entulho determinístico (mesmo mapa sempre)")
	var asf := 0
	for n2: Node in scene2.get_node("Cenario").find_children("BK_*", "MeshInstance3D", true, false):
		var mi := n2 as MeshInstance3D
		for sidx in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(sidx) as ShaderMaterial
			if m and int(m.get_shader_parameter("surface_kind")) != 0:
				asf += 1
	check(asf >= 8, "superfícies com desgaste (%d)" % asf)
	var player: Node = scene2.get_node("Jogador")
	var styl := 0
	for n3: Node in player.find_children("*", "MeshInstance3D", true, false):
		var mi3 := n3 as MeshInstance3D
		if mi3.get_surface_override_material(0) is ShaderMaterial:
			styl += 1
	check(styl > 0, "Caio com sombreamento estilizado")
	scene2.queue_free()
	await get_tree().process_frame


## LAB 05 — fabricação: desmanche, bancadas, fabricar com tempo, pesquisa, projetos e a missão "Montar a oficina".
func test_fabricacao() -> void:
	var scene: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	for i in 5:
		await get_tree().physics_frame
	var mission: MissaoMercado = scene.get_node("Missao")
	var hud: GameHUD = scene.get_node("UI/HUD")
	check(DB.research.size() >= 5 and DB.blueprints.size() >= 3 and DB.salvage.size() >= 4, "dados de pesquisa, projetos e desmanche")
	# estado pós-missão do mercado
	for f: String in ["orion_encontrado", "orion_ativo", "mercado_aberto", "luzes_mercado", "assentamento_fundado"]:
		Game.set_flag(f)
	Game.settlement.create(MissaoMercado.SETTLEMENT_ID, "Mercado Público", "trapiche")
	check(Game.quests.start("lab_oficina"), "missão Montar a oficina começa")
	# projeto bloqueia receita mesmo com conhecimento
	Game.knowledge.learn("eletricidade_basica", true)
	check(not Game.recipe_known("r_lanterna"), "lanterna travada sem o projeto")
	check(Crafting.block_reason("r_lanterna", "eletronica").begins_with("Requer projeto"), "motivo: falta o projeto")
	# 1. estudar mecânica básica
	Game.knowledge.add_fragments("mecanica", 1)
	check(Game.study("mecanica_basica") and Game.quests.objective_done("lab_oficina", 0), "estudou mecânica básica")
	# 2. desmanche: sem ferramenta não dá; com pé de cabra rende material e projeto
	var r0: bool = await mission.salvage("sv_caixote_1")
	check(not r0, "caixote pregado exige pé de cabra")
	Game.inventory.add("pe_de_cabra", 1)
	for sid: String in MissaoMercado.SALVAGE:
		await mission.salvage(sid)
	check(not (await mission.salvage("sv_carro")), "cada ponto só rende uma vez")
	check(Game.inventory.count("madeira") >= 4 and Game.inventory.count("pregos") >= 4 and Game.inventory.count("sucata") >= 6, "material suficiente para a oficina")
	check(Game.has_blueprint("projeto_lanterna") and Game.recipe_known("r_lanterna"), "gaveta do escritório tinha o projeto da lanterna")
	for i in range(1, 4):
		check(Game.quests.objective_done("lab_oficina", i), "objetivo de coleta %d" % i)
	# 3. montar a oficina (estrutura do assentamento) — a mesa quebrada vira oficina
	var mesa := scene.get_node("Missao/oficina_Mesa_Quebrada") as Node3D
	var ofi := scene.get_node("Missao/oficina_Oficina") as Node3D
	check(mesa.visible and not ofi.visible, "antes: mesa quebrada")
	check(not mission.build_station("bancada_eletronica"), "eletrônica exige a oficina antes")
	check(mission.build_station("oficina") and Game.settlement.is_built(MissaoMercado.SETTLEMENT_ID, "oficina"), "oficina montada")
	check(ofi.visible and not mesa.visible, "depois: oficina completa no mercado")
	check(Game.quests.objective_done("lab_oficina", 4), "objetivo: montar a oficina")
	# 4. fabricar o martelo pela tela da oficina
	mission.use_station("oficina")
	var cp: CraftingPanel = hud.crafting
	check(cp.visible and cp.station == "bancada", "oficina abre a tela de fabricação")
	check(cp.visible_recipes().has("r_martelo"), "martelo aparece na oficina")
	for t: Array in CraftingPanel.TABS:
		cp.open_tab(str(t[0]))
		check(cp._content.get_child_count() > 0, "aba %s tem conteúdo" % t[0])
	check(not (await cp.craft_with_time("r_lanterna")), "lanterna não se faz na oficina (precisa da eletrônica)")
	var ok: bool = await cp.craft_with_time("r_martelo")
	check(ok and Game.inventory.count("martelo") >= 1 and Game.quests.objective_done("lab_oficina", 5), "fabricou o martelo")
	# 5. pesquisa anda com o tempo do jogo
	var rs: ResearchSystem = Game.research
	check(rs.block_reason("pesquisa_circuitos", "bancada", Game.inventory, Game.knowledge) != "", "pesquisa de eletrônica não roda na oficina")
	var ff := Game.knowledge.frag("fisica")
	check(rs.start("pesquisa_alavancas", "bancada"), "começou a pesquisa")
	check(rs.block_reason("pesquisa_motores", "bancada", Game.inventory, Game.knowledge) != "", "uma pesquisa por vez")
	Game.advance_minutes(15.0)
	check(rs.current == "pesquisa_alavancas" and absf(rs.progress() - 0.5) < 0.02, "metade da pesquisa")
	Game.advance_minutes(16.0)
	check(rs.is_done("pesquisa_alavancas") and Game.knowledge.frag("fisica") == ff + 2, "pesquisa concluída dá fragmentos")
	check(Game.quests.is_completed("lab_oficina"), "missão Montar a oficina concluída")
	# pesquisa que ensina e destrava projeto; save no meio
	Game.inventory.add("fio_cobre", 3)
	Game.inventory.add("capacitor", 1)
	Game.inventory.add("sucata", 2)
	check(rs.start("pesquisa_motores", "bancada"), "pesquisa de motores")
	Game.advance_minutes(20.0)
	var d: Dictionary = Game.to_dict()
	Game.new_game("sobrevivente")
	Game.load_from_dict(d)
	check(Game.research.current == "pesquisa_motores" and absf(Game.research.elapsed - 20.0) < 0.5, "pesquisa em andamento sobrevive ao save")
	Game.advance_minutes(45.0)
	check(Game.knowledge.is_learned("motores"), "pesquisa ensinou motores")
	check(Game.research.start("pesquisa_circuitos", "eletronica") and true, "pesquisa de circuitos na eletrônica")
	Game.advance_minutes(61.0)
	check(Game.knowledge.is_learned("circuitos") and Game.has_blueprint("projeto_modulos_orion"), "circuitos + projeto dos módulos do Orion")
	cp.close()
	scene.queue_free()
	await get_tree().process_frame


## LAB 04 — combate: IA de estados, percepção, golpes, ponto fraco, tiro, esquiva, fuga, morte, saque e respawn.
func test_combate() -> void:
	EnemySpawner.enabled = true
	Game.new_game("sobrevivente")
	var scene: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	for i in 5:
		await get_tree().physics_frame
	var player: PlayerController = scene.get_node("Jogador")
	var combat: PlayerCombat = scene.get_node("Combate")
	var spawner: EnemySpawner = scene.get_node("Inimigos")
	eq(spawner.alive().size(), 7, "7 inimigos na rua")
	var s1: Enemy = spawner.get_node("Inimigo_silente_oeste_1")
	var s2: Enemy = spawner.get_node("Inimigo_silente_oeste_2")
	check(s1.state in ["patrulha", "repouso"] and s2.state in ["patrulha", "repouso"], "estados iniciais calmos (%s, %s)" % [s1.state, s2.state])
	# afasta os outros para não interferirem
	for e: Enemy in spawner.alive():
		if e != s1 and e != s2:
			e.process_mode = Node.PROCESS_MODE_DISABLED
	s2.process_mode = Node.PROCESS_MODE_DISABLED
	# audição: barulho perto → investigação
	s1.global_position = Vector3(-14, 0.2, 0)
	Events.noise.emit(Vector3(-10, 0, 0), 8.0)
	check(s1.state == "investigacao", "ouviu barulho e foi investigar")
	# visão: jogador à frente → alerta → perseguição → ataque
	player.global_position = Vector3(-11, 0.3, 0)
	s1._model.rotation.y = PI * 0.5   # olhando para +x (para o jogador)
	s1.think()
	check(s1.state == "alerta", "viu o jogador: alerta")
	var hp0 := Game.survival.health
	for i in 150:
		await get_tree().physics_frame
		if Game.survival.health < hp0:
			break
	check(Game.survival.health < hp0, "silente alcançou e atacou (vida %.0f → %.0f)" % [hp0, Game.survival.health])
	# esquiva dá invulnerabilidade
	Game.survival.stamina = 100.0
	check(combat.dodge() and combat.invulnerable_t > 0.0, "esquiva com invulnerabilidade")
	var hp1 := Game.survival.health
	combat.on_hit(10.0, s1)
	eq(Game.survival.health, hp1, "golpe durante a esquiva não machuca")
	combat.invulnerable_t = 0.0
	# golpe pelas costas dobra o dano no ponto fraco
	eq(str(CombatLogic.melee_weapon().get("id", "")), "cano_metal", "Caio começa com o cano de metal")
	Game.equipment["melee"] = {}
	var w := CombatLogic.melee_weapon()
	eq(str(w.get("name", "")), "Punhos", "sem arma: punhos")
	var front := CombatLogic.damage_to_enemy(w, s1.def, false, false)
	eq(CombatLogic.damage_to_enemy(w, s1.def, true, false), front * 2.0, "ponto fraco: costas dobra o dano")
	Game.inventory.add("pe_de_cabra", 1)
	eq(str(CombatLogic.melee_weapon().get("id", "")), "pe_de_cabra", "pé de cabra vira arma improvisada")
	# bater até matar: saque, XP e missão de matar contam
	s1.process_mode = Node.PROCESS_MODE_DISABLED
	s1.global_position = player.global_position + player.facing() * 1.0
	var xp0: int = int(Game.party.to_dict().get("xp", 0)) if Game.party.to_dict().has("xp") else 0
	var killed := [""]
	Events.enemy_killed.connect(func(t: String) -> void: killed[0] = t, CONNECT_ONE_SHOT)
	for i in 20:
		combat.cooldown_t = 0.0
		Game.survival.stamina = 100.0
		s1.global_position = player.global_position + player.facing() * 1.0
		combat.attack()
		combat.finish_swing()
		if s1.is_dead():
			break
	check(s1.is_dead() and killed[0] == "silente", "silente derrotado")
	check(not s1.is_in_group(Enemy.GROUP), "morto sai do grupo de inimigos")
	# à distância: estilingue com pedras e mira assistida
	s2.process_mode = Node.PROCESS_MODE_INHERIT
	s2.global_position = player.global_position + Vector3(7, 0, 0)
	Game.inventory.add("estilingue", 1)
	Game.inventory.add("pedra", 20)
	check(Game.equip_from_inventory("estilingue"), "equipou o estilingue")
	check(not CombatLogic.ranged_weapon().is_empty(), "arma de longe pronta (com munição)")
	var p0 := Game.inventory.count("pedra")
	combat.cooldown_t = 0.0
	check(combat.attack() >= 0 and Game.inventory.count("pedra") == p0 - 1, "atirou uma pedra")
	# fuga com pouca vida (corredor)
	var c: Enemy = spawner.get_node("Inimigo_corredor_leste")
	c.process_mode = Node.PROCESS_MODE_INHERIT
	c.global_position = player.global_position + Vector3(0, 0, 3)
	c.take_hit(c.max_hp * 0.7, player.global_position, 0.0)
	c._state_t = 0.5
	c.think()
	eq(c.state, "recuo", "corredor ferido recua")
	# Orion analisa o inimigo
	var info := OrionBrain.info("enemy", "brutamontes")
	check(str(info.get("risk", "")).contains("costas"), "Orion conhece o ponto fraco")
	# morte e volta ao abrigo
	Game.settlement.create(MissaoMercado.SETTLEMENT_ID, "Mercado Público", "trapiche")
	combat.invulnerable_t = 0.0
	combat.on_hit(500.0, c)
	check(not Game.is_dead() and Game.survival.health > 0.0 and combat.deaths == 1, "levantou depois de cair")
	check(MissaoMercado.is_inside(player.global_position), "acordou no abrigo (mercado)")
	# inimigo morto não volta ao recarregar
	var d: Dictionary = Game.to_dict()
	scene.queue_free()
	await get_tree().process_frame
	Game.load_from_dict(d)
	var scene2: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene2)
	for i in 3:
		await get_tree().physics_frame
	var sp2: EnemySpawner = scene2.get_node("Inimigos")
	eq(sp2.alive().size(), 6, "o silente morto não renasce")
	scene2.queue_free()
	await get_tree().process_frame
	EnemySpawner.enabled = false


func test_inventario_menu() -> void:
	EnemySpawner.enabled = false
	Game.new_game("sobrevivente")
	var scene: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	for i in 4:
		await get_tree().physics_frame
	var hud: GameHUD = scene.get_node("UI/HUD")
	hud.open_window("inventario")
	var inv := hud.inventory_panel
	check(inv != null and inv.visible, "inventário abre como painel clicável")
	check(inv._grid.get_child_count() == Game.inventory.slots.size(), "uma célula por espaço da mochila")
	Game.inventory.add("agua_garrafa", 1)
	var idx := -1
	for i in Game.inventory.slots.size():
		if not inv._slot(i).is_empty() and str(inv._slot(i)["id"]) == "agua_garrafa":
			idx = i
	inv.select(idx)
	check(inv.selected == idx and inv._detail.get_child_count() >= 3, "tocar num item mostra detalhes e ações")
	var thirst_before: float = Game.survival.thirst
	Game.survival.thirst = 40.0
	check(inv.use_selected() and Game.survival.thirst > 40.0, "botão Usar bebe a água (sede %.0f → %.0f)" % [40.0, Game.survival.thirst])
	Game.survival.thirst = thirst_before
	Game.inventory.add("cano_metal", 1)
	for i in Game.inventory.slots.size():
		if not inv._slot(i).is_empty() and str(inv._slot(i)["id"]) == "cano_metal":
			inv.select(i)
	check(inv.equip_selected() and Game.equipped_id("melee") == "cano_metal", "botão Equipar põe o cano na mão")
	var n_before := Game.inventory.count("garrafa_vazia")
	for i in Game.inventory.slots.size():
		if not inv._slot(i).is_empty() and str(inv._slot(i)["id"]) == "garrafa_vazia":
			inv.select(i)
	check(inv.discard_selected() and Game.inventory.count("garrafa_vazia") == n_before - 1, "botão Descartar remove 1")
	inv.close()
	check(not inv.visible, "inventário fecha")
	var pl: PlayerController = scene.get_node("Jogador")
	for an: String in ["Run", "Walk", "Idle", "Esquiva", "Soco", "Morte"]:
		check(pl.anim != null and pl.anim.has_animation(an), "Caio com animação CC0 %s" % an)
	check(pl.anim.get_animation("Run").track_get_key_count(0) > 10, "corrida CC0 tem quadros de verdade")
	var sem_icone := 0
	for id: String in DB.items:
		if ItemIcons.shape_of(id) == "":
			sem_icone += 1
	check(sem_icone == 0, "todo item tem forma de ícone")
	Game.inventory.add("bandagem", 1)
	var n_band := Game.inventory.count("bandagem")
	Game.survival.health = 50.0
	check(hud.quick_heal() and Game.inventory.count("bandagem") == n_band - 1, "botão CURAR usa a bandagem da mochila")
	scene.queue_free()
	await get_tree().process_frame
	# menu inicial
	var menu: MenuInicial = (load("res://scenes/menus/menu_inicial.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(menu)
	await get_tree().process_frame
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/menus/menu_inicial.tscn", "menu inicial é a cena principal")
	check(menu._buttons.get_child_count() == 5, "menu com Continuar, Novo jogo, Configurações, Créditos, Sair")
	menu._difficulty_buttons()
	await get_tree().process_frame
	check(menu._buttons.get_child_count() == DB.difficulties.size() + 1, "Novo jogo lista as dificuldades")
	menu.queue_free()
	await get_tree().process_frame
	EnemySpawner.enabled = true


## Combat Experience 2.0: janela de acerto, paredes, alcance, combo, pesado, bloqueio/aparo, vários inimigos.
func test_combate2() -> void:
	EnemySpawner.enabled = false
	Game.new_game("sobrevivente")
	var scene: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	for i in 4:
		await get_tree().physics_frame
	var player: PlayerController = scene.get_node("Jogador")
	var combat: PlayerCombat = scene.get_node("Combate")
	player.global_position = Vector3(-2, 0.1, 0.5)
	player.model.rotation.y = PI * 0.5            # olhando para +x
	await get_tree().physics_frame
	var mk := func(pos: Vector3) -> Enemy:
		var e := Enemy.create("brutamontes", pos)
		scene.add_child(e)
		e.process_mode = Node.PROCESS_MODE_DISABLED
		return e
	var e1: Enemy = mk.call(player.global_position + Vector3(1.2, 0, 0))
	await get_tree().physics_frame
	e1.global_position = player.global_position + Vector3(1.2, 0, 0)
	var stam := func() -> void:
		Game.survival.stamina = 100.0
		combat.cooldown_t = 0.0
	stam.call()
	var hp0 := e1.hp
	check(combat.attack() == 0, "golpe iniciado")
	eq(e1.hp, hp0, "sem dano antes da janela de acerto")
	combat.finish_swing()
	check(e1.hp < hp0, "acertou na janela (%.0f → %.0f)" % [hp0, e1.hp])
	# longe demais: nada
	e1.global_position = player.global_position + Vector3(4.5, 0, 0)
	stam.call()
	var hp1 := e1.hp
	combat.attack()
	eq(combat.finish_swing(), 0, "fora do alcance da arma não acerta")
	eq(e1.hp, hp1, "nenhum dano a distância indevida")
	# parede no meio
	e1.global_position = player.global_position + Vector3(1.5, 0, 0)
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.2, 3, 3)
	cs.shape = bs
	wall.add_child(cs)
	scene.add_child(wall)
	wall.global_position = player.global_position + Vector3(0.75, 1.0, 0)
	await get_tree().physics_frame
	stam.call()
	combat.attack()
	eq(combat.finish_swing(), 0, "parede bloqueia o golpe")
	wall.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	# combo de 3: o 3º é mais forte
	e1.global_position = player.global_position + Vector3(1.2, 0, 0)
	var dmgs: Array[float] = []
	for k in 3:
		stam.call()
		combat.attack()
		var before := e1.hp
		combat.finish_swing()
		dmgs.append(before - e1.hp)
	check(combat.combo_step == 3, "combo chegou ao 3º golpe")
	check(dmgs[2] > dmgs[0] * 1.3, "3º golpe mais forte (%.1f > %.1f)" % [dmgs[2], dmgs[0]])
	check(e1.is_staggered(), "3º golpe atordoa")
	# pesado: mais dano e atordoa
	e1._stagger_t = 0.0
	combat._combo_t = 0.0
	stam.call()
	var st0 := Game.survival.stamina
	check(combat.attack(true) == 0, "golpe pesado iniciado")
	check(Game.survival.stamina < st0 - 8.0, "pesado gasta mais fôlego")
	var b2 := e1.hp
	combat.finish_swing()
	check(b2 - e1.hp > dmgs[0] * 1.5 and e1.is_staggered(), "pesado: mais dano (%.1f) e atordoa" % (b2 - e1.hp))
	# vários inimigos no arco
	var e2: Enemy = mk.call(Vector3.ZERO)
	await get_tree().physics_frame
	e2.global_position = player.global_position + Vector3(1.1, 0, 0.6)
	e1.global_position = player.global_position + Vector3(1.1, 0, -0.5)
	stam.call()
	combat._combo_t = 0.0
	combat.attack()
	eq(combat.finish_swing(), 2, "um golpe acerta dois inimigos à frente")
	# classes de arma: faca (leve) acerta só 1; pesado do martelo acerta os dois e gasta mais
	Game.inventory.add("faca", 1)
	Game.equip_from_inventory("faca")
	eq(str(CombatLogic.weapon_class(CombatLogic.melee_weapon()).get("targets", 0)), "1", "faca é arma leve (1 alvo)")
	e2.global_position = player.global_position + player.facing() * 1.0 + Vector3(0, 0, 0.3)
	e1.global_position = player.global_position + player.facing() * 1.0 - Vector3(0, 0, 0.3)
	stam.call()
	combat._combo_t = 0.0
	combat.attack()
	eq(combat.finish_swing(), 1, "arma leve para no primeiro alvo")
	check(Engine.time_scale in [0.05, 0.3, 1.0], "congelamento de impacto usa time_scale")
	await get_tree().create_timer(0.5, true, false, true).timeout
	eq(Engine.time_scale, 1.0, "congelamento de impacto volta ao normal")
	Game.inventory.add("martelo", 1)
	Game.equip_from_inventory("martelo")
	eq(str(CombatLogic.melee_weapon().get("class", "")), "pesado", "martelo é arma pesada")
	e2.global_position = player.global_position + player.facing() * 1.0 + Vector3(0, 0, 0.3)
	e1.global_position = player.global_position + player.facing() * 1.0 - Vector3(0, 0, 0.3)
	stam.call()
	combat._combo_t = 0.0
	combat.attack()
	eq(combat.finish_swing(), 2, "arma pesada acerta os dois")
	await get_tree().create_timer(0.2, true, false, true).timeout
	# aviso do golpe inimigo
	e1.process_mode = Node.PROCESS_MODE_INHERIT
	e1._stagger_t = 0.0
	e1.target = player
	e1._attack()
	check(e1.telegraphing and e1._warn != null and e1._warn.visible, "inimigo avisa o golpe (!)")
	await get_tree().create_timer(0.6).timeout
	check(not e1.telegraphing, "aviso some depois do golpe")
	e1.process_mode = Node.PROCESS_MODE_DISABLED
	# bloqueio e aparo
	combat.set_block(true)
	check(combat.blocking and player.speed_mult < 1.0, "bloqueando e mais lento")
	combat._block_t = 1.0
	Game.survival.health = 100.0
	e1.global_position = player.global_position + player.facing() * 1.2
	combat.on_hit(20.0, e1)
	check(Game.survival.health >= 94.0, "bloqueio reduz o dano (vida %.0f)" % Game.survival.health)
	combat._block_t = 0.0
	e2._stagger_t = 0.0
	var h2 := Game.survival.health
	e2.global_position = player.global_position + player.facing() * 1.2
	combat.on_hit(20.0, e2)
	check(Game.survival.health == h2 and e2.is_staggered(), "aparo perfeito: sem dano e inimigo atordoado")
	combat.set_block(false)
	check(not combat.blocking and player.speed_mult == 1.0, "soltou a guarda")
	# inimigo atrás da parede não acerta o Caio
	var wall2 := StaticBody3D.new()
	var cs2 := CollisionShape3D.new()
	cs2.shape = bs
	wall2.add_child(cs2)
	scene.add_child(wall2)
	e1._stagger_t = 0.0
	e1.global_position = player.global_position + Vector3(1.5, 0, 0)
	wall2.global_position = player.global_position + Vector3(0.75, 1.0, 0)
	await get_tree().physics_frame
	check(not e1._line_clear(player.global_position), "inimigo enxerga a parede entre ele e o Caio")
	# IA: saqueador chama aliados com a ÚLTIMA posição vista; infectado guincha
	var r1 := Enemy.create("saqueador", player.global_position + Vector3(-6, 0, 6))
	var r2 := Enemy.create("saqueador", player.global_position + Vector3(-12, 0, 8))
	scene.add_child(r1)
	scene.add_child(r2)
	r1.process_mode = Node.PROCESS_MODE_DISABLED
	r2.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().physics_frame
	r1.last_seen = Vector3(3, 0, 3)
	r1._set_state("alerta")
	check(r2.state == "investigacao" and r2.last_seen.is_equal_approx(Vector3(3, 0, 3)), "saqueador avisou o aliado (vai investigar a última posição vista)")
	var heard := [false]
	var cb := func(_p: Vector3, _r: float) -> void: heard[0] = true
	Events.noise.connect(cb)
	e2._set_state("repouso")
	e2._set_state("alerta")
	Events.noise.disconnect(cb)
	check(heard[0], "infectado guincha ao ver o Caio")
	# navegação: desvia da parede em vez de empurrar
	wall2.global_position = r1.global_position + Vector3(0.9, 1.0, 0)
	await get_tree().physics_frame
	var dir := r1._steer(Vector3(1, 0, 0), 0.016)
	check(dir.dot(Vector3(1, 0, 0)) < 0.95 and r1._ray_free(r1.get_world_3d().direct_space_state, r1.global_position + Vector3(0, 0.6, 0), dir), "antena desvia do obstáculo")
	# cobertura: atirador ferido acha ponto escondido atrás da parede
	var cov: Variant = r1.find_cover(r1.global_position + Vector3(8, 0, 0))
	check(cov != null, "atirador acha cobertura atrás da parede")
	scene.queue_free()
	await get_tree().process_frame
	EnemySpawner.enabled = true


# ------------------------------------------------------------------ mundo semiaberto (bloco 1)

func test_mundo_setores() -> void:
	var l := BairroLayout.load_default()
	check(l.buildings.size() > 500, "bairro com casario (%d prédios)" % l.buildings.size())
	check(l.pois.size() >= 5, "pontos de interesse no bairro (%d)" % l.pois.size())
	eq(l.bounds.size.x, 704.0, "bairro de 11 setores de 64 m (~0,5 km²)")
	var l2 := BairroLayout.load_default()
	eq(l2.buildings.size(), l.buildings.size(), "mesma semente → mesmo bairro")
	var bad := 0
	for b: Dictionary in l.buildings:
		var r: Rect2 = b["rect"]
		if r.intersects(l.core):
			bad += 1
		for st: Dictionary in l.streets:
			if r.grow(-0.05).intersects(st["rect"] as Rect2):
				bad += 1
	eq(bad, 0, "nenhum prédio em cima da rua ou da Vila do Trapiche")
	eq(l.sector_of(Vector3(31, 0, -31)), Vector2i(0, 0), "setor central")
	eq(l.sector_of(Vector3(33, 0, 0)), Vector2i(1, 0), "setor leste")
	check(l.enemies_in(Vector2i.ZERO).is_empty(), "setor central usa os inimigos da cena feita à mão")
	check(not l.enemies_in(Vector2i(2, 1)).is_empty(), "setores de fora têm hordas")
	eq(l.street_name_at(Vector3(60, 0, 0.5)), "Avenida do Trapiche", "nome da rua sob o Caio")
	# cena com o bairro carregando em volta
	EnemySpawner.enabled = false
	Game.new_game("sobrevivente")
	var scene: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	for i in 3:
		await get_tree().physics_frame
	var st: WorldStreamer = scene.get_node("Bairro")
	check(st != null, "WorldStreamer na cena")
	check(st.loaded.size() >= 9, "anel 3×3 montado na hora (%d)" % st.loaded.size())
	for i in 30:
		await get_tree().process_frame
	eq(st.loaded.size(), 25, "5×5 setores montados (um por quadro)")
	var player: PlayerController = scene.get_node("Jogador")
	# chão de verdade fora da cena feita à mão: o Caio anda pela avenida até o setor vizinho
	player.global_position = Vector3(40, 0.5, 0)
	for i in 40:
		await get_tree().physics_frame
	check(player.is_on_floor() and player.global_position.y > -0.2, "chão no setor vizinho (y=%.2f)" % player.global_position.y)
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(40, 5, 5), Vector3(40, -2, 5))
	var hit := space.intersect_ray(q)
	check(not hit.is_empty() and absf((hit["position"] as Vector3).y - 0.15) < 0.02, "calçada da avenida continua na mesma altura (0,15)")
	# prédio sólido
	var b0: Dictionary = l.buildings_in(Vector2i(1, 0))[0]
	var c0: Vector2 = (b0["rect"] as Rect2).get_center()
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(c0.x, 30, c0.y), Vector3(c0.x, -1, c0.y))
	var h2 := space.intersect_ray(q2)
	check(not h2.is_empty() and (h2["position"] as Vector3).y > 2.0, "prédio gerado tem colisão")
	# andar para longe descarrega e carrega sem tela de carregamento
	player.global_position = Vector3(64 * 3, 0.5, 0)
	for i in 40:
		await get_tree().process_frame
	check(st.current == Vector2i(3, 0), "setor atual acompanha o Caio")
	check(not st.loaded.has(Vector2i(-1, 0)), "setor longe foi descarregado")
	var all_in := true
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			all_in = all_in and st.loaded.has(Vector2i(3 + dx, dz))
	check(all_in and st.loaded.size() <= 35, "5×5 em volta montados (+ folga na divisa: %d)" % st.loaded.size())
	check(Game.world.get("setores_vistos", []).has("3,0"), "setor visitado registrado para o mapa")
	var feats: Array = st.map_features(player.global_position, 60.0)
	check(feats.size() > 10, "minimapa recebe ruas e quadras do bairro")
	var mesh := (st.loaded[Vector2i(3, 0)] as Node).get_node("Malha") as MeshInstance3D
	check(mesh.mesh.get_surface_count() <= 12, "setor combinado por material (%d superfícies)" % mesh.mesh.get_surface_count())
	scene.queue_free()
	await get_tree().process_frame


func test_camera_visao() -> void:
	EnemySpawner.enabled = false
	Game.new_game("sobrevivente")
	var scene: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	for i in 3:
		await get_tree().physics_frame
	var cam: CameraRig = scene.get_node("Camera")
	var player: PlayerController = scene.get_node("Jogador")
	check(cam.far >= 200.0, "câmera vê o bairro até a névoa")
	# prédio colado atrás do Caio (entre ele e a câmera): a câmera sobe
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(6, 8, 6)
	cs.shape = bs
	wall.add_child(cs)
	scene.add_child(wall)
	player.global_position = Vector3(0, 0.1, 0)
	cam.snap()
	var back := (cam.global_position - player.global_position)
	back.y = 0.0
	wall.global_position = player.global_position + back.normalized() * 5.0 + Vector3(0, 4, 0)
	for i in 40:
		await get_tree().process_frame
	check(cam.occluded, "câmera percebe o prédio tapando o Caio")
	check(cam.current_pitch() > cam.pitch_deg + 5.0, "câmera sobe para olhar por cima (%.0f°)" % cam.current_pitch())
	wall.queue_free()
	for i in 4:
		await get_tree().physics_frame
	for i in 120:
		await get_tree().process_frame
	check(not cam.occluded, "liberou: volta ao normal")
	# combate: inimigo alerta perto → afasta a câmera
	var d0 := cam.distance
	var e := Enemy.create("silente", player.global_position + Vector3(3, 0, 0))
	scene.add_child(e)
	e.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().physics_frame
	e.state = "perseguicao"
	for i in 90:
		await get_tree().process_frame
	check(cam.in_combat and cam.distance > d0 + 1.0, "briga por perto: enquadra mais (%.1f → %.1f m)" % [d0, cam.distance])
	scene.queue_free()
	await get_tree().process_frame


func test_combate3() -> void:
	EnemySpawner.enabled = false
	Game.new_game("sobrevivente")
	var scene: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	for i in 3:
		await get_tree().physics_frame
	var player: PlayerController = scene.get_node("Jogador")
	var combat: PlayerCombat = scene.get_node("Combate")
	player.global_position = Vector3(-2, 0.1, 0.5)
	await get_tree().physics_frame
	# vez de atacar: na horda, só 2 batem ao mesmo tempo (Sobrevivente); os outros cercam
	Enemy._tokens.clear()
	var horde: Array = []
	for i in 5:
		var a := TAU * i / 5.0
		var e := Enemy.create("silente", player.global_position + Vector3(cos(a), 0, sin(a)) * 1.3)
		scene.add_child(e)
		e.process_mode = Node.PROCESS_MODE_DISABLED
		e.target = player
		horde.append(e)
	await get_tree().physics_frame
	eq(Enemy.max_attackers(), 2, "Sobrevivente: 2 atacantes por vez")
	for e: Enemy in horde:
		e.state = "perseguicao"
		e.last_seen = player.global_position
	for e: Enemy in horde:
		e.think()
	var attacking := horde.filter(func(x: Enemy) -> bool: return x.state == "ataque").size()
	var circling := horde.filter(func(x: Enemy) -> bool: return x.state == "cercar").size()
	eq(attacking, 2, "só dois atacam")
	eq(circling, 3, "três cercam esperando a vez")
	(horde[0] as Enemy if (horde[0] as Enemy).state == "ataque" else horde.filter(func(x: Enemy) -> bool: return x.state == "ataque")[0] as Enemy).take_hit(9999.0, player.global_position)
	var waiting: Enemy = horde.filter(func(x: Enemy) -> bool: return x.state == "cercar")[0]
	waiting.think()
	check(waiting.state == "perseguicao" or waiting.state == "ataque", "um atacante caiu: quem cercava ganha a vez")
	for e: Enemy in horde:
		e.queue_free()
	await get_tree().physics_frame
	Enemy._tokens.clear()
	# casca-grossa: crosta na frente reduz o dano; pelas costas não
	var b := Enemy.create("brutamontes", player.global_position + Vector3(3, 0, 0))
	scene.add_child(b)
	b.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().physics_frame
	b._face(player.global_position)
	var h0 := b.hp
	b.take_hit(20.0, player.global_position)
	var front := h0 - b.hp
	var h1 := b.hp
	b.take_hit(20.0, b.global_position + (b.global_position - player.global_position))
	var back := h1 - b.hp
	check(front < back * 0.6, "crosta: frente %.0f × costas %.0f" % [front, back])
	# investida com aviso no chão; bater na parede deixa tonto
	b.process_mode = Node.PROCESS_MODE_INHERIT
	b.target = player
	b._special_cd = 0.0
	b._stagger_t = 0.0
	b.global_position = player.global_position + Vector3(8, 0, 0)
	await get_tree().physics_frame
	check(b._try_special(player.global_position, 8.0), "casca-grossa começa a investida de longe")
	check(b.telegraphing and b._lane != null and b._lane.visible, "faixa de aviso no chão antes da investida")
	combat.invulnerable_t = 5.0
	await get_tree().create_timer(Enemy.CHARGE_WINDUP + 0.1).timeout
	check(b.is_rushing() or b.global_position.distance_to(player.global_position) < 6.0, "investiu na direção do Caio")
	b.queue_free()
	# bote do corredor
	var c := Enemy.create("corredor", player.global_position + Vector3(4, 0, 0))
	scene.add_child(c)
	c.target = player
	await get_tree().physics_frame
	c._special_cd = 0.0
	check(c._try_special(player.global_position, 4.0), "corredor dá o bote de média distância")
	c.queue_free()
	# alvo marcado: anel no chão sob o inimigo mais perto
	var t := Enemy.create("silente", player.global_position + player.facing() * 2.0)
	scene.add_child(t)
	t.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().physics_frame
	combat._focus_t = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	check(combat.focus_target == t and combat._ring != null and combat._ring.visible, "anel de alvo no inimigo mais perto")
	check(t._bar.visible, "barra de vida do alvo à mostra")
	t.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	combat._focus_t = 0.0
	await get_tree().process_frame
	check(combat._ring == null or not combat._ring.visible, "sem inimigo perto: anel some")
	# hordas voltam no dia seguinte (setores do bairro)
	var sp := EnemySpawner.new()
	sp.area_key = "setor_teste"
	sp.respawn_days = 1
	sp._record_death("x1")
	check(sp.is_dead_id("x1"), "morto continua morto no mesmo dia")
	Game.day += 1
	check(not sp.is_dead_id("x1"), "no dia seguinte a horda volta")
	sp.free()
	scene.queue_free()
	await get_tree().process_frame


func test_animacoes() -> void:
	for path: String in ["res://assets/models/personagens/caio.glb", "res://assets/models/inimigos/silente.glb", "res://assets/models/inimigos/saqueador.glb"]:
		var m: Node3D = (load(path) as PackedScene).instantiate()
		check(CharAnims.apply(m), "animações aplicadas: " + path.get_file())
		var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for an: String in ["Idle", "Walk", "Run", "Sprint", "Soco", "Esquiva", "Dano", "Morte", "Chute"]:
			check(ap.has_animation(an), "%s tem %s" % [path.get_file(), an])
			if ap.has_animation(an):
				check(not CharAnims._is_static(ap.get_animation(an)), "%s: %s mexe de verdade (não é pose T parada)" % [path.get_file(), an])
		m.free()


# ------------------------------------------------------------------ combate dos RPGs (docs/estudo_combate_rpg.md)

func test_combate4() -> void:
	EnemySpawner.enabled = false
	Game.new_game("sobrevivente")
	var scene: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	for i in 3:
		await get_tree().physics_frame
	var player: PlayerController = scene.get_node("Jogador")
	var combat: PlayerCombat = scene.get_node("Combate")
	var hud: GameHUD = scene.get("hud")
	player.global_position = Vector3(-2, 0.1, 0.5)
	await get_tree().physics_frame
	var stam := func() -> void: Game.survival.stamina = 100.0
	var mk := func(tp: String, dist: float) -> Enemy:
		var e := Enemy.create(tp, player.global_position + player.facing() * dist)
		scene.add_child(e)
		e.process_mode = Node.PROCESS_MODE_DISABLED
		e.target = player
		return e
	# o golpe toca o Soco (o avanço não pode trocar pela Esquiva)
	stam.call()
	combat.attack()
	await get_tree().process_frame
	eq(player.anim.current_animation, "Golpe", "golpe com arma mostra a animação de golpe")
	# fila de toque: o toque durante o golpe sai sozinho depois
	combat.attack()
	check(not combat._buffer.is_empty(), "toque durante o golpe fica guardado")
	for i in 40:
		await get_tree().create_timer(0.03, true, false, true).timeout
		if combat.swing.get("step", 1) == 2:
			break
	eq(int(combat.swing.get("step", 0)), 2, "toque guardado vira o 2º golpe do combo")
	combat.finish_swing()
	combat.cooldown_t = 0.0
	# esquiva cancela o golpe
	stam.call()
	combat._combo_t = 0.0
	combat.attack()
	check(not combat.swing.is_empty(), "golpe em andamento")
	stam.call()
	check(combat.dodge() and combat.swing.is_empty() and combat.cooldown_t <= 0.0, "esquiva cancela o golpe (God of War)")
	# golpe de investida logo depois da esquiva
	stam.call()
	combat.attack()
	check(bool(combat.swing.get("dash", false)), "atacar logo após esquivar = golpe de investida (Hades)")
	combat.finish_swing()
	combat.cooldown_t = 0.0
	combat._dodge_age = 99.0
	# sequência (FreeFlow): sobe com acertos, zera ao apanhar
	combat._on_landed(1)
	combat._on_landed(1)
	combat._on_landed(1)
	check(combat.chain >= 3 and combat.chain_bonus() > 1.1, "sequência dá bônus de dano (×%.2f)" % combat.chain_bonus())
	await get_tree().process_frame
	check(hud._chain_label.text.contains("SEQUÊNCIA"), "HUD mostra a sequência")
	combat.invulnerable_t = 0.0
	combat.on_hit(2.0, null)
	eq(combat.chain, 0, "apanhou: sequência zera")
	Game.survival.health = Game.survival.max_health
	# postura: enche, quebra, golpe de misericórdia ×3
	var e := mk.call("silente", 1.0) as Enemy
	await get_tree().physics_frame
	check(e.max_posture > 0.0, "inimigo tem postura (%.0f)" % e.max_posture)
	e.add_posture(e.max_posture * 0.5)
	check(not e.is_broken() and e._pbar_fg.visible, "postura parcial aparece na barra amarela")
	e.add_posture(e.max_posture)
	check(e.is_broken() and e.is_staggered(), "postura cheia: QUEBRADO e atordoado")
	var hp0 := e.hp
	var w := CombatLogic.melee_weapon()
	var normal := CombatLogic.damage_to_enemy(w, e.def, false, false)
	stam.call()
	combat._combo_t = 0.0
	combat.chain = 0
	combat.attack()
	combat.finish_swing()
	check(e.is_dead() or hp0 - e.hp >= normal * 2.5, "golpe de misericórdia (%.0f de dano, normal %.0f)" % [hp0 - e.hp, normal])
	e.queue_free()
	await get_tree().process_frame
	combat.cooldown_t = 0.0
	# esquiva perfeita de verdade: o inimigo começa o golpe, o Caio esquiva no último instante
	var b := mk.call("silente", 1.2) as Enemy
	b.process_mode = Node.PROCESS_MODE_INHERIT
	b.state = "ataque"
	await get_tree().physics_frame
	combat.counter_t = 0.0
	b._attack()
	await get_tree().create_timer(Enemy.WINDUP_MELEE - 0.12).timeout
	stam.call()
	combat.dodge()
	await get_tree().create_timer(0.25, true, false, true).timeout
	check(combat.counter_t > 0.0, "esquiva no último instante = ESQUIVA PERFEITA (contra-ataque liberado)")
	check(combat.fury > 0.0, "esquiva perfeita carrega a adrenalina")
	await get_tree().create_timer(0.6, true, false, true).timeout
	eq(Engine.time_scale, 1.0, "câmera lenta da esquiva perfeita acaba")
	b.queue_free()
	await get_tree().process_frame
	# chute: empurra, enche postura, interrompe preparo, tem recarga
	var k := mk.call("silente", 1.4) as Enemy
	await get_tree().physics_frame
	k.telegraphing = true
	combat.kick_cd = 0.0
	stam.call()
	eq(combat.kick(), 1, "chute acerta quem está na frente")
	check(k.posture >= k.max_posture * 0.35 and k.is_staggered() and not k.telegraphing, "chute enche postura e interrompe o golpe")
	eq(combat.kick(), -1, "chute tem recarga")
	await get_tree().process_frame
	await get_tree().process_frame
	check(hud._kick_btn.fill < 0.2, "botão do chute mostra a recarga (%.2f, cd %.2f)" % [hud._kick_btn.fill, combat.kick_cd])
	check(player.anim.current_animation == "Chute", "animação de chute")
	k.queue_free()
	await get_tree().process_frame
	# adrenalina: carrega lutando, ativa com onda, deixa mais forte e sem gasto de fôlego
	combat.fury = 0.0
	combat.fury_t = 0.0
	check(not combat.activate_fury(), "adrenalina vazia não ativa")
	combat.add_fury(100.0)
	check(combat.fury_ready(), "adrenalina cheia")
	var a1 := mk.call("silente", 2.0) as Enemy
	await get_tree().physics_frame
	check(combat.activate_fury(), "ativou a adrenalina")
	check(a1.is_staggered() and a1.hp < a1.max_hp, "onda da adrenalina atordoa quem está perto")
	await get_tree().create_timer(0.5, true, false, true).timeout
	Game.survival.stamina = 10.0
	combat._combo_t = 0.0
	combat.cooldown_t = 0.0
	combat.attack()
	check(not combat.swing.is_empty() and Game.survival.stamina >= 9.9, "adrenalina: golpe sem gastar fôlego")
	combat.finish_swing()
	a1.queue_free()
	combat.fury_t = 0.01
	await get_tree().create_timer(0.1, true, false, true).timeout
	check(combat.fury_t <= 0.0, "adrenalina acaba")
	hud.show_combat_event("TESTE")
	eq(hud._event_label.text, "TESTE", "letreiro de evento de combate")
	Engine.time_scale = 1.0
	scene.queue_free()
	await get_tree().process_frame
