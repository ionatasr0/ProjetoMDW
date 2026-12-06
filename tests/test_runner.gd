extends Node
## Executor de testes headless do MDW.
## Uso: godot --headless --path . res://tests/test_runner.tscn
## Sai com código 0 se tudo passar, 1 se houver falhas.

var passed := 0
var failed := 0
var failures: PackedStringArray = []
var _current := ""


func _ready() -> void:
	await get_tree().process_frame
	var suites: Array[Callable] = [
		test_data_integrity, test_inventory, test_survival, test_knowledge, test_crafting,
		test_machine_repair, test_quests, test_settlement, test_party, test_dialogue,
		test_save_roundtrip, test_save_corruption, test_puzzles_solvable, test_regions_layout,
		test_cena_teste, test_missao_mercado,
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
	check(Game.get_flag("orion_ativo"), "religar o Orion")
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
	eq(cam.yaw_deg, 45.0, "câmera girada 45°")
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
	check(Game.quests.is_active("lab_mercado"), "missão iniciada")
	var go := func(pos: Vector3) -> void:
		player.global_position = Vector3(pos.x + 0.6, 0.3, pos.z + 0.4)
	go.call(MissaoMercado.ORION_REST)
	await get_tree().physics_frame
	await get_tree().process_frame
	mission.interact()
	check(Game.quests.objective_done("lab_mercado", 0), "objetivo: encontrar Orion")
	# analisar antes das peças não diagnostica
	go.call(Vector3(MissaoMercado.PANEL_POS.x, 0, MissaoMercado.PANEL_POS.z + 0.6))
	await get_tree().physics_frame
	await get_tree().process_frame
	mission.interact()
	check(not MachineRepair.is_diagnosed("gerador_mercado"), "painel exige as peças antes")
	for pid: String in MissaoMercado.PICKUPS:
		go.call(MissaoMercado.PICKUPS[pid]["pos"])
		await get_tree().physics_frame
		await get_tree().process_frame
		mission.interact()
	eq(Game.inventory.count("fio_cobre"), 2, "coletou 2 fios")
	for i in 5:
		check(Game.quests.objective_done("lab_mercado", i), "objetivo %d concluído" % i)
	# salva no meio da missão e confere o carregamento depois
	mission.save_game()
	check(SaveManager.has_save(MissaoMercado.SAVE_SLOT), "save gravado")
	go.call(Vector3(MissaoMercado.PANEL_POS.x, 0, MissaoMercado.PANEL_POS.z + 0.6))
	await get_tree().physics_frame
	await get_tree().process_frame
	mission.interact()
	await get_tree().create_timer(3.0).timeout
	check(MachineRepair.is_diagnosed("gerador_mercado"), "Orion diagnosticou pelo painel")
	check(Game.quests.objective_done("lab_mercado", 5), "objetivo: análise do painel")
	go.call(MissaoMercado.GEN_POS + Vector3(0, 0, 1.0))
	await get_tree().physics_frame
	await get_tree().process_frame
	mission.interact()
	await get_tree().create_timer(1.6).timeout
	check(Game.is_machine_repaired("gerador_mercado"), "gerador reparado")
	check(Game.get_flag("luzes_mercado"), "luzes acesas")
	check(Game.quests.is_completed("lab_mercado"), "missão concluída")
	var luz := scene.get_node("Cenario").find_child("LUZ_Mercado", true, false) as Node3D
	check(luz != null and luz.visible, "malha das luzes do mercado visível")
	scene.queue_free()
	await get_tree().process_frame
	# carregar: volta ao estado salvo (peças coletadas, gerador ainda quebrado)
	check(SaveManager.load_game(MissaoMercado.SAVE_SLOT), "carrega save")
	var s2: Node = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(s2)
	for i in 5:
		await get_tree().physics_frame
	check(Game.get_flag("orion_ativo") and (s2.get_node("Orion") as OrionFollower).awake, "Orion ativo após carregar")
	eq(Game.inventory.count("fio_cobre"), 2, "inventário restaurado")
	check(not Game.is_machine_repaired("gerador_mercado"), "gerador volta ao estado do save")
	check(Game.quests.is_active("lab_mercado") and Game.quests.objective_done("lab_mercado", 4), "progresso da missão restaurado")
	var hidden := true
	for pid: String in MissaoMercado.PICKUPS:
		hidden = hidden and not (s2.get_node("Missao/" + pid) as Node3D).visible
	check(hidden, "caixas coletadas não reaparecem")
	s2.queue_free()
	await get_tree().process_frame
	SaveManager.delete_slot(MissaoMercado.SAVE_SLOT)
