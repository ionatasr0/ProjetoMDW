class_name EnemySpawner
extends Node3D
## Coloca os inimigos de uma área (lista de dados) e lembra quem já morreu (salvo em Game.world).
## Cada entrada: {id, type, pos: Vector3, patrol: [Vector3...]}.
## respawn_days > 0 (setores do bairro): quem morreu volta depois desse número de dias (hordas estilo Diablo);
## 0 (cena feita à mão): morto fica morto.

static var enabled: bool = true   ## os testes que não são de combate desligam

var area_key: String = "cena_teste"
var spawns: Array = []
var target: Node3D
var respawn_days: int = 0


func _ready() -> void:
	if not enabled:
		return
	for s: Dictionary in spawns:
		if is_dead_id(str(s["id"])):
			continue
		var e := Enemy.create(str(s["type"]), s["pos"], s.get("patrol", []), str(s["id"]))
		e.target = target
		add_child(e)
		e.died.connect(func(en: Enemy) -> void: _record_death(en.spawn_id))


func is_dead_id(id: String) -> bool:
	if respawn_days <= 0:
		return _dead_list().has(id)
	var d: Dictionary = _dead_days()
	if not d.has(id):
		return false
	if Game.day - int(d[id]) >= respawn_days:
		d.erase(id)
		return false
	return true


func _record_death(id: String) -> void:
	if respawn_days <= 0:
		_dead_list().append(id)
	else:
		_dead_days()[id] = Game.day


func _dead_list() -> Array:
	if not Game.world.has("inimigos_mortos"):
		Game.world["inimigos_mortos"] = {}
	var d: Dictionary = Game.world["inimigos_mortos"]
	if not d.has(area_key):
		d[area_key] = []
	return d[area_key]


func _dead_days() -> Dictionary:
	if not Game.world.has("inimigos_mortos_dia"):
		Game.world["inimigos_mortos_dia"] = {}
	var d: Dictionary = Game.world["inimigos_mortos_dia"]
	if not d.has(area_key):
		d[area_key] = {}
	return d[area_key]


func alive() -> Array:
	var out: Array = []
	for c in get_children():
		if c is Enemy and not (c as Enemy).is_dead():
			out.append(c)
	return out
