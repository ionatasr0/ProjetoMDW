class_name QuestSystem
extends RefCounted
## Missões orientadas a dados (data/quests/quests.json).
## Objetivos avançam por eventos globais; recompensas e encadeamento são definidos nos dados.

var active: Dictionary = {}      # quest_id -> {"progress": Array[int]}
var completed: Dictionary = {}   # quest_id -> true
var tracked: String = ""
var chapter: int = 1

const EVENT_TYPES := {
	"craft": "item_crafted", "learn": "knowledge_learned", "repair": "machine_repaired",
	"build": "structure_built", "kill": "enemy_killed", "scan": "scanned", "reach": "poi_reached",
	"talk": "npc_talked", "recruit": "npc_recruited", "puzzle": "puzzle_solved", "read": "document_read",
	"vehicle": "vehicle_entered", "rest": "rested",
}


func connect_events() -> void:
	Events.item_crafted.connect(func(id: String, q: int) -> void: progress_event("craft", id, q))
	Events.knowledge_learned.connect(func(id: String) -> void: progress_event("learn", id))
	Events.machine_repaired.connect(func(id: String) -> void: progress_event("repair", id))
	Events.structure_built.connect(func(id: String) -> void: progress_event("build", id))
	Events.enemy_killed.connect(func(t: String) -> void: progress_event("kill", t))
	Events.scanned.connect(func(kind: String, id: String) -> void:
		progress_event("scan", id)
		progress_event("scan", kind))
	Events.poi_reached.connect(func(id: String) -> void: progress_event("reach", id))
	Events.npc_talked.connect(_on_npc_talked)
	Events.npc_recruited.connect(func(id: String) -> void: progress_event("recruit", id))
	Events.puzzle_solved.connect(func(id: String) -> void: progress_event("puzzle", id))
	Events.document_read.connect(func(id: String) -> void: progress_event("read", id))
	Events.vehicle_entered.connect(func(id: String) -> void: progress_event("vehicle", id))
	Events.rested.connect(func(_h: float) -> void: progress_event("rest", "any"))
	Events.inventory_changed.connect(refresh_state_objectives)
	Events.flag_set.connect(func(_f: String, _v: Variant) -> void: refresh_state_objectives())
	Events.region_changed.connect(func(r: String) -> void: progress_event("region", r))


func def(qid: String) -> Dictionary:
	return DB.quests.get(qid, {})


func is_active(qid: String) -> bool:
	return active.has(qid)


func is_completed(qid: String) -> bool:
	return completed.has(qid)


func start(qid: String) -> bool:
	if active.has(qid) or completed.has(qid) or not DB.quests.has(qid):
		return false
	var d := def(qid)
	var prog: Array = []
	for _o in d.get("objectives", []):
		prog.append(0)
	active[qid] = {"progress": prog}
	var ch := int(d.get("chapter", chapter))
	if str(d.get("type", "")) == "main":
		tracked = qid
		if ch != chapter:
			chapter = ch
			Events.chapter_started.emit(ch)
	elif tracked == "":
		tracked = qid
	for f in d.get("on_start", {}).get("flags", []):
		Game.set_flag(str(f), true)
	Events.quest_started.emit(qid)
	Events.toast("Nova missão: " + str(d.get("title", qid)), "quest")
	var line := str(d.get("orion_start", ""))
	if line != "":
		Events.orion_say.emit(line, "curious")
	refresh_state_objectives()
	return true


func objective_done(qid: String, idx: int) -> bool:
	var d := def(qid)
	var objs: Array = d.get("objectives", [])
	if idx >= objs.size() or not active.has(qid):
		return false
	return int(active[qid]["progress"][idx]) >= int(objs[idx].get("count", 1))


## Avança objetivos do tipo informado cujo alvo coincida (ou "any").
func progress_event(type: String, target: String, amount: int = 1) -> void:
	var to_check: Array = active.keys()
	for qid in to_check:
		if not active.has(qid):
			continue
		var objs: Array = def(qid).get("objectives", [])
		var changed := false
		for i in objs.size():
			var o: Dictionary = objs[i]
			if str(o.get("type", "")) != type:
				continue
			var tg := str(o.get("target", "any"))
			if tg != "any" and tg != target:
				continue
			if not _previous_done(qid, i):
				continue
			var need := int(o.get("count", 1))
			var cur := int(active[qid]["progress"][i])
			if cur < need:
				active[qid]["progress"][i] = mini(need, cur + amount)
				changed = true
		if changed:
			Events.quest_updated.emit(qid)
			_check_complete(qid)


## Objetivos sequenciais: um objetivo marcado "seq": true só avança após os anteriores.
func _previous_done(qid: String, idx: int) -> bool:
	var objs: Array = def(qid).get("objectives", [])
	if not bool(objs[idx].get("seq", false)):
		return true
	for j in idx:
		if not objective_done(qid, j):
			return false
	return true


