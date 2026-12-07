class_name EnemySpawner
extends Node3D
## Coloca os inimigos de uma área (lista de dados) e lembra quem já morreu (salvo em Game.world).
## Cada entrada: {id, type, pos: Vector3, patrol: [Vector3...]}.

static var enabled: bool = true   ## os testes que não são de combate desligam

var area_key: String = "cena_teste"
var spawns: Array = []
var target: Node3D


func _ready() -> void:
	if not enabled:
		return
	var dead: Array = _dead_list()
	for s: Dictionary in spawns:
		if dead.has(str(s["id"])):
			continue
		var e := Enemy.create(str(s["type"]), s["pos"], s.get("patrol", []), str(s["id"]))
		e.target = target
		add_child(e)
		e.died.connect(func(en: Enemy) -> void: _dead_list().append(en.spawn_id))


func _dead_list() -> Array:
	if not Game.world.has("inimigos_mortos"):
		Game.world["inimigos_mortos"] = {}
	var d: Dictionary = Game.world["inimigos_mortos"]
	if not d.has(area_key):
		d[area_key] = []
	return d[area_key]


func alive() -> Array:
	var out: Array = []
	for c in get_children():
		if c is Enemy and not (c as Enemy).is_dead():
			out.append(c)
	return out
