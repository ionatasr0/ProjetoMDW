extends Node
## Run with a fresh XDG_DATA_HOME. Simulates the same menu and scene transitions as Android.
const EXPEDITION := preload("res://scripts/astra/expedition.gd")
const FLIGHT := preload("res://scripts/astra/flight.gd")
var passed := 0
var failed := 0


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error(what)


func _ready() -> void:
	call_deferred("_run")


func wait_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func settle_route() -> void:
	for i in 240:
		await get_tree().physics_frame
		if not SceneRouter.is_busy():
			return
	check(false,"Transição excedeu quatro segundos")


func _run() -> void:
	if SaveManager.has_save("astra") or SaveManager.has_save("astra_pista"):
		push_error("Testes Astra exigem XDG_DATA_HOME temporário")
		get_tree().quit(2)
		return
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://scenes/menus/menu_inicial.tscn")
	await get_tree().scene_changed
	var menu := get_tree().current_scene as MenuInicial
	check(menu != null, "Menu inicial")
	menu._astra_modes()
	menu._buttons.get_child(-3).pressed.emit()
	await settle_route()
	var district := get_tree().current_scene as EXPEDITION
	check(district != null and district.city=="ilheus", "Menu abre Ilhéus")
	check(not district.can_drive(), "Trava narrativa")
	district.player.position = district.car.position+Vector3(0,0,2)
	check(not district.car.board(district.player), "Trava narrativa na entrada física")
	district.player.position = Vector3(-11,.3,-4)
	check(district.spawner.alive().size()>=1, "Patrulha materializada")
	var before := district.player.position
	Input.action_press("move_right")
	await wait_frames(18)
	check(district.player.position.distance_to(before)>.35, "Movimento relativo à câmera")
	check(district.player.anim.is_playing(), "Animação do protagonista")
	check(district.service_street.scatter.total_placed()>50, "Entulho agrupado na travessa")
	var street_space := district.get_world_3d().direct_space_state
	for x: float in [-25,0,25]:
		var p := Vector3(x,1.0,AstraAbandonedStreet.CENTER_Z)
		check(not street_space.intersect_ray(PhysicsRayQueryParameters3D.create(p,p+Vector3.DOWN*2,1)).is_empty(),
			"Piso da travessa no eixo x=%s" % x)
	var clear_route := PhysicsRayQueryParameters3D.create(Vector3(-25,.8,-18.25),Vector3(25,.8,-18.25),1)
	check(street_space.intersect_ray(clear_route).is_empty(),"Travessa contínua entre os dois cruzamentos")
	var wreck_at := AstraAbandonedStreet.WRECK
	var wreck_hit := street_space.intersect_ray(PhysicsRayQueryParameters3D.create(wreck_at+Vector3.UP*3,wreck_at,1))
	check(not wreck_hit.is_empty() and wreck_hit.collider.name=="PeruaAbandonada","Colisão da perua abandonada")
	Input.action_release("move_right")
	district.player.position = Vector3(-13,.25,-8.4)
	await wait_frames(18)
	check(not district.facades[1].visible, "Ocultação da fachada")
	check(district.player.is_on_floor(), "Piso navegável no interior")
	var wall := PhysicsRayQueryParameters3D.create(Vector3(-15,1,-6),Vector3(-15,1,-9),1)
	var door := PhysicsRayQueryParameters3D.create(Vector3(-13,1,-6),Vector3(-13,1,-9),1)
	var space := district.get_world_3d().direct_space_state
	check(not space.intersect_ray(wall).is_empty() and space.intersect_ray(door).is_empty(),"Parede sólida e vão da porta livre")
	district.player.position = district.SUPPLY
	district.orion_ctl.scan_time = .02
	var scan: Dictionary = await district.orion_ctl.scan()
	check(scan.get("ok",false), "Análise física pelo Orion")
	check(Game.knowledge.is_discovered("item","bateria"), "Descoberta registrada")
	district.player.position=AstraQuayDepot.STREET_DOOR
	district.interact()
	await wait_frames(16)
	check(MissaoMercado.is_inside(district.player.position) and district.player.is_on_floor(),"Depósito de Ilhéus tem entrada e piso")
	check(district._save(),"Salvamento dentro do depósito")
	district._load_slot()
	await settle_route()
	district=get_tree().current_scene as EXPEDITION
	check(district.depot.room!=null and MissaoMercado.is_inside(district.player.position),"Interior materializado ao carregar")
	district.player.position=AstraQuayDepot.RADIO_AT
	district.interact()
	check(Game.inventory.has("radio_portatil") and not district.depot.radio.visible,"Rádio recolhido no depósito")
	district.player.position=MissaoMercado.EXIT_SPOT
	district.interact()
	check(district.player.position.distance_to(AstraQuayDepot.STREET_DOOR)<1,"Saída do depósito retorna à mesma rua")
	district.orion_ctl.scan_time=.01
	district.player.position = Vector3(-12,.3,-18.7)
	await wait_frames(70)
	check(district.camera.yaw_deg < -88,"Câmera alinha com a travessa entre os telhados")
	var survey := district.survey
	check(not survey.mapped() and survey.take_stock()==0,"Reserva precisa ser localizada")
	district.player.position = survey.desk+Vector3.BACK*1.5
	var clue: Dictionary = await district.orion_ctl.scan()
	check(clue.get("ok",false) and survey.mapped(),"Orion lê o turno e registra o documento")
	district._update_context()
	check(district.hud.field_site.position==survey.cache_at,"Mapa mostra a reserva descoberta")
	var capacity := Game.inventory.max_weight
	Game.inventory.max_weight=0
	check(survey.take_stock()==0 and not survey.empty(),"Mochila cheia preserva a reserva")
	Game.inventory.max_weight=capacity
	district.player.position=survey.cache_at+Vector3.BACK
	district.interact()
	for button: Node in district.hud.choice_panel.find_children("*","Button",true,false):
		if (button as Button).text.begins_with("Guardar"):
			(button as Button).pressed.emit()
			break
	check(survey.empty() and survey.take_stock()==0,"Reserva finita recolhida pela interação")
	district.player.position = district.SUPPLY
	var count := Game.inventory.count("bateria")
	check(district.collect(true)>=2, "Coleta múltipla")
	check(Game.inventory.count("bateria")==count+1, "Inventário recebeu a bateria")
	district.player.position = district.BASE
	check(district.repair_relay() and district.lantern.visible, "Reparo consome bateria e acende o posto")
	check(not district.repair_relay(), "Reparo idempotente")
	var slot := -1
	for i in Game.inventory.slots.size():
		if Game.inventory.slots[i].id=="sucata":
			slot = i
	check(district.drop_slot(slot),"Descarte físico pelo slot")
	await wait_frames(115)
	check(district.items[-1].sleeping or district.items[-1].freeze, "Repouso da física")
	check(district.collect(false)==1, "Recoleta individual")
	district.player.position = district.engineer.position
	district.interact()
	check(district.can_drive(), "Encontro libera condução")
	district.player.position = district.car.position+Vector3(0,.1,2.4)
	check(district.car.board(district.player),"Entrada na perua")
	var at := district.car.position
	Input.action_press("move_up")
	await wait_frames(50)
	Input.action_release("move_up")
	check(district.car.position.distance_to(at)>1, "Tração")
	check(district.car.charge<100, "Consumo de carga")
	await wait_frames(80)
	check(district.car.disembark(),"Saída livre")
	check(Game.inventory.transfer_slot(0,district.car.cargo,1)==1,"Porta-malas")
	district.player.position = Vector3(8.5,.25,7)
	district.collect(true)
	var water := float(Game.settlement.get_s("ilheus").water)
	check(district.dispatch(),"Ordem de transporte aceita")
	check(not district.dispatch(),"Ordem simultânea rejeitada")
	district._physics_process(10)
	check(float(Game.settlement.get_s("ilheus").water)==water+4,"Água entregue uma vez")
	var net := AstraCoastalNetwork.simulate("maceio")
	var cells := int(net.cells)
	Game.advance_minutes(720)
	AstraCoastalNetwork.simulate("maceio")
	check(int(net.cells)==cells+1 and int(net.salvage)==16,"Região distante consome sucata")
	AstraCoastalNetwork.simulate("maceio")
	check(int(net.cells)==cells+1,"Tick remoto idempotente")
	check(AstraCoastalNetwork.trade("ilheus"),"Escambo finito")
	check(district._save() and not SaveManager.has_save("slot1"),"Salvamento isolado")
	district.travel("maceio")
	await settle_route()
	district = get_tree().current_scene as EXPEDITION
	check(district.city=="maceio" and district.items.size()==3,"Troca para estoque de Maceió")
	district._load_slot()
	await settle_route()
	district = get_tree().current_scene as EXPEDITION
	check(district.city=="ilheus" and Game.get_flag("rede_ilheus"),"Retorno ao save e à central reparada")
	check(district.survey.mapped() and district.survey.empty(),"Documento e conteúdo da reserva persistem")
	check(not district.lantern.visible and Game.weather=="tempestade","Interrupção de energia durante a tempestade")
	check(district.items.is_empty() and not district.car.cargo.slots.is_empty(),"Persistência de saque e porta-malas")
	district.travel("maceio")
	await settle_route()
	district = get_tree().current_scene as EXPEDITION
	district.player.position = district.SUPPLY
	district.collect(true)
	check(district.repair_relay() and Game.quests.is_completed("astra_rede"),"Missão atravessa duas cidades")
	district.switch_sector()
	await settle_route()
	district = get_tree().current_scene as EXPEDITION
	check(district.inland and district.sector=="maceio_interior","Acesso terrestre ao campus")
	check(district.spawner.alive().size()==2,"Fauna e patrulha no campus")
	district.player.position = district.ARCHIVE
	district.interact()
	check(district.hud.choice_panel != null,"Arquivo interativo no mundo")
	for b: Node in district.hud.choice_panel.find_children("*","Button",true,false):
		if (b as Button).text.begins_with("Retirar"):
			(b as Button).pressed.emit()
			break
	check(Game.inventory.has("kit_medico") and district.take_archive_stock()==0,"Recipiente finito")
	district.player.position = district.CLINIC
	check(district.admit_survivor() and Game.settlement.population("maceio")==2,"Atendimento e população")
	check(not district.admit_survivor(),"Sem duplicação de moradora")
	district.player.position = district.BASE
	district.orion_ctl.scan_time=.01
	await district.orion_ctl.scan()
	check(district.rebuild_emitter() and not district.rebuild_emitter(),"Engenharia reversa com análise e componente")
	check(Game.settlement.build("maceio","fogueira_comunitaria",Game.inventory,Game.knowledge),"Construção com materiais da escola")
	district._show_structures()
	check(district.get_node("Instalacoes").get_child_count()==1,"Estrutura construída no mundo")
	Game.equip_from_inventory("pistola")
	var fc := district.combat as AstraFieldCombat
	var weapon := CombatLogic.ranged_weapon()
	check(not weapon.is_empty(),"Pistola equipada com reserva")
	var rounds := Game.inventory.count("municao_pistola")
	for i in 6:
		fc._shoot(weapon,null)
	check(fc._shoot(weapon,null)==-1 and Game.inventory.count("municao_pistola")==rounds-6,"Limite do carregador")
	check(await fc.reload_clip(),"Recarga com reserva")
	district.switch_sector()
	await settle_route()
	district = get_tree().current_scene as EXPEDITION
	var drone: Enemy
	for enemy: Enemy in district.spawner.alive():
		if enemy.flying:
			drone=enemy
	check(drone!=null,"Drone de vigilância")
	district.player.position = drone.position+Vector3(0,-1,2)
	var battery := district.orion_ctl.brain.battery()
	fc=district.combat as AstraFieldCombat
	check(fc.discharge(true) and drone.is_staggered(),"Orion imobiliza drone com pulso")
	check(district.orion_ctl.brain.battery() < battery,"Pulso consome energia")
	fc.cooldown_t=0
	var health := drone.hp
	check(fc.discharge(false) and drone.hp < health,"Plasma atinge alvo visível")
	get_tree().change_scene_to_file("res://scenes/astra/flight.tscn")
	await get_tree().scene_changed
	var flight := get_tree().current_scene as FLIGHT
	flight.set_physics_process(false)
	flight.powered = true
	for i in 390:
		flight.advance(Vector2.UP if flight.altitude<10 else Vector2.ZERO,1.0/60)
	check(flight.airborne and flight.altitude>=9, "Decolagem com sustentação")
	for i in 1400:
		flight.advance(Vector2.ZERO,1.0/60)
		if flight.aircraft.position.z>-38:
			break
	flight.powered = false
	for i in 360:
		flight.advance(Vector2.DOWN,1.0/60)
	check(flight.landing_site(flight.aircraft.position)=="ilheus" and flight.speed<1 and not flight.airborne,"Pouso no destino")
	flight._disembark()
	await settle_route()
	check(Game.world.region=="ilheus" and get_tree().current_scene is EXPEDITION,"Desembarque carrega distrito")
	print("ASTRA TESTES: %d passaram, %d falharam" % [passed,failed])
	get_tree().quit(1 if failed else 0)
