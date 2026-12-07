extends Node
## Sessão de jogo: contém todo o estado persistente da campanha e a API de alto nível
## usada pelo mundo e pela interface (usar item, equipar, fabricar, estudar, construir...).

const START_REGION := "pontal"
const MINUTES_PER_SECOND := 1.0  # 1 dia de jogo = 24 min reais

var active_session: bool = false
var difficulty_id: String = "sobrevivente"
var difficulty: Dictionary = {}
var inventory: Inventory
var equipment: Dictionary = {}
var hotbar: Array = ["", "", "", ""]
var survival: Survival
var knowledge: KnowledgeSystem
var quests: QuestSystem
var settlement: SettlementSystem
var research: ResearchSystem
var party: PartySystem
var world: Dictionary = {}
var reputation: Dictionary = {}
var orion: Dictionary = {}
var day: int = 1
var hour: float = 7.0
var weather: String = "limpo"
var playtime: float = 0.0
var pending_load_slot: String = ""
var current_slot: String = "slot1"
var ending: String = ""

var _survival_accum := 0.0
var _last_day := 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_reset()


func _reset() -> void:
	inventory = Inventory.new(28, 35.0)
	inventory.emit_global = true
	equipment = {"melee": {}, "ranged": {}, "outfit": {}, "mask": {}, "light": {}}
	hotbar = ["", "", "", ""]
	survival = Survival.new()
	knowledge = KnowledgeSystem.new()
	quests = QuestSystem.new()
	settlement = SettlementSystem.new()
	research = ResearchSystem.new()
	party = PartySystem.new()
	party.init_defaults()
	world = {
		"flags": {}, "region": START_REGION, "player_pos": null, "player_rot": 0.0,
		"regions": {}, "machines": {}, "vehicles": {}, "npcs": {}, "checkpoint": {},
		"doors": {}, "stash": {},
	}
	reputation = {"pontal": 0, "cais": 0, "cabranca": 0}
	orion = {"found": false, "battery": 100.0, "upgrades": {}, "mood": "rest"}
	day = 1
	hour = 7.0
	weather = "limpo"
	playtime = 0.0
	ending = ""
	_last_day = 1


func new_game(diff: String) -> void:
	_reset()
	difficulty_id = diff
	difficulty = DB.difficulty(diff)
	survival.set_difficulty(difficulty)
	quests.connect_events()
	_apply_character_stats()
	for it in difficulty.get("start_items", {"agua_garrafa": 1, "barra_cereal": 1}):
		inventory.add(str(it), int(difficulty.get("start_items", {}).get(it, 1)))
	inventory.add("cano_metal", 1)
	equip_from_inventory("cano_metal")
	active_session = true
	quests.start("c1_despertar")


## Configura sessão a partir de um dicionário salvo.
func load_from_dict(d: Dictionary) -> void:
	_reset()
	difficulty_id = str(d.get("difficulty", "sobrevivente"))
	difficulty = DB.difficulty(difficulty_id)
	survival.set_difficulty(difficulty)
	inventory.from_dict(d.get("inventory", {}))
	equipment = d.get("equipment", equipment)
	for k in ["melee", "ranged", "outfit", "mask", "light"]:
		if not equipment.has(k):
			equipment[k] = {}
	hotbar = d.get("hotbar", ["", "", "", ""])
	survival.from_dict(d.get("survival", {}))
	knowledge.from_dict(d.get("knowledge", {}))
	quests.from_dict(d.get("quests", {}))
	quests.connect_events()
	settlement.from_dict(d.get("settlement", {}))
	research.from_dict(d.get("research", {}))
	party.from_dict(d.get("party", {}))
	var w: Dictionary = d.get("world", {})
	for k in w:
		world[k] = w[k]
	reputation = d.get("reputation", reputation)
	orion = d.get("orion", orion)
	day = int(d.get("day", 1))
	hour = float(d.get("hour", 7.0))
	weather = str(d.get("weather", "limpo"))
	playtime = float(d.get("playtime", 0.0))
	ending = str(d.get("ending", ""))
	_last_day = day
	_apply_character_stats(false)
	active_session = true


func to_dict() -> Dictionary:
	return {
		"difficulty": difficulty_id, "inventory": inventory.to_dict(), "equipment": equipment.duplicate(true),
		"hotbar": hotbar.duplicate(), "survival": survival.to_dict(), "knowledge": knowledge.to_dict(),
		"quests": quests.to_dict(), "settlement": settlement.to_dict(), "research": research.to_dict(), "party": party.to_dict(),
		"world": world.duplicate(true), "reputation": reputation.duplicate(), "orion": orion.duplicate(true),
		"day": day, "hour": hour, "weather": weather, "playtime": playtime, "ending": ending,
	}


