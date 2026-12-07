class_name AstraQuayDepot
extends Node3D
## The old municipal shell and market interior share their authored lightmaps and collision.
const STREET_DOOR := Vector3(13.5,.18,-24.6)
const RADIO_AT := MissaoMercado.INTERIOR + Vector3(-2.4,.4,-.9)
const RADIO_FLAG := "astra_radio_deposito"
var room: Node3D
var radio: Node3D


func build_front(apply_materials: Callable) -> void:
	var full := preload("res://assets/models/cena_teste/rua_colonial.glb").instantiate()
	var frontage := Node3D.new()
	frontage.position = Vector3(4.5,0,-19.0)
	add_child(frontage)
	for part: String in ["BK_PredioA","BK_PredioB","VG_Trepadeira"]:
		var original := full.find_child(part,true,false) as MeshInstance3D
		var facade := MeshInstance3D.new()
		facade.name = part
		facade.mesh = original.mesh
		facade.transform = original.transform
		frontage.add_child(facade)
	apply_materials.call(frontage)
	full.free()


func load_room() -> void:
	if room:
		return
	room = preload("res://assets/models/interiores/mercado_interior.glb").instantiate()
	room.position = MissaoMercado.INTERIOR
	add_child(room)
	Stylize.apply_tree(room,.12,.3)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#ffdb9e")
	lamp.omni_range = 8
	lamp.light_energy = 1.1
	lamp.position = Vector3(0,3,0)
	room.add_child(lamp)
	radio = Node3D.new()
	radio.position = RADIO_AT-MissaoMercado.INTERIOR
	room.add_child(radio)
	var shell := MeshKit.Builder.new()
	shell.box(Vector3.ZERO,Vector3(.43,.28,.16),Color("#586659"))
	shell.box(Vector3(.09,.065,.088),Vector3(.17,.064,.015),Color("#b8ad79"))
	for i in 5:
		shell.box(Vector3(-.12+i*.028,0,.087),Vector3(.012,.19,.012),Color("#303c39"))
	shell.prism(Vector3(-.16,.14,0),.009,.38,Color("#878a7e"))
	radio.add_child(MeshKit.mesh_instance(shell.commit()))
	radio.add_child(Scannable.make("item","radio_portatil",Vector3.ZERO))
	radio.visible = not Game.get_flag(RADIO_FLAG)


func prompt(p: Vector3) -> String:
	if p.distance_to(STREET_DOOR)<1.8:
		return "Entrar no depósito"
	if p.distance_to(MissaoMercado.EXIT_SPOT)<1.8:
		return "Sair para a travessa"
	if p.distance_to(RADIO_AT)<2 and not Game.get_flag(RADIO_FLAG):
		return "Recolher rádio"
	return ""


func use(player: PlayerController, orion: OrionFollower, camera: CameraRig, hud: GameHUD) -> void:
	var p := player.position
	if p.distance_to(STREET_DOOR)<1.8:
		load_room()
		_move_party(MissaoMercado.DOOR_IN,player,orion,camera)
		hud.toast("Depósito da pesagem")
	elif p.distance_to(MissaoMercado.EXIT_SPOT)<1.8:
		_move_party(STREET_DOOR+Vector3.BACK*.65,player,orion,camera)
	elif p.distance_to(RADIO_AT)<2 and not Game.get_flag(RADIO_FLAG):
		if Game.inventory.add("radio_portatil",1)==0:
			Game.set_flag(RADIO_FLAG)
			radio.visible = false
			hud.toast("Rádio portátil guardado")
		else:
			hud.toast("Libere espaço na mochila")


func _move_party(at: Vector3, player: PlayerController, orion: OrionFollower, camera: CameraRig) -> void:
	player.position = at
	player.velocity = Vector3.ZERO
	orion.position = at+Vector3(-1,1.5,1)
	camera.snap()
