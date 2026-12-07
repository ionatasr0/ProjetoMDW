extends "res://scripts/test_scene/cena_teste.gd"
## Two exclusive streamed districts. Game owns the serializable expedition state.
var slot_id := "astra"
const QUEST_ID := "astra_rede"
const CITY := {"ilheus": "Ilhéus · Cais do Cacau", "maceio": "Maceió · Orla da Lagoa"}
const TITLES := {
	"ilheus": ["ARMAZÉM DE CACAU", "CASA DO TELÉGRAFO", "OFICINA DO CAIS", "COMPANHIA DAS DOCAS"],
	"ilheus_interior": ["ESCOLA RURAL", "CASA DA FAZENDA", "POSTO DE SAÚDE", "LABORATÓRIO DO CACAU"],
	"maceio_interior": ["ARQUIVO UNIVERSITÁRIO", "HOSPITAL ESCOLA", "CENTRO DE PESQUISA", "DISTRITO INDUSTRIAL"],
	"maceio": ["MERCADO DA LAGOA", "POSTO DE SAÚDE", "ESTAÇÃO LIMNOLÓGICA", "CENTRAL DE TRANSPORTE"]
}
const PIER := Vector3(10.5,.3,9)
const BASE := Vector3(3,.3,-9)
const SUPPLY := Vector3(-13,.45,-10)
const MODELS := "res://assets/models/astra/"
const INLAND_NAME := {"ilheus":"Ilhéus · Estrada do Cacau","maceio":"Maceió · Campus da Lagoa"}
const GATE := Vector3(-25,.2,-6)
const ARCHIVE := Vector3(-36,.22,-10)
var sector: String
var inland := false
var city: String
var state: Dictionary
var car: AstraFieldCar
var courier: Node3D
const CLINIC := Vector3(-12,.22,-12.8)
var patient: Node3D
var engineer: Node3D
var lantern: MeshInstance3D
var items: Array[AstraGroundItem] = []
var facades: Array[Node3D] = []
var centers: Array
var exposure_clock := 0.0
var last_phase := -1
var depot: AstraQuayDepot
var survey := AstraStreetSurvey.new()
var service_street: AstraAbandonedStreet
var context_clock := 0.0


