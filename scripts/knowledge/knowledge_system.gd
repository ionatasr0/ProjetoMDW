class_name KnowledgeSystem
extends RefCounted
## Sistema de conhecimento: fragmentos por área, nós aprendidos e registro de descobertas.
## Fragmentos vêm de documentos, análises do Orion, NPCs, experimentos e exploração.
## Estudar um nó consome fragmentos da área e desbloqueia receitas, estruturas, habilidades e interações.

var fragments: Dictionary = {}    # area -> int
var learned: Dictionary = {}      # node_id -> true
var discoveries: Dictionary = {}  # "kind:id" -> {"day": int}


func add_fragments(area: String, amount: int, source: String = "") -> void:
	if amount == 0:
		return
	fragments[area] = int(fragments.get(area, 0)) + amount
	Events.knowledge_fragments_changed.emit(area, amount)
	if source != "":
		Events.toast("+%d %s (%s)" % [amount, DB.area_name(area), source], "knowledge")


func frag(area: String) -> int:
	return int(fragments.get(area, 0))


func is_learned(node_id: String) -> bool:
	return learned.has(node_id)


func missing_requirements(node_id: String) -> Array[String]:
	var out: Array[String] = []
	var n: Dictionary = DB.knowledge.get(node_id, {})
	for r in n.get("requires", []):
		if not learned.has(r):
			out.append(str(r))
	return out


func can_learn(node_id: String) -> bool:
	if learned.has(node_id) or not DB.knowledge.has(node_id):
		return false
	var n: Dictionary = DB.knowledge[node_id]
	if not missing_requirements(node_id).is_empty():
		return false
	return frag(str(n.get("area", ""))) >= int(n.get("cost", 1))


func learn(node_id: String, free: bool = false) -> bool:
	if not free and not can_learn(node_id):
		return false
	if learned.has(node_id) or not DB.knowledge.has(node_id):
		return false
	var n: Dictionary = DB.knowledge[node_id]
	if not free:
		var area := str(n.get("area", ""))
		fragments[area] = frag(area) - int(n.get("cost", 1))
	learned[node_id] = true
	Events.knowledge_learned.emit(node_id)
	Events.toast("Conhecimento adquirido: " + str(n.get("name", node_id)), "knowledge")
	return true


func has_all(ids: Array) -> bool:
	for k in ids:
		if not learned.has(k):
			return false
	return true


func unlocked_abilities() -> Array[String]:
	var out: Array[String] = []
	for k in learned:
		for a in DB.knowledge.get(k, {}).get("unlocks", {}).get("abilities", []):
			out.append(str(a))
	return out


func has_ability(ability: String) -> bool:
	return ability in unlocked_abilities()


## Registra uma descoberta. Retorna true se for nova.
func discover(kind: String, id: String, day: int = 0) -> bool:
	var key := kind + ":" + id
	if discoveries.has(key):
		return false
	discoveries[key] = {"day": day}
	Events.discovery_registered.emit(kind, id)
	return true


func is_discovered(kind: String, id: String) -> bool:
	return discoveries.has(kind + ":" + id)


func discoveries_of(kind: String) -> Array[String]:
	var out: Array[String] = []
	for key in discoveries:
		var parts := str(key).split(":", true, 1)
		if parts.size() == 2 and parts[0] == kind:
			out.append(parts[1])
	return out


func area_progress(area: String) -> Vector2i:
	var total := 0
	var done := 0
	for k in DB.knowledge:
		if DB.knowledge[k].get("area", "") == area:
			total += 1
			if learned.has(k):
				done += 1
	return Vector2i(done, total)


func to_dict() -> Dictionary:
	return {"fragments": fragments.duplicate(), "learned": learned.keys(), "discoveries": discoveries.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	fragments = d.get("fragments", {}).duplicate()
	learned = {}
	for k in d.get("learned", []):
		learned[str(k)] = true
	discoveries = d.get("discoveries", {}).duplicate(true)