func _apply_character_stats(refill: bool = true) -> void:
	var st := party.stats()
	survival.max_health = float(st.get("max_health", 100.0))
	survival.max_stamina = float(st.get("max_stamina", 100.0))
	inventory.max_weight = float(st.get("carry", 35.0)) + (12.0 if has_equipped_bag() else 0.0)
	if refill:
		survival.health = survival.max_health
		survival.stamina = survival.max_stamina
	else:
		survival.health = minf(survival.health, survival.max_health)


func has_equipped_bag() -> bool:
	return get_flag("mochila_reforcada")


func switch_character(cid: String) -> bool:
	if party.set_active(cid):
		_apply_character_stats(false)
		return true
	return false


# ------------------------------------------------------------------ tempo

func _process(delta: float) -> void:
	if not active_session or get_tree().paused:
		return
	playtime += delta
	advance_minutes(delta * MINUTES_PER_SECOND)


func advance_minutes(minutes: float) -> void:
	hour += minutes / 60.0
	if research:
		research.tick(minutes)
	while hour >= 24.0:
		hour -= 24.0
		day += 1
	if day != _last_day:
		_last_day = day
		_on_new_day()


func _on_new_day() -> void:
	var reports: Array[String] = []
	for sid in settlement.settlements:
		reports.append(settlement.daily_tick(sid))
	Events.day_passed.emit(day)
	if not reports.is_empty():
		Events.toast("Dia %d — %s" % [day, reports[0]], "info")


func is_night() -> bool:
	return hour < 5.5 or hour > 18.5


func time_string() -> String:
	return "Dia %d  %02d:%02d" % [day, int(hour), int(fmod(hour, 1.0) * 60.0)]


# ------------------------------------------------------------------ flags / mundo

func set_flag(flag: String, value: Variant = true) -> void:
	world["flags"][flag] = value
	Events.flag_set.emit(flag, value)


func get_flag(flag: String) -> bool:
	return bool(world.get("flags", {}).get(flag, false))


func region_state(rid: String) -> Dictionary:
	if not world["regions"].has(rid):
		world["regions"][rid] = {"looted": {}, "picked": {}, "killed": {}, "drops": [], "harvested": {}, "containers": {}}
	return world["regions"][rid]


func machine_state(mid: String) -> Dictionary:
	if not world["machines"].has(mid):
		world["machines"][mid] = {"installed": {}, "repaired": false, "diagnosed": false}
	return world["machines"][mid]


func is_machine_repaired(mid: String) -> bool:
	return bool(world.get("machines", {}).get(mid, {}).get("repaired", false))


func npc_state(nid: String) -> Dictionary:
	if not world["npcs"].has(nid):
		world["npcs"][nid] = {"met": false, "recruited": false, "trust": 0}
	return world["npcs"][nid]


func add_reputation(com: String, amount: int) -> void:
	reputation[com] = int(reputation.get(com, 0)) + amount
	Events.reputation_changed.emit(com, int(reputation[com]))


func drop_to_storage(item_id: String, qty: int) -> void:
	## Itens que não cabem vão para o depósito do assentamento principal.
	var inv := storage_inventory("pontal")
	inv.add(item_id, qty, -2.0, true)
	Events.toast("%dx %s enviados ao depósito do Pontal." % [qty, DB.item_name(item_id)], "info")


func storage_inventory(settlement_id: String) -> Inventory:
	var key := "storage_" + settlement_id
	var inv := Inventory.new(60, 400.0)
	var rs := region_state("pontal")
	if rs["containers"].has(key):
		inv.from_dict(rs["containers"][key])
	inv.changed.connect(func() -> void: rs["containers"][key] = inv.to_dict())
	return inv


func recruit_npc(nid: String) -> void:
	var st := npc_state(nid)
	if st["recruited"]:
		return
	st["recruited"] = true
	var npc: Dictionary = DB.npcs.get(nid, {})
	var target := str(npc.get("joins", "pontal"))
	if settlement.has(target):
		settlement.add_survivor(target, nid)
	var cid := str(npc.get("playable", ""))
	if cid != "":
		party.unlock(cid)
	Events.npc_recruited.emit(nid)


# ------------------------------------------------------------------ itens

func use_item(item_id: String) -> bool:
	var d := DB.item(item_id)
	if d.is_empty() or not inventory.has(item_id):
		return false
	var use: Dictionary = d.get("use", {})
	if use.is_empty():
		return false
	if use.has("requires_knowledge") and not knowledge.is_learned(str(use["requires_knowledge"])):
		Events.toast("Você não sabe usar isso com segurança ainda.", "warn")
		return false
	survival.apply_use(use)
	inventory.remove(item_id, 1)
	if use.has("gives"):
		for g in use["gives"]:
			inventory.add(str(g), int(use["gives"][g]))
	if use.has("orion_battery"):
		orion["battery"] = minf(100.0, float(orion.get("battery", 0.0)) + float(use["orion_battery"]))
	if use.has("orion_upgrade"):
		orion["upgrades"][str(use["orion_upgrade"])] = true
		Events.toast("Orion recebeu uma melhoria: " + str(d.get("name", item_id)), "knowledge")
	var snd := str(use.get("sound", "eat"))
	AudioManager.play_sfx(snd)
	Events.item_used.emit(item_id)
	Events.survival_changed.emit()
	return true


