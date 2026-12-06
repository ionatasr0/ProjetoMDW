class_name DialogueRunner
extends RefCounted
## Executa diálogos ramificados definidos em data/dialogues/dialogues.json.
## Condições e efeitos são declarativos; a interface só exibe e escolhe.

var dialogue_id: String = ""
var npc_id: String = ""
var node_id: String = "start"
var data: Dictionary = {}
var trade_requested: String = ""


func start(p_dialogue: String, p_npc: String) -> bool:
	data = DB.dialogue(p_dialogue)
	if data.is_empty():
		return false
	dialogue_id = p_dialogue
	npc_id = p_npc
	Game.npc_state(p_npc)["met"] = true
	Events.npc_talked.emit(p_npc)
	return goto("start")


func current() -> Dictionary:
	return data.get("nodes", {}).get(node_id, {})


func goto(nid: String) -> bool:
	if nid == "end" or not data.get("nodes", {}).has(nid):
		node_id = "end"
		return false
	node_id = nid
	trade_requested = ""
	apply_effects(current().get("effects", []))
	return true


## Opções visíveis (condições satisfeitas).
func visible_choices() -> Array:
	var out: Array = []
	for ch in current().get("choices", []):
		if check_conditions(ch.get("cond", [])):
			out.append(ch)
	return out


func choose(choice: Dictionary) -> bool:
	apply_effects(choice.get("effects", []))
	return goto(str(choice.get("next", "end")))


static func check_conditions(conds: Array) -> bool:
	for c in conds:
		if not check(c):
			return false
	return true


static func check(c: Dictionary) -> bool:
	var id := str(c.get("id", ""))
	match str(c.get("type", "")):
		"flag":
			return Game.get_flag(id)
		"not_flag":
			return not Game.get_flag(id)
		"item":
			return Game.inventory.has(id, int(c.get("qty", 1)))
		"quest_active":
			return Game.quests.is_active(id)
		"quest_done":
			return Game.quests.is_completed(id)
		"not_quest":
			return not Game.quests.is_active(id) and not Game.quests.is_completed(id)
		"knowledge":
			return Game.knowledge.is_learned(id)
		"recruited":
			return bool(Game.npc_state(id).get("recruited", false))
		"not_recruited":
			return not bool(Game.npc_state(id).get("recruited", false))
		"machine":
			return Game.is_machine_repaired(id)
		"rep":
			return int(Game.reputation.get(str(c.get("community", "")), 0)) >= int(c.get("min", 0))
	return true


func apply_effects(effects: Array) -> void:
	for e in effects:
		var id := str(e.get("id", ""))
		match str(e.get("type", "")):
			"set_flag":
				Game.set_flag(id, true)
			"give_item":
				var left := Game.inventory.add(id, int(e.get("qty", 1)))
				if left > 0:
					Game.drop_to_storage(id, left)
				Events.toast("Recebido: %dx %s" % [int(e.get("qty", 1)), DB.item_name(id)], "item")
			"take_item":
				Game.inventory.remove(id, int(e.get("qty", 1)))
			"start_quest":
				Game.quests.start(id)
			"recruit":
				Game.recruit_npc(id)
			"reputation":
				Game.add_reputation(str(e.get("community", "")), int(e.get("amount", 0)))
			"fragments":
				Game.knowledge.add_fragments(str(e.get("area", "")), int(e.get("amount", 1)), "conversa")
			"trade":
				trade_requested = id
			"heal":
				Game.survival.heal(float(e.get("amount", 20)))
				Game.survival.bleeding = 0
			"orion":
				Events.orion_say.emit(str(e.get("text", "")), str(e.get("mood", "curious")))
			"xp":
				Game.party.give_xp(int(e.get("amount", 10)))
