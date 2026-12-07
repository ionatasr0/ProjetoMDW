class_name Crafting
extends RefCounted
## Fabricação, desmontagem e reparo de equipamentos.
## Receitas: data/recipes/recipes.json — ingredientes, conhecimento, ferramentas e estação.

const STATION_NAMES := {
	"none": "À mão", "bancada": "Bancada de trabalho", "quimica": "Estação química",
	"eletronica": "Bancada de eletrônica", "laboratorio": "Laboratório", "fogueira": "Fogueira",
}


static func station_name(st: String) -> String:
	return STATION_NAMES.get(st, st)


## Estações disponíveis: "none" sempre; outras conforme a estação próxima / assentamento.
static func block_reason(recipe_id: String, station: String, inv: Inventory = null) -> String:
	if inv == null:
		inv = Game.inventory
	var r: Dictionary = DB.recipes.get(recipe_id, {})
	if r.is_empty():
		return "Receita inexistente."
	for k in r.get("knowledge", []):
		if not Game.knowledge.is_learned(str(k)):
			return "Requer conhecimento: " + str(DB.knowledge.get(k, {}).get("name", k))
	var bp := str(r.get("blueprint", ""))
	if bp != "" and not Game.has_blueprint(bp):
		return "Requer projeto: " + str(DB.blueprints.get(bp, {}).get("name", bp))
	var need_station := str(r.get("station", "none"))
	if need_station != "none" and need_station != station:
		# laboratório também atende química e eletrônica
		if not (station == "laboratorio" and need_station in ["quimica", "eletronica", "bancada"]):
			return "Requer estação: " + station_name(need_station)
	for t in r.get("tools", []):
		if not inv.has(str(t)) and Game.equipped_id("melee") != str(t):
			return "Requer ferramenta: " + DB.item_name(str(t))
	for ing in r.get("ingredients", {}):
		if inv.count(str(ing)) < int(r["ingredients"][ing]):
			return "Faltam: %s (%d/%d)" % [DB.item_name(str(ing)), inv.count(str(ing)), int(r["ingredients"][ing])]
	var res := str(r.get("result", ""))
	var qty := int(r.get("qty", 1))
	var freed := 0.0
	for ing in r.get("ingredients", {}):
		freed += Inventory.item_weight(str(ing)) * int(r["ingredients"][ing])
	if Inventory.item_weight(res) * qty > inv.free_weight() + freed + 0.001:
		return "Inventário pesado demais."
	return ""


static func craft(recipe_id: String, station: String) -> bool:
	if block_reason(recipe_id, station) != "":
		return false
	var r: Dictionary = DB.recipes[recipe_id]
	Game.inventory.remove_all(r.get("ingredients", {}))
	var res := str(r.get("result", ""))
	var qty := int(r.get("qty", 1))
	var left := Game.inventory.add(res, qty, -2.0, true)
	if left > 0:
		Game.drop_to_storage(res, left)
	# experimento: fabricar pela primeira vez gera conhecimento prático
	if Game.knowledge.discover("recipe", recipe_id, Game.day):
		var area := str(r.get("area", ""))
		if area != "":
			Game.knowledge.add_fragments(area, 1, "experimento")
	Game.party.give_xp(int(r.get("xp", 10)))
	AudioManager.play_sfx("craft")
	Events.item_crafted.emit(res, qty)
	return true


static func craft_time(recipe_id: String) -> float:
	var r: Dictionary = DB.recipes.get(recipe_id, {})
	var spd := float(Game.party.stats().get("craft_speed", 1.0))
	return float(r.get("time", 1.5)) / maxf(spd, 0.1)


static func recipes_for_station(station: String, only_known: bool = false) -> Array[String]:
	var out: Array[String] = []
	for rid in DB.recipes:
		if only_known and not Game.recipe_known(rid):
			continue
		var st := str(DB.recipes[rid].get("station", "none"))
		if st == "none" or st == station or (station == "laboratorio" and st in ["quimica", "eletronica", "bancada"]):
			out.append(rid)
	out.sort_custom(func(a: String, b: String) -> bool:
		return str(DB.recipes[a].get("category", "")) + a < str(DB.recipes[b].get("category", "")) + b)
	return out


## Desmontagem: converte um item em componentes.
static func can_dismantle(item_id: String) -> bool:
	return not DB.item(item_id).get("dismantle", {}).is_empty()


static func dismantle(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= Game.inventory.slots.size():
		return false
	var item_id := str(Game.inventory.slots[slot_index]["id"])
	var parts: Dictionary = DB.item(item_id).get("dismantle", {})
	if parts.is_empty():
		return false
	Game.inventory.take_slot(slot_index, 1)
	var bonus := 1 if Game.knowledge.is_learned("mecanica_basica") else 0
	var got: Array[String] = []
	for p in parts:
		var q := int(parts[p]) + (bonus if randf() < 0.3 else 0)
		Game.inventory.add(str(p), q, -2.0, true)
		got.append("%dx %s" % [q, DB.item_name(str(p))])
	if Game.knowledge.discover("dismantle", item_id, Game.day):
		Game.knowledge.add_fragments(str(DB.item(item_id).get("area", "mecanica")), 1, "desmontagem")
	AudioManager.play_sfx("craft")
	Events.item_dismantled.emit(item_id)
	Events.toast("Desmontado: " + ", ".join(got), "info")
	return true


## Reparo de equipamento: usa "kit_reparo" ou materiais definidos em "repair_with".
static func repair_cost(item_id: String) -> Dictionary:
	var d := DB.item(item_id)
	return d.get("repair_with", {"sucata": 2})


static func can_repair_equipped(slot: String) -> String:
	var e: Dictionary = Game.equipment.get(slot, {})
	if e.is_empty():
		return "Nada equipado."
	var maxd := Inventory.max_durability(str(e["id"]))
	if maxd < 0.0:
		return "Este item não se desgasta."
	if float(e.get("dur", 0)) >= maxd:
		return "Já está em perfeito estado."
	if not Game.inventory.has_all(repair_cost(str(e["id"]))):
		var parts: Array[String] = []
		var rc := repair_cost(str(e["id"]))
		for k in rc:
			parts.append("%dx %s" % [int(rc[k]), DB.item_name(str(k))])
		return "Requer: " + ", ".join(parts)
	return ""


static func repair_equipped(slot: String) -> bool:
	if can_repair_equipped(slot) != "":
		return false
	var e: Dictionary = Game.equipment[slot]
	Game.inventory.remove_all(repair_cost(str(e["id"])))
	var maxd := Inventory.max_durability(str(e["id"]))
	var eff := float(Game.party.stats().get("repair", 1.0))
	e["dur"] = minf(maxd, float(e["dur"]) + maxd * 0.6 * eff)
	AudioManager.play_sfx("repair")
	Events.equipment_changed.emit()
	Game.party.give_xp(8)
	return true