func _ready() -> void:
	if not Game.active_session:
		Game.new_game("sobrevivente")
	Game.set_flag("orion_ativo")
	city = str(Game.world.region)
	if not CITY.has(city):
		city = "ilheus"
	Game.world.region = city
	slot_id = "astra_pista" if Game.world.get("astra_pista",false) else "astra"
	Game.current_slot = slot_id
	inland = bool(Game.world.get("astra_interior",false))
	sector = city + ("_interior" if inland else "")
	state = Game.region_state(sector)
	Game.settlement.create(city, CITY[city], city)
	Game.quests.start(QUEST_ID)
	Game.quests.tracked = QUEST_ID
	_setup_environment()
	_build_district()
	service_street = AstraAbandonedStreet.new()
	service_street.sector = sector
	add_child(service_street)
	survey.configure(sector,state)
	add_child(survey)
	_build_horizon()
	get_node("Horizonte").scale = Vector3(1.9,1,1.4)
	player = PlayerController.new()
	add_child(player)
	var at: Array = state.get("position", [-10,.3,.5])
	player.position = Vector3(at[0],at[1],at[2])
	if sector=="ilheus":
		depot = AstraQuayDepot.new()
		add_child(depot)
		depot.build_front(_apply_materials)
		if MissaoMercado.is_inside(player.position):
			depot.load_room()
	orion = OrionFollower.new()
	orion.name = "Orion"
	add_child(orion)
	Stylize.apply_tree(player,.4,.25)
	Stylize.apply_tree(orion,.35,0)
	orion.target = player
	orion.position = player.position + Vector3(1,1.5,1)
	camera = CameraRig.new()
	camera.target = player
	camera.pitch_deg = 27
	camera.distance = 13
	add_child(camera)
	camera.make_current()
	player.camera = camera
	_build_ui()
	joystick.radius = 76 * float(Settings.get_value("touch_scale"))
	joystick.dead_zone = float(Settings.get_value("field_dead_zone"))
	joystick.modulate.a = float(Settings.get_value("touch_opacity"))
	hud.set_region_name(INLAND_NAME[city] if inland else CITY[city])
	hud.map_features = [{"rect":Rect2(-46,-4,92,8),"color":Color("#555858")},
		{"rect":Rect2(-46,8,92,16),"color":Color("#748756") if inland else Color("#538b89")}]
	hud.map_features.append({"rect":AstraAbandonedStreet.ROAD,"color":Color("#575c54")})
	for x: float in centers:
		hud.map_features.append({"rect":Rect2(x-6,-15.5,12,8),"color":Color("#b19469")})
	for x: float in [-25,25]:
		hud.map_features.append({"rect":Rect2(x-3.5,-25,7,21),"color":Color("#555858")})
	orion_ctl = OrionController.new()
	add_child(orion_ctl)
	orion_ctl.setup(orion, player, camera, joystick)
	hud.attach_orion(orion_ctl)
	var field_combat := AstraFieldCombat.new()
	combat = field_combat
	add_child(combat)
	combat.setup(player,hud)
	field_combat.brain = orion_ctl.brain
	field_combat.inhibited = func() -> bool: return orion_ctl.controlling or (car != null and car.driver != null)
	combat.respawn_point = func() -> Vector3: return Vector3(-11,.3,-4)
	hud.combat = combat
	hud.configure_field_layout(_community_menu,_field_equipment)
	spawner = EnemySpawner.new()
	spawner.area_key = "astra_" + sector
	spawner.target = player
	spawner.spawns = [{"id":"ronda", "type":"saqueador", "pos":Vector3(34,.3,-3),
		"patrol":[Vector3(39,.3,-3),Vector3(25,.3,-16)]}]
	if inland:
		spawner.spawns.append({"id":"fauna","type":"couracado","pos":Vector3(-29,.3,14),
			"patrol":[Vector3(-34,.3,14),Vector3(-23,.3,16)]})
	elif city=="maceio":
		spawner.spawns.append({"id":"sentinela","type":"drone","pos":Vector3(26,2.6,4),
			"patrol":[Vector3(28,2.6,5),Vector3(19,2.6,4)]})
	add_child(spawner)
	var ammo: Dictionary = state.get("patrol_ammo",{})
	for enemy: Enemy in spawner.alive():
		if enemy.def.get("ranged",false):
			enemy.ammo_budget = int(ammo.get(enemy.spawn_id,8))
	_build_supplies()
	_show_structures()
	engineer = preload("res://assets/models/personagens/caio.glb").instantiate()
	add_child(engineer)
	engineer.position = Vector3(34,.22,-10)
	engineer.rotation.y = -.6
	CharAnims.apply(engineer)
	var engineer_anim := engineer.find_child("AnimationPlayer", true, false) as AnimationPlayer
	engineer_anim.play("Idle")
	_sign(engineer, "Engenheira de campo", engineer.position+Vector3.UP*2.1)
	if inland and city=="maceio":
		patient = preload("res://assets/models/personagens/caio.glb").instantiate()
		add_child(patient)
		patient.position = CLINIC
		patient.rotation.y = PI*.7
		CharAnims.apply(patient)
		(patient.find_child("AnimationPlayer",true,false) as AnimationPlayer).play("Idle")
		_sign(patient,"Sobrevivente",patient.position+Vector3.UP*2)
	car = AstraFieldCar.new()
	car.authorization = can_drive
	car.restore(state.get("car", {}))
	add_child(car)
	courier = (load("res://assets/models/inimigos/drone.glb") as PackedScene).instantiate()
	add_child(courier)
	if state.get("delivery",false) and AstraCoastalNetwork.weather(city)!="tempestade":
		var elapsed := maxf(0.0,Game.playtime-float(state.get("saved_playtime",Game.playtime)))
		state.progress = minf(1.0,float(state.get("progress",0.0))+elapsed/9.0)
	courier.position = _robot_position()
	hud.interact_pressed.connect(interact)
	hud.save_pressed.connect(_save)
	hud.load_pressed.connect(_load_slot)
	hud.inventory_panel.drop_handler = drop_slot
	Events.before_save.connect(_sync)
	perf.set_render_scale(float(Settings.get_value("render_scale")))
	_update_context()


