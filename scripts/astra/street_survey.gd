class_name AstraStreetSurvey
extends Node3D
## A paper trail leads from a workbench to supplies left behind on the service road.
const ROUTES := {
	"ilheus":{"archive":"balanca_cacau","cache":"Reserva da pesagem","x":16.0,"stock":{"corda":2,"chave_inglesa":1}},
	"maceio":{"archive":"escala_viacao","cache":"Armário da viação","x":-17.0,"stock":{"kit_reparo":1,"fio_cobre":2}},
	"ilheus_interior":{"archive":"turno_secagem","cache":"Reserva da secagem","x":13.0,"stock":{"sementes":3,"madeira":2}},
	"maceio_interior":{"archive":"plantao_campus","cache":"Armário do plantão","x":-18.5,"stock":{"bandagem":2,"antisseptico":1}}
}
var desk := Vector3(-12.0, .25, -21.7)
var cache_at: Vector3
var record_id: String
var route: Dictionary
var stock: Dictionary


func configure(sector: String, state: Dictionary) -> void:
	route = ROUTES[sector]
	record_id = str(route.archive)
	if float(route.x) < 0:
		desk.x = 12
	cache_at = Vector3(route.x,.25,-21.7)
	var containers: Dictionary = state.containers
	if not containers.has(record_id):
		containers[record_id] = route.stock.duplicate()
	stock = containers[record_id]


func _ready() -> void:
	var table := preload("res://assets/models/astra/bancada.glb").instantiate() as Node3D
	table.position = desk
	add_child(table)
	var paper := preload("res://assets/models/astra/documento.glb").instantiate() as Node3D
	paper.position = Vector3(.48,1.14,0)
	paper.rotation.y = .34
	table.add_child(paper)
	_fixture(desk,Vector3(1.7,1.08,1.12))
	add_child(Scannable.make("target",record_id,desk+Vector3.UP*1.2))
	var box := preload("res://assets/models/props/caixa_item.glb").instantiate() as Node3D
	box.position = cache_at
	add_child(box)
	_fixture(cache_at,Vector3(.85,.65,.75))


func _fixture(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	hit.position.y = size.y*.5
	body.add_child(hit)
	add_child(body)


func mapped() -> bool:
	return Game.knowledge.is_discovered("document",record_id)


func empty() -> bool:
	for qty: int in stock.values():
		if qty>0:
			return false
	return true


func prompt(at: Vector3) -> String:
	if at.distance_to(desk)<2.4:
		return "Ler " + str(DB.documents[record_id].title).to_lower()
	if at.distance_to(cache_at)<2.4:
		return str(route.cache)
	return ""


func inspect(at: Vector3, hud: GameHUD) -> void:
	if at.distance_to(desk)<2.4:
		Game.read_document(record_id)
		hud.show_choice(str(DB.documents[record_id].title),str(DB.documents[record_id].text),[],
			func(_i: int) -> void: pass)
	elif at.distance_to(cache_at)<2.4:
		if not mapped():
			hud.orion_say("Há uma etiqueta apagada. A folha de turno na bancada indica a gaveta certa.")
		elif empty():
			hud.toast("Reserva já recolhida.")
		else:
			var summary := PackedStringArray()
			for id: String in stock:
				if int(stock[id])>0:
					summary.append("%s ×%d" % [DB.item_name(id),stock[id]])
			hud.show_choice(str(route.cache),", ".join(summary),[{"label":"Guardar na mochila"}],
				func(_i: int) -> void: hud.toast("%d unidades recolhidas" % take_stock()))


func take_stock() -> int:
	if not mapped():
		return 0
	var taken := 0
	for id: String in stock:
		var qty := int(stock[id])
		var left := Game.inventory.add(id,qty)
		stock[id] = left
		taken += qty-left
	return taken
