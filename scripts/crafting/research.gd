class_name ResearchSystem
extends RefCounted
## Pesquisa (LAB 05): projetos de data/config/research.json feitos numa estação (bancada, eletrônica, química…).
## Gasta materiais ao começar e anda com o TEMPO DO JOGO (Game.advance_minutes → tick). Uma pesquisa por vez.
## Ao terminar: fragmentos da área, conhecimentos aprendidos de graça e/ou um projeto (planta) destravado.

var current: String = ""        ## pesquisa em andamento ("" = nenhuma)
var station: String = ""
var elapsed: float = 0.0        ## minutos de jogo
var done: Dictionary = {}       ## id -> dia em que terminou


static func def(id: String) -> Dictionary:
	return DB.research.get(id, {})


func is_done(id: String) -> bool:
	return done.has(id)


func progress() -> float:
	if current == "":
		return 0.0
	return clampf(elapsed / maxf(1.0, float(def(current).get("minutes", 1))), 0.0, 1.0)


func minutes_left() -> float:
	if current == "":
		return 0.0
	return maxf(0.0, float(def(current).get("minutes", 1)) - elapsed)


## Motivo para não poder começar ("" = pode).
func block_reason(id: String, at_station: String, inv: Inventory, know: KnowledgeSystem) -> String:
	var d := def(id)
	if d.is_empty():
		return "Pesquisa desconhecida."
	if is_done(id):
		return "Já pesquisado."
	if current != "":
		return "Já há uma pesquisa em andamento."
	var need := str(d.get("station", "bancada"))
	if need != at_station:
		return "Precisa de: " + Crafting.station_name(need)
	var miss: PackedStringArray = []
	for k in d.get("requires", []):
		if not know.is_learned(str(k)):
			miss.append(str(DB.knowledge.get(str(k), {}).get("name", k)))
	if not miss.is_empty():
		return "Precisa saber: " + ", ".join(miss)
	var cost: Dictionary = d.get("cost", {})
	for it: String in cost:
		if inv.count(it) < int(cost[it]):
			return "Falta: %s (%d/%d)" % [DB.item_name(it), inv.count(it), int(cost[it])]
	return ""


func start(id: String, at_station: String) -> bool:
	if block_reason(id, at_station, Game.inventory, Game.knowledge) != "":
		return false
	var cost: Dictionary = def(id).get("cost", {})
	for it: String in cost:
		Game.inventory.remove(it, int(cost[it]))
	current = id
	station = at_station
	elapsed = 0.0
	Events.research_started.emit(id)
	return true


func cancel() -> void:
	current = ""
	elapsed = 0.0


## Avança a pesquisa (minutos de jogo). Retorna o id concluído ou "".
func tick(minutes: float) -> String:
	if current == "":
		return ""
	elapsed += minutes
	if elapsed < float(def(current).get("minutes", 1)):
		return ""
	return _finish()


func _finish() -> String:
	var id := current
	var d := def(id)
	current = ""
	elapsed = 0.0
	done[id] = Game.day
	if str(d.get("area", "")) != "" and int(d.get("fragments", 0)) > 0:
		Game.knowledge.add_fragments(str(d["area"]), int(d["fragments"]), "pesquisa")
	for k in d.get("learn", []):
		Game.knowledge.learn(str(k), true)
	if str(d.get("blueprint", "")) != "":
		Game.unlock_blueprint(str(d["blueprint"]))
	Game.set_flag("pesquisa_concluida")
	Events.research_done.emit(id)
	Events.toast("Pesquisa concluída: " + str(d.get("name", id)), "quest")
	return id


func available(at_station: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in DB.research:
		if str(def(id).get("station", "")) == at_station and not is_done(id):
			out.append(id)
	return out


func to_dict() -> Dictionary:
	return {"current": current, "station": station, "elapsed": elapsed, "done": done.duplicate()}


func from_dict(d: Dictionary) -> void:
	current = str(d.get("current", ""))
	station = str(d.get("station", ""))
	elapsed = float(d.get("elapsed", 0.0))
	done = (d.get("done", {}) as Dictionary).duplicate()