func _build_district() -> void:
	env_root = (load(MODELS + sector + ".glb") as PackedScene).instantiate()
	add_child(env_root)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/astra_coast.gdshader")
	mat.set_shader_parameter("wear", DECAY_MASK)
	mat.set_shader_parameter("plaster",preload("res://assets/models/cena_teste/rua_colonial_reboco_branco.png"))
	mat.set_shader_parameter("pavement",preload("res://assets/models/cena_teste/rua_colonial_asfalto.png"))
	mat.set_shader_parameter("tiles",preload("res://assets/models/cena_teste/rua_colonial_telhado_barro.png"))
	for node in env_root.find_children("*","MeshInstance3D",true,false):
		(node as MeshInstance3D).material_override = mat
	var body := StaticBody3D.new()
	add_child(body)
	var bounds: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/astra/"+sector+".json"))
	for pair: Array in bounds:
		var p: Array = pair[0]
		var s: Array = pair[1]
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(s[0],s[1],s[2])
		col.shape = shape
		col.position = Vector3(p[0],p[1],p[2])
		body.add_child(col)
	centers = [-36,-13,3,36] if inland or city=="ilheus" else [-36,-12,4,36]
	for i in centers.size():
		var house := env_root.find_child("Casa_%d"%i,true,false) as Node3D
		facades.append(house)
		_sign(house, TITLES[sector][i], Vector3(centers[i],3.12,-7.01))
	_sign(self, "←  ORLA" if inland else ("←  FAZENDAS" if city=="ilheus" else "←  UNIVERSIDADE"), GATE+Vector3(0,2.2,0))
	_sign(self, "POSTO DE TRANSPORTE" if inland else "EMBARQUE   •   TRAVESSIA", PIER + Vector3(0,2,0))
	if inland:
		var chest := preload("res://assets/models/props/caixa_item.glb").instantiate() as Node3D
		add_child(chest)
		chest.position = ARCHIVE
		add_child(Scannable.make("item","circuito",ARCHIVE+Vector3.UP*.6))
	var generator := (load(MissaoMercado.GERADOR) as PackedScene).instantiate() as Node3D
	add_child(generator)
	generator.position = BASE + Vector3(1,0,-1.4)
	add_child(Scannable.make("target","painel_eletrico",BASE + Vector3(0,1,0)))
	lantern = MeshInstance3D.new()
	lantern.mesh = SphereMesh.new()
	lantern.scale = Vector3(.38,.3,.38)
	lantern.material_override = MeshKit.mat(Color("#ffce78"),2)
	lantern.position = BASE + Vector3(0,2.8,2.5)
	add_child(lantern)
	lantern.visible = Game.get_flag("rede_"+city)