## Objetivos baseados em estado (possuir item, flag ligada, nível de assentamento).
func refresh_state_objectives() -> void:
	var to_check: Array = active.keys()
	for qid in to_check:
		if not active.has(qid):
			continue
		var objs: Array = def(qid).get("objectives", [])
		var changed := false
		for i in objs.size():
			var o: Dictionary = objs[i]
			var t := str(o.get("type", ""))
			var need := int(o.get("count", 1))
			var val := -1
			match t:
				"collect":
					val = Game.inventory.count(str(o.get("target", "")))
				"flag":
					val = need if Game.get_flag(str(o.get("target", ""))) else 0
				"settlement":
					val = int(Game.settlement.indicator(str(o.get("settlement", "pontal")), str(o.get("target", ""))))
				"population":
					val = Game.settlement.population(str(o.get("target", "pontal")))
				"knowledge_count":
					val = Game.knowledge.learned.size()
			if val < 0:
				continue
			if not _previous_done(qid, i):
				continue
			var cur := int(active[qid]["progress"][i])
			var nv := mini(need, val)
			# coleta não regride depois de concluída
			if nv != cur and not (cur >= need):
				active[qid]["progress"][i] = nv
				changed = true
		if changed:
			Events.quest_updated.emit(qid)
			_check_complete(qid)


func _on_npc_talked(npc_id: String) -> void:
	# entregas: falar com o NPC carregando o item conclui o objetivo
	var to_check: Array = active.keys()
	for qid in to_check:
		if not active.has(qid):
			continue
		var objs: Array = def(qid).get("objectives", [])
		var changed := false
		for i in objs.size():
			var o: Dictionary = objs[i]
			if str(o.get("type", "")) != "deliver" or str(o.get("npc", "")) != npc_id:
				continue
			if objective_done(qid, i) or not _previous_done(qid, i):
				continue
			var item_id := str(o.get("target", ""))
			var need := int(o.get("count", 1))
			if Game.inventory.has(item_id, need):
				Game.inventory.remove(item_id, need)
				active[qid]["progress"][i] = need
				changed = true
				Events.toast("Entregue: %dx %s" % [need, DB.item_name(item_id)], "quest")
		if changed:
			Events.quest_updated.emit(qid)
			_check_complete(qid)
	progress_event("talk", npc_id)


func _check_complete(qid: String) -> void:
	var objs: Array = def(qid).get("objectives", [])
	for i in objs.size():
		if bool(objs[i].get("optional", false)):
			continue
		if not objective_done(qid, i):
			return
	complete(qid)


func complete(qid: String) -> void:
	if not active.has(qid):
		return
	var d := def(qid)
	active.erase(qid)
	completed[qid] = true
	var rw: Dictionary = d.get("rewards", {})
	for it in rw.get("items", {}):
		var left := Game.inventory.add(str(it), int(rw["items"][it]))
		if left > 0:
			Game.drop_to_storage(str(it), left)
	for area in rw.get("fragments", {}):
		Game.knowledge.add_fragments(str(area), int(rw["fragments"][area]), "missão")
	if rw.has("xp"):
		Game.party.give_xp(int(rw["xp"]))
	for com in rw.get("reputation", {}):
		Game.add_reputation(str(com), int(rw["reputation"][com]))
	for f in d.get("on_complete", {}).get("flags", []):
		Game.set_flag(str(f), true)
	Events.quest_completed.emit(qid)
	Events.toast("Missão concluída: " + str(d.get("title", qid)), "quest_done")
	var line := str(d.get("orion_complete", ""))
	if line != "":
		Events.orion_say.emit(line, "happy")
	if tracked == qid:
		tracked = ""
	for nx in d.get("next", []):
		start(str(nx))
	if tracked == "" and not active.is_empty():
		for k in active:
			if str(def(k).get("type", "")) == "main":
				tracked = k
				break
		if tracked == "":
			tracked = active.keys()[0]
	var ending := str(d.get("ending", ""))
	if ending != "":
		Events.campaign_finished.emit(ending)


func objective_text(qid: String, idx: int) -> String:
	var objs: Array = def(qid).get("objectives", [])
	var o: Dictionary = objs[idx]
	var need := int(o.get("count", 1))
	var cur: int = int(active[qid]["progress"][idx]) if active.has(qid) else need
	var txt := str(o.get("text", "?"))
	if need > 1:
		txt += " (%d/%d)" % [cur, need]
	return txt


func to_dict() -> Dictionary:
	return {"active": active.duplicate(true), "completed": completed.keys(), "tracked": tracked, "chapter": chapter}


func from_dict(d: Dictionary) -> void:
	active = {}
	var act: Dictionary = d.get("active", {})
	for qid in act:
		if DB.quests.has(qid):
			var prog: Array = []
			for v in act[qid].get("progress", []):
				prog.append(int(v))
			var n_obj: int = DB.quests[qid].get("objectives", []).size()
			while prog.size() < n_obj:
				prog.append(0)
			active[qid] = {"progress": prog}
	completed = {}
	for k in d.get("completed", []):
		completed[str(k)] = true
	tracked = str(d.get("tracked", ""))
	chapter = int(d.get("chapter", 1))