func equip_slot_for(item_id: String) -> String:
	return str(DB.item(item_id).get("equip", ""))


func equip_from_inventory(item_id: String, slot_index: int = -1) -> bool:
	var slot := equip_slot_for(item_id)
	if slot == "" or not equipment.has(slot):
		return false
	var idx := slot_index
	if idx < 0:
		for i in inventory.slots.size():
			if inventory.slots[i]["id"] == item_id:
				idx = i
				break
	if idx < 0 or idx >= inventory.slots.size() or inventory.slots[idx]["id"] != item_id:
		return false
	var taken := inventory.take_slot(idx, 1)
	if not equipment[slot].is_empty():
		unequip(slot)
	equipment[slot] = {"id": taken["id"], "dur": float(taken["dur"]), "mag": 0}
	Events.equipment_changed.emit()
	return true


func unequip(slot: String) -> bool:
	if equipment.get(slot, {}).is_empty():
		return false
	var e: Dictionary = equipment[slot]
	if slot == "ranged" and int(e.get("mag", 0)) > 0:
		var ammo := str(DB.item(e["id"]).get("weapon", {}).get("ammo", ""))
		if ammo != "":
			inventory.add(ammo, int(e["mag"]), -2.0, true)
	inventory.add(str(e["id"]), 1, float(e.get("dur", -1.0)), true)
	equipment[slot] = {}
	Events.equipment_changed.emit()
	return true


func equipped_id(slot: String) -> String:
	return str(equipment.get(slot, {}).get("id", ""))


## Desgasta o equipamento. Retorna true se quebrou.
func wear_equipment(slot: String, amount: float) -> bool:
	var e: Dictionary = equipment.get(slot, {})
	if e.is_empty() or float(e.get("dur", -1.0)) < 0.0:
		return false
	e["dur"] = float(e["dur"]) - amount
	if float(e["dur"]) <= 0.0:
		Events.toast("%s quebrou!" % DB.item_name(str(e["id"])), "warn")
		var scrap: Dictionary = DB.item(str(e["id"])).get("dismantle", {})
		for s in scrap:
			inventory.add(str(s), maxi(1, int(int(scrap[s]) / 2.0)))
		equipment[slot] = {}
		Events.equipment_changed.emit()
		return true
	return false


func insulation() -> float:
	var v := 0.0
	var o := equipped_id("outfit")
	if o != "":
		v += float(DB.item(o).get("insulation", 0.0))
	var cdef := party.active_def()
	var outfits: Array = cdef.get("outfits", [])
	var oi := party.outfit(party.active_id)
	if oi < outfits.size():
		v += float(outfits[oi].get("insulation", 0.0))
	return v


func contamination_protection() -> float:
	var m := equipped_id("mask")
	return float(DB.item(m).get("protection", 0.0)) if m != "" else 0.0


# ------------------------------------------------------------------ conhecimento

## Ler um documento: registra descoberta e concede fragmentos (apenas na primeira vez).
func read_document(doc_id: String) -> bool:
	var doc: Dictionary = DB.documents.get(doc_id, {})
	if doc.is_empty():
		return false
	var is_new := knowledge.discover("document", doc_id, day)
	if is_new:
		var kg: Dictionary = doc.get("knowledge", {})
		for area in kg:
			knowledge.add_fragments(str(area), int(kg[area]) + int(party.stats().get("study_bonus", 0)), "leitura")
		for f in doc.get("flags", []):
			set_flag(str(f), true)
		party.give_xp(15)
	Events.document_read.emit(doc_id)
	return is_new


func study(node_id: String) -> bool:
	if knowledge.learn(node_id):
		party.give_xp(25)
		AudioManager.play_sfx("learn")
		var n: Dictionary = DB.knowledge.get(node_id, {})
		var line := str(n.get("orion", ""))
		if line != "":
			Events.orion_say.emit(line, "happy")
		return true
	return false


func recipe_known(recipe_id: String) -> bool:
	var r: Dictionary = DB.recipes.get(recipe_id, {})
	if str(r.get("blueprint", "")) != "" and not has_blueprint(str(r["blueprint"])):
		return false
	return knowledge.has_all(r.get("knowledge", []))


## Projetos (plantas técnicas) achados no mundo ou ganhos em pesquisa destravam receitas avançadas.
func has_blueprint(bid: String) -> bool:
	return knowledge.is_discovered("blueprint", bid)


func unlock_blueprint(bid: String) -> bool:
	if not DB.blueprints.has(bid) or has_blueprint(bid):
		return false
	knowledge.discover("blueprint", bid, day)
	Events.blueprint_unlocked.emit(bid)
	Events.toast("Projeto destravado: " + str(DB.blueprints[bid].get("name", bid)), "knowledge")
	return true


func is_dead() -> bool:
	return survival.is_dead()