func _sign(parent: Node3D, caption: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 76
	label.pixel_size = .006
	label.outline_size = 9
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.modulate = Color("#fff0cd")
	parent.add_child(label)
	label.global_position = at


func _build_supplies() -> void:
	if not state.has("astra_stock"):
		state.astra_stock = []
		for entry: Array in [["bateria",SUPPLY],["sucata",SUPPLY + Vector3(1,0,0)],
				["agua_garrafa",PIER + Vector3(-2,.4,-2)]]:
			var p: Vector3 = entry[1]
			state.astra_stock.append({"id":entry[0],"qty":1,"x":p.x,"y":p.y+.45,"z":p.z})
	for entry: Dictionary in state.astra_stock:
		_spawn_item(entry)


func _spawn_item(entry: Dictionary) -> void:
	var item := AstraGroundItem.new()
	item.configure(entry)
	add_child(item)
	items.append(item)


func drop_slot(index: int) -> bool:
	if car.driver or index < 0 or index >= Game.inventory.slots.size():
		return false
	var stack := Game.inventory.take_slot(index,1)
	if stack.is_empty():
		return false
	var p := player.position + Vector3.UP * .75
	stack.merge({"x":p.x,"y":p.y,"z":p.z})
	state.astra_stock.append(stack)
	_spawn_item(stack)
	return true


func nearby_items() -> Array[AstraGroundItem]:
	var found: Array[AstraGroundItem] = []
	for item in items:
		if player.position.distance_to(item.position) < 2.2:
			found.append(item)
	found.sort_custom(func(a: AstraGroundItem,b: AstraGroundItem) -> bool:
		return player.position.distance_squared_to(a.position) < player.position.distance_squared_to(b.position))
	return found


func collect(all: bool) -> int:
	var count := 0
	for item in nearby_items():
		count += item.collect()
		if item.amount == 0:
			items.erase(item)
			state.astra_stock.erase(item.record)
			item.queue_free()
		if not all:
			break
	return count


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reload"):
		(combat as AstraFieldCombat).reload_clip()
	elif event.is_action_pressed("interact"):
		interact()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(courier):
		return
	# Look along the service lane between high roofs. Smooth the transition at its corners.
	var lane_weight := smoothstep(15.2,18.0,-player.position.z) if player.position.y>-5 else 0.0
	var yaw := lerpf(-45.0,-92.0,lane_weight)
	camera.yaw_deg = lerpf(camera.yaw_deg,yaw,1.0-exp(-delta*4.0))
	if bool(state.get("delivery",false)) and Game.weather!="tempestade":
		state.progress = minf(1.0,float(state.get("progress",0.0)) + delta / 9.0)
		courier.position = _robot_position()
		if float(state.progress) >= 1.0:
			state.delivery = false
			Game.settlement.deposit(city,0,4)
			hud.toast("Entrega concluída · +4 água na base")
	exposure_clock += delta
	if exposure_clock >= 1.0:
		var outside := player.position.z > -7.2
		var exposed := Game.weather=="anomalia" and outside and player.position.distance_to(PIER)<9
		Game.survival.tick(exposure_clock / 60.0, {"contam_rate":18.0 if exposed else 0.0,
			"sheltered":not outside,"activity":1.0 if player.is_running else 0.0})
		if Game.is_dead():
			combat._on_death()
		exposure_clock = 0
	context_clock -= delta
	if context_clock <= 0:
		context_clock = .15
		if last_phase != AstraCoastalNetwork.phase():
			last_phase = AstraCoastalNetwork.phase()
			_update_weather()
		_update_context()


func _robot_position() -> Vector3:
	var t := float(state.get("progress",0.0))
	return PIER.lerp(BASE,t) + Vector3.UP * (2 + sin(t*PI)*7)


func _update_context() -> void:
	var p := player.position
	for i in centers.size():
		facades[i].visible = not (absf(p.x-float(centers[i])) < 6.8 and p.z < -7.25 and p.z > -16)
	if hud.field_driving != (car.driver != null):
		hud.refresh_field_controls(car.driver != null)
	var stock := nearby_items()
	var action := ""
	var survey_action := survey.prompt(p)
	if survey.mapped():
		hud.field_site = {"position": survey.cache_at,"name": str(survey.route.cache),"empty": survey.empty()}
	if car.driver:
		action = "Parar e sair · %d%% carga" % int(car.charge)
	elif depot and depot.prompt(p)!="":
		action = depot.prompt(p)
	elif survey_action!="":
		action = survey_action
	elif not stock.is_empty():
		action = DB.item_name(stock[0].item_id)
	elif patient and p.distance_to(CLINIC)<2.2:
		action = "Enfermaria"
	elif p.distance_to(GATE)<3:
		action = "Voltar à orla" if inland else "Estrada para o interior"
	elif inland and p.distance_to(ARCHIVE)<3:
		action = "Arquivo de campo"
	elif p.distance_to(engineer.position)<2.8:
		action = "Falar com a engenheira"
	elif p.distance_to(car.position) < 3.4:
		action = "Perua de campo"
	elif p.distance_to(BASE) < 3.1:
		action = "Central do cais"
	elif p.distance_to(PIER) < 3.1:
		action = "Embarque / robô"
	hud.set_action(action)
	hud.objective_pos = PIER if Game.get_flag("rede_"+city) else (BASE if Game.inventory.count("bateria") else SUPPLY)


func interact() -> void:
	if hud.choice_panel or orion_ctl.controlling:
		return
	if car.driver:
		if not car.disembark():
			hud.toast("Reduza a velocidade e procure espaço na lateral.")
		return
	if depot and depot.prompt(player.position)!="":
		depot.use(player,orion,camera,hud)
		return
	if survey.prompt(player.position)!="":
		survey.inspect(player.position,hud)
		return
	var stock := nearby_items()
	if patient and player.position.distance_to(CLINIC)<1.6:
		_clinic_menu()
		return
	if not stock.is_empty():
		if stock.size() == 1:
			hud.toast("Coletados: %d" % collect(false))
		else:
			hud.show_choice("Suprimentos",DB.item_name(stock[0].item_id),
				[{"label":"Recolher mais próximo"},{"label":"Recolher todos ao alcance"}],
				func(i: int) -> void: hud.toast("Coletados: %d" % collect(i==1)))
	elif patient and player.position.distance_to(CLINIC)<2.2:
		_clinic_menu()
	elif player.position.distance_to(GATE)<3:
		switch_sector()
	elif inland and player.position.distance_to(ARCHIVE)<3:
		_open_archive()
	elif player.position.distance_to(engineer.position)<2.8:
		Game.set_flag("astra_engenheira")
		hud.orion_say("A engenheira liberou a chave da perua e o acesso à pista.")
	elif player.position.distance_to(car.position) < 3.4:
		_car_menu()
	elif player.position.distance_to(BASE) < 3.1:
		_base_menu()
	elif player.position.distance_to(PIER) < 3.1:
		_pier_menu()


func repair_relay() -> bool:
	if Game.get_flag("rede_"+city) or not Game.inventory.remove("bateria",1):
		return false
	Game.set_flag("rede_"+city)
	lantern.visible = Game.weather!="tempestade"
	return true


func dispatch() -> bool:
	if Game.weather=="tempestade" or not lantern.visible or bool(state.get("delivery",false)) or not Game.inventory.remove("agua_garrafa",1):
		return false
	state.delivery = true
	state.progress = 0.0
	return true


func _base_menu() -> void:
	var base := Game.settlement.get_s(city)
	hud.show_choice(CITY[city], "Moradores %d   •   Água %.0f   •   Alimentos %.0f" % [
		Game.settlement.population(city),base.water,base.food],
		[{"label":"Religar a central","desc":"Consome uma bateria do almoxarifado","enabled":not Game.get_flag("rede_"+city) and Game.inventory.count("bateria")>0},
		{"label":"Usar bancada","enabled":lantern.visible},
		{"label":"Reconstruir emissor","desc":"Analise o painel com Orion e traga 1 circuito do arquivo",
		"enabled":lantern.visible and not Game.get_flag("astra_emissor") and Game.knowledge.is_discovered("target","painel_eletrico") and Game.inventory.has("circuito")},
		{"label":"Salvar e voltar ao menu"}], _choose_base)


func rebuild_emitter() -> bool:
	if not Game.get_flag("rede_"+city) or Game.get_flag("astra_emissor") or not Game.knowledge.is_discovered("target","painel_eletrico"):
		return false
	if not Game.inventory.remove("circuito",1):
		return false
	Game.set_flag("astra_emissor")
	return true


func _choose_base(i: int) -> void:
	match i:
		0: repair_relay()
		1: hud.open_crafting("bancada")
		2:
			if rebuild_emitter():
				hud.orion_say("Emissor reconstruído. Plasma e pulso disponíveis em Combate.")
		3:
			if _save():
				SceneRouter.goto("res://scenes/menus/menu_inicial.tscn")


func _pier_menu() -> void:
	var next := "maceio" if city == "ilheus" else "ilheus"
	hud.show_choice("Terminal costeiro", "A travessia liga os dois postos de pesquisa.",
		[{"label":"Travessia para "+str(CITY[next])},{"label":"Aeródromo · pilotar avião","enabled":can_drive(),"desc":"Requer a autorização da engenheira"},{"label":"Enviar água pelo robô",
		"desc":"Requer central ativa e 1 garrafa de água","enabled":Game.weather!="tempestade" and lantern.visible and not state.get("delivery",false) and Game.inventory.count("agua_garrafa")>0}],
		func(i: int) -> void:
			if i==0:
				travel(next)
			elif i==1:
				_sync()
				SceneRouter.goto("res://scenes/astra/flight.tscn")
			else:
				dispatch())


func travel(next: String) -> void:
	if not CITY.has(next) or next==city or car.driver or SceneRouter.is_busy():
		return
	_sync()
	Game.world.astra_interior = false
	Game.world.region = next
	Game.region_state(next).position = [10.5,.45,8.6]
	SceneRouter.goto("res://scenes/astra/expedition.tscn")


func _car_menu() -> void:
	hud.show_choice("Perua de campo", "Pista experimental · Carga %d%%   Integridade %d%%" % [int(car.charge),int(car.condition)],
		[{"label":"Conduzir","desc":"Joystick: acelerar, ré e direção" if can_drive() else "Procure a engenheira no prédio leste","enabled":can_drive()},
		{"label":"Porta-malas","desc":"Transferir suprimentos"},
		{"label":"Manutenção","desc":"1 sucata recupera a carroceria; 1 bateria recarrega"}], _choose_car)


func _choose_car(i: int) -> void:
	match i:
		0: car.board(player)
		1: _cargo_menu()
		2:
			if car.condition < 100 and Game.inventory.remove("sucata",1):
				car.condition = 100
			if car.charge < 100 and Game.inventory.remove("bateria",1):
				car.charge = 100


func _cargo_menu() -> void:
	var options: Array = []
	var sources: Array = []
	for inv: Inventory in [Game.inventory,car.cargo]:
		for i in inv.slots.size():
			var slot: Dictionary = inv.slots[i]
			options.append({"label":("%s %s" % ["Guardar" if inv==Game.inventory else "Retirar", DB.item_name(str(slot.id))])})
			sources.append([inv,i])
	hud.show_choice("Porta-malas","Toque para transferir uma unidade.",options,func(i: int) -> void:
		var source: Inventory = sources[i][0]
		source.transfer_slot(int(sources[i][1]),car.cargo if source==Game.inventory else Game.inventory,1))


func _sync() -> void:
	var p := player.position
	if car.driver:
		# Resume on foot at the workshop, with the vehicle at its saved position.
		p = BASE
	state.position = [p.x,p.y,p.z]
	state.car = car.serialize()
	state.saved_playtime = Game.playtime
	state.patrol_ammo = {}
	for enemy: Enemy in spawner.alive():
		state.patrol_ammo[enemy.spawn_id] = enemy.ammo_budget
	for item in items:
		item.sync()


func _save() -> bool:
	var ok := SaveManager.save_game(slot_id)
	hud.toast("Expedição salva" if ok else SaveManager.last_error)
	return ok


func _load_slot() -> void:
	if SaveManager.load_game(slot_id):
		SceneRouter.goto("res://scenes/astra/expedition.tscn")
	else:
		hud.toast(SaveManager.last_error)

func can_drive() -> bool:
	return Game.get_flag("astra_engenheira") or bool(Game.world.get("astra_pista",false))


func _community_menu() -> void:
	var network := AstraCoastalNetwork.simulate(city)
	var base := Game.settlement.get_s(city)
	var detail := "População %d   ·   Água %.0f   ·   Comida %.0f   ·   Energia %s\n" % [
		Game.settlement.population(city),base.water,base.food,"ligada" if lantern.visible else "desligada"]
	detail += "Saúde %.0f   ·   Segurança %.0f   ·   Infraestrutura %.0f   ·   Produção %.0f\n" % [
		Game.settlement.indicator(city,"saude"),Game.settlement.indicator(city,"seguranca"),
		Game.settlement.indicator(city,"infraestrutura"),Game.settlement.indicator(city,"producao")]
	detail += "Pesquisa %d   ·   Estudos %d   ·   Transporte %s\n" % [
		network.research,Game.knowledge.learned.size(),"liberado" if can_drive() else "a liberar"]
	detail += "Consórcio: %d baterias, confiança %d/6   ·   Tempo: %s" % [network.cells,network.trust,AstraCoastalNetwork.weather(city)]
	hud.show_choice(CITY[city],detail,
		[{"label":"Trocar sucata por bateria","desc":"1 por 1 no consórcio local","enabled":network.cells>0 and Game.inventory.has("sucata")},
		{"label":"Instalações","desc":"Consultar projetos e construir"},
		{"label":"Aguardar o próximo turno","desc":"Avança 12 horas na expedição"}],_choose_community)


func _choose_community(index: int) -> void:
	match index:
		0:
			hud.toast("Troca registrada" if AstraCoastalNetwork.trade(city) else "Sem espaço para a bateria")
		1:
			var ids := DB.structures.keys()
			var options: Array = []
			for id: String in ids:
				var reason := Game.settlement.build_block_reason(city,id,Game.inventory,Game.knowledge)
				options.append({"label":DB.structures[id].name,"desc":reason if reason!="" else DB.structures[id].desc,
					"enabled":reason==""})
			hud.show_choice("Instalações", "Os materiais saem da mochila.",options,func(i: int) -> void:
				if Game.settlement.build(city,str(ids[i]),Game.inventory,Game.knowledge):
					_show_structures())
		2:
			Game.advance_minutes(720)
			_update_weather()
			hud.toast("Novo turno · "+AstraCoastalNetwork.weather(city))


func _show_structures() -> void:
	var old := get_node_or_null("Instalacoes")
	if old:
		remove_child(old)
		old.queue_free()
	var row := Node3D.new()
	row.name = "Instalacoes"
	add_child(row)
	var i := 0
	for id: String in Game.settlement.get_s(city).built:
		var models := {"fogueira_comunitaria":"fogueira","horta":"horta","composteira":"horta",
			"purificador":"filtros","cisterna":"filtros","usina_solar":"filtros"}
		var kit := str(models.get(id,"bancada"))
		var unit := (load(MODELS+kit+".glb") as PackedScene).instantiate() as Node3D
		row.add_child(unit)
		unit.position = Vector3(-39+(i%5)*2.6,.15,4.8+floorf(i/5.0)*1.7)
		_sign(unit,str(DB.structures[id].name),unit.position+Vector3.UP*1.4)
		i += 1


func _update_weather() -> void:
	for region: String in CITY:
		AstraCoastalNetwork.simulate(region)
	var condition := AstraCoastalNetwork.weather(city)
	Game.weather = condition
	lantern.visible = Game.get_flag("rede_"+city) and condition!="tempestade"
	var environment := (find_children("*","WorldEnvironment",false,false)[0] as WorldEnvironment).environment
	environment.fog_density = .024 if condition in ["neblina","tempestade"] else .003
	environment.fog_light_color = Color("#9696af") if condition=="anomalia" else Color("#c0d1cd")
	var sun := get_node("Sol") as DirectionalLight3D
	sun.shadow_enabled = bool(Settings.get_value("shadows"))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 25
	sun.light_energy = .65 if condition=="tempestade" else 1.28
	environment.glow_enabled = false
	environment.ambient_light_energy = .47


func switch_sector() -> void:
	if car.driver or SceneRouter.is_busy():
		return
	_sync()
	Game.world.astra_interior = not inland
	var dst := city + ("" if inland else "_interior")
	Game.region_state(dst).position = [-25,.35,-3]
	SceneRouter.goto("res://scenes/astra/expedition.tscn")


func take_archive_stock() -> int:
	var stock: Dictionary = state.containers.arquivo
	var taken := 0
	for id: String in stock.keys():
		var qty := int(stock[id])
		var left := Game.inventory.add(id,qty)
		stock[id] = left
		taken += qty-left
	return taken


func _open_archive() -> void:
	var doc := "astra_cacau" if city=="ilheus" else "astra_lagoa"
	var container: Dictionary = state.containers
	if not container.has("arquivo"):
		container.arquivo = {"kit_medico":1,"madeira":4,"circuito":1,"pistola":1,"municao_pistola":8}
	hud.show_choice("Arquivo de campo",DB.documents[doc].title,
		[{"label":"Ler caderno de campo"},{"label":"Retirar material disponível"}],func(i: int) -> void:
			if i==0:
				Game.read_document(doc)
				hud.orion_say(DB.documents[doc].text)
			else:
				hud.toast("%d unidades recolhidas" % take_archive_stock()))


func _field_equipment() -> void:
	if car.driver or orion_ctl.controlling:
		return
	var tech := combat as AstraFieldCombat
	hud.show_choice("Equipamento de campo","Energia do Orion: %d%%" % int(orion_ctl.brain.battery()),
		[{"label":"Recarregar","desc":"Usa a reserva de munição da mochila"},
		{"label":"Descarga de plasma","desc":"Alvo visível • 8% de carga","enabled":Game.get_flag("astra_emissor")},
		{"label":"Pulso eletromagnético","desc":"Orion interrompe drones próximos • 12% de carga","enabled":Game.get_flag("astra_emissor")}],
		func(i: int) -> void:
			if i==0:
				tech.reload_clip()
			else:
				tech.discharge(i==2))


func admit_survivor() -> bool:
	if not patient or Game.get_flag("astra_acolhida") or not Game.inventory.remove("kit_medico",1):
		return false
	Game.settlement.add_survivor(city,"astra_sobrevivente")
	Game.set_flag("astra_acolhida")
	hud.orion_say("A enfermaria recebeu a sobrevivente. Ela já consta na população da base.")
	return true


func _clinic_menu() -> void:
	hud.show_choice("Enfermaria da lagoa","Uma sobrevivente com febre pede ajuda. O arquivo mantém um estojo de atendimento.",
		[{"label":"Acolher a sobrevivente","desc":"Usa 1 kit médico","enabled":Game.inventory.has("kit_medico") and not Game.get_flag("astra_acolhida")}],
		func(_i: int) -> void: admit_survivor())
