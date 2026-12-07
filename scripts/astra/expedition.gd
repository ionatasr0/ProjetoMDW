extends "res://scripts/test_scene/cena_teste.gd"
## Two exclusive streamed districts. Game owns the serializable expedition state.
const SLOT := "astra"
const QUEST_ID := "astra_rede"
const CITY := {"ilheus": "Ilhéus · Cais do Cacau", "maceio": "Maceió · Orla da Lagoa"}
const TITLES := {
	"ilheus": ["ARMAZÉM DE CACAU", "CASA DO TELÉGRAFO", "OFICINA DO CAIS", "COMPANHIA DAS DOCAS"],
	"maceio": ["MERCADO DA LAGOA", "POSTO DE SAÚDE", "ESTAÇÃO LIMNOLÓGICA", "CENTRAL DE TRANSPORTE"]
}
const PIER := Vector3(10.5,.3,9)
const BASE := Vector3(3,.3,-9)
const SUPPLY := Vector3(-13,.45,-10)
const MODELS := "res://assets/models/astra/"
var city: String
var state: Dictionary
var car: AstraFieldCar
var courier: Node3D
var lantern: MeshInstance3D
var items: Array[AstraGroundItem] = []
var facades: Array[Node3D] = []
var centers: Array
var context_clock := 0.0


func _ready() -> void:
	if not Game.active_session:
		Game.new_game("sobrevivente")
	Game.set_flag("orion_ativo")
	city = str(Game.world.region)
	if not CITY.has(city):
		city = "ilheus"
	Game.world.region = city
	Game.current_slot = SLOT
	state = Game.region_state(city)
	Game.settlement.create(city, CITY[city], city)
	Game.quests.start(QUEST_ID)
	Game.quests.tracked = QUEST_ID
	_setup_environment()
	_build_district()
	player = PlayerController.new()
	add_child(player)
	var at: Array = state.get("position", [-11,.3,-4])
	player.position = Vector3(at[0],at[1],at[2])
	orion = OrionFollower.new()
	add_child(orion)
	orion.target = player
	orion.position = player.position + Vector3(1,1.5,1)
	camera = CameraRig.new()
	camera.target = player
	camera.pitch_deg = 32
	camera.distance = 15
	add_child(camera)
	camera.make_current()
	player.camera = camera
	_build_ui()
	hud.set_region_name(CITY[city])
	hud.map_features = [{"rect":Rect2(-46,-4,92,8),"color":Color("#555858")},
		{"rect":Rect2(-46,8,92,16),"color":Color("#538b89")}]
	for x: float in centers:
		hud.map_features.append({"rect":Rect2(x-6,-15.5,12,8),"color":Color("#b19469")})
	orion_ctl = OrionController.new()
	add_child(orion_ctl)
	orion_ctl.setup(orion, player, camera, joystick)
	hud.attach_orion(orion_ctl)
	combat = PlayerCombat.new()
	add_child(combat)
	combat.setup(player,hud)
	combat.respawn_point = func() -> Vector3: return Vector3(-11,.3,-4)
	hud.combat = combat
	spawner = EnemySpawner.new()
	spawner.area_key = "astra_" + city
	spawner.target = player
	spawner.spawns = [{"id":"ronda", "type":"saqueador", "pos":Vector3(34,.3,-3),
		"patrol":[Vector3(39,.3,-3),Vector3(25,.3,-16)]}]
	add_child(spawner)
	_build_supplies()
	car = AstraFieldCar.new()
	car.restore(state.get("car", {}))
	add_child(car)
	courier = (load("res://assets/models/inimigos/drone.glb") as PackedScene).instantiate()
	add_child(courier)
	courier.position = _robot_position()
	hud.interact_pressed.connect(interact)
	hud.save_pressed.connect(_save)
	hud.load_pressed.connect(_load_slot)
	hud.inventory_panel.drop_handler = drop_slot
	Events.before_save.connect(_sync)
	perf.set_render_scale(float(Settings.get_value("render_scale")))
	_update_context()


func _build_district() -> void:
	env_root = (load(MODELS + city + ".glb") as PackedScene).instantiate()
	add_child(env_root)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/astra_coast.gdshader")
	mat.set_shader_parameter("wear", DECAY_MASK)
	for node in env_root.find_children("*","MeshInstance3D",true,false):
		(node as MeshInstance3D).material_override = mat
	var body := StaticBody3D.new()
	add_child(body)
	var bounds: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/astra/"+city+".json"))
	for pair: Array in bounds:
		var p: Array = pair[0]
		var s: Array = pair[1]
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(s[0],s[1],s[2])
		col.shape = shape
		col.position = Vector3(p[0],p[1],p[2])
		body.add_child(col)
	centers = [-36,-13,3,36] if city=="ilheus" else [-36,-12,4,36]
	for i in centers.size():
		var house := env_root.find_child("Casa_%d"%i,true,false) as Node3D
		facades.append(house)
		_sign(house, TITLES[city][i], Vector3(centers[i],3.12,-7.01))
	_sign(self, "EMBARQUE   •   TRAVESSIA", PIER + Vector3(0,2,0))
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
	label.font_size = 64
	label.pixel_size = .006
	label.outline_size = 10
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
	if event.is_action_pressed("interact"):
		interact()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(courier):
		return
	if bool(state.get("delivery",false)):
		state.progress = minf(1.0,float(state.get("progress",0.0)) + delta / 9.0)
		courier.position = _robot_position()
		if float(state.progress) >= 1.0:
			state.delivery = false
			Game.settlement.deposit(city,0,4)
			hud.toast("Entrega concluída · +4 água na base")
	context_clock -= delta
	if context_clock <= 0:
		context_clock = .15
		_update_context()


func _robot_position() -> Vector3:
	var t := float(state.get("progress",0.0))
	return PIER.lerp(BASE,t) + Vector3.UP * (2 + sin(t*PI)*7)


func _update_context() -> void:
	var p := player.position
	for i in centers.size():
		facades[i].visible = not (absf(p.x-float(centers[i])) < 6.8 and p.z < -7.25 and p.z > -16)
	var stock := nearby_items()
	var action := ""
	if car.driver:
		action = "Parar e sair · %d%% carga" % int(car.charge)
	elif not stock.is_empty():
		action = DB.item_name(stock[0].item_id)
	elif p.distance_to(car.position) < 3.4:
		action = "Perua de campo"
	elif p.distance_to(BASE) < 3.1:
		action = "Central do cais"
	elif p.distance_to(PIER) < 3.1:
		action = "Embarque / robô"
	hud.set_action(action)
	hud.objective_pos = PIER if lantern.visible else (BASE if Game.inventory.count("bateria") else SUPPLY)


func interact() -> void:
	if hud.choice_panel or orion_ctl.controlling:
		return
	if car.driver:
		if not car.disembark():
			hud.toast("Reduza a velocidade e procure espaço na lateral.")
		return
	var stock := nearby_items()
	if not stock.is_empty():
		if stock.size() == 1:
			hud.toast("Coletados: %d" % collect(false))
		else:
			hud.show_choice("Suprimentos",DB.item_name(stock[0].item_id),
				[{"label":"Recolher mais próximo"},{"label":"Recolher todos ao alcance"}],
				func(i: int) -> void: hud.toast("Coletados: %d" % collect(i==1)))
	elif player.position.distance_to(car.position) < 3.4:
		_car_menu()
	elif player.position.distance_to(BASE) < 3.1:
		_base_menu()
	elif player.position.distance_to(PIER) < 3.1:
		_pier_menu()


func repair_relay() -> bool:
	if lantern.visible or not Game.inventory.remove("bateria",1):
		return false
	Game.set_flag("rede_"+city)
	lantern.visible = true
	return true


func dispatch() -> bool:
	if not lantern.visible or bool(state.get("delivery",false)) or not Game.inventory.remove("agua_garrafa",1):
		return false
	state.delivery = true
	state.progress = 0.0
	return true


func _base_menu() -> void:
	var base := Game.settlement.get_s(city)
	hud.show_choice(CITY[city], "Moradores %d   •   Água %.0f   •   Alimentos %.0f" % [
		Game.settlement.population(city),base.water,base.food],
		[{"label":"Religar a central","desc":"Consome uma bateria do almoxarifado","enabled":not lantern.visible and Game.inventory.count("bateria")>0},
		{"label":"Usar bancada","enabled":lantern.visible},
		{"label":"Salvar e voltar ao menu"}], _choose_base)


func _choose_base(i: int) -> void:
	match i:
		0: repair_relay()
		1: hud.open_crafting("bancada")
		2:
			if _save():
				SceneRouter.goto("res://scenes/menus/menu_inicial.tscn")


func _pier_menu() -> void:
	var next := "maceio" if city == "ilheus" else "ilheus"
	hud.show_choice("Terminal costeiro", "A travessia liga os dois postos de pesquisa.",
		[{"label":"Viajar para "+str(CITY[next])},{"label":"Enviar água pelo robô",
		"desc":"Requer central ativa e 1 garrafa de água","enabled":lantern.visible and not state.get("delivery",false) and Game.inventory.count("agua_garrafa")>0}],
		func(i: int) -> void:
			if i==0:
				travel(next)
			else:
				dispatch())


func travel(next: String) -> void:
	if not CITY.has(next) or next==city or car.driver or SceneRouter.is_busy():
		return
	_sync()
	Game.world.region = next
	Game.region_state(next).position = [10.5,.45,8.6]
	SceneRouter.goto("res://scenes/astra/expedition.tscn")


func _car_menu() -> void:
	hud.show_choice("Perua de campo", "Pista experimental · Carga %d%%   Integridade %d%%" % [int(car.charge),int(car.condition)],
		[{"label":"Conduzir","desc":"Joystick: acelerar, ré e direção"},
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
	for item in items:
		item.sync()


func _save() -> bool:
	var ok := SaveManager.save_game(SLOT)
	hud.toast("Expedição salva" if ok else SaveManager.last_error)
	return ok


func _load_slot() -> void:
	if SaveManager.load_game(SLOT):
		SceneRouter.goto("res://scenes/astra/expedition.tscn")
	else:
		hud.toast(SaveManager.last_error)
