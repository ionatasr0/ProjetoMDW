extends Node
## Banco de dados do jogo: carrega todas as definições em JSON (res://data).
## A lógica do jogo nunca deve conter definições de conteúdo duplicadas.

var items: Dictionary = {}
var recipes: Dictionary = {}
var knowledge: Dictionary = {}
var knowledge_areas: Array = []
var quests: Dictionary = {}
var chapters: Array = []
var dialogues: Dictionary = {}
var characters: Dictionary = {}
var npcs: Dictionary = {}
var enemies: Dictionary = {}
var structures: Dictionary = {}
var machines: Dictionary = {}
var vehicles: Dictionary = {}
var documents: Dictionary = {}
var puzzles: Dictionary = {}
var scan_targets: Dictionary = {}
var research: Dictionary = {}
var blueprints: Dictionary = {}
var salvage: Dictionary = {}
var orion_lines: Dictionary = {}
var difficulties: Dictionary = {}
var regions: Dictionary = {}
var load_errors: PackedStringArray = []

const REGION_IDS: Array[String] = ["pontal", "trapiche", "cais", "cabranca"]


func _ready() -> void:
	load_all()


func load_all() -> void:
	load_errors.clear()
	items = _load("res://data/items/items.json")
	recipes = _load("res://data/recipes/recipes.json")
	var k := _load("res://data/knowledge/knowledge.json")
	knowledge_areas = k.get("areas", [])
	knowledge = k.get("nodes", {})
	var q := _load("res://data/quests/quests.json")
	chapters = q.get("chapters", [])
	quests = q.get("quests", {})
	dialogues = _load("res://data/dialogues/dialogues.json")
	characters = _load("res://data/characters/characters.json")
	npcs = _load("res://data/characters/npcs.json")
	enemies = _load("res://data/characters/enemies.json")
	structures = _load("res://data/config/structures.json")
	machines = _load("res://data/config/machines.json")
	vehicles = _load("res://data/config/vehicles.json")
	documents = _load("res://data/knowledge/documents.json")
	puzzles = _load("res://data/config/puzzles.json")
	scan_targets = _load("res://data/knowledge/scan_targets.json")
	research = _load("res://data/config/research.json")
	blueprints = _load("res://data/recipes/blueprints.json")
	salvage = _load("res://data/config/salvage.json")
	orion_lines = _load("res://data/dialogues/orion_lines.json")
	difficulties = _load("res://data/config/difficulty.json")
	regions.clear()
	for rid in REGION_IDS:
		regions[rid] = _load("res://data/regions/%s.json" % rid)


func _load(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		load_errors.append("Arquivo ausente: " + path)
		push_error("[DB] Arquivo ausente: " + path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		var msg := "%s: linha %d: %s" % [path, json.get_error_line(), json.get_error_message()]
		load_errors.append(msg)
		push_error("[DB] " + msg)
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		load_errors.append(path + ": raiz não é objeto")
		return {}
	return json.data


# ---------------------------------------------------------------- consultas

func item(id: String) -> Dictionary:
	return items.get(id, {})


func item_name(id: String) -> String:
	return str(items.get(id, {}).get("name", id))


func has_item(id: String) -> bool:
	return items.has(id)


func area_name(area_id: String) -> String:
	for a in knowledge_areas:
		if a.get("id", "") == area_id:
			return str(a.get("name", area_id))
	return area_id


func area_color(area_id: String) -> Color:
	for a in knowledge_areas:
		if a.get("id", "") == area_id:
			return Color(str(a.get("color", "#c9b37e")))
	return Color("#c9b37e")


func difficulty(id: String) -> Dictionary:
	return difficulties.get(id, difficulties.get("sobrevivente", {}))


func region(id: String) -> Dictionary:
	return regions.get(id, {})


func region_name(id: String) -> String:
	return str(regions.get(id, {}).get("name", id))


func dialogue(id: String) -> Dictionary:
	return dialogues.get(id, {})


# ---------------------------------------------------------------- validação

## Verifica integridade referencial de todos os dados. Retorna lista de erros.
func validate() -> PackedStringArray:
	var errs: PackedStringArray = load_errors.duplicate()
	for rid in recipes:
		var r: Dictionary = recipes[rid]
		if not items.has(r.get("result", "")):
			errs.append("Receita %s: resultado inexistente %s" % [rid, r.get("result", "")])
		for ing in r.get("ingredients", {}):
			if not items.has(ing):
				errs.append("Receita %s: ingrediente inexistente %s" % [rid, ing])
		for t in r.get("tools", []):
			if not items.has(t):
				errs.append("Receita %s: ferramenta inexistente %s" % [rid, t])
		for kn in r.get("knowledge", []):
			if not knowledge.has(kn):
				errs.append("Receita %s: conhecimento inexistente %s" % [rid, kn])
	for kid in knowledge:
		var n: Dictionary = knowledge[kid]
		for req in n.get("requires", []):
			if not knowledge.has(req):
				errs.append("Conhecimento %s: requisito inexistente %s" % [kid, req])
		for rec in n.get("unlocks", {}).get("recipes", []):
			if not recipes.has(rec):
				errs.append("Conhecimento %s: receita inexistente %s" % [kid, rec])
		for st in n.get("unlocks", {}).get("structures", []):
			if not structures.has(st):
				errs.append("Conhecimento %s: estrutura inexistente %s" % [kid, st])
		var found := false
		for a in knowledge_areas:
			if a.get("id", "") == n.get("area", ""):
				found = true
		if not found:
			errs.append("Conhecimento %s: área inexistente %s" % [kid, n.get("area", "")])
	for rid in research:
		var rd: Dictionary = research[rid]
		for it in rd.get("cost", {}):
			if not items.has(str(it)):
				errs.append("Pesquisa %s: item inexistente %s" % [rid, it])
		for k in rd.get("learn", []) + rd.get("requires", []):
			if not knowledge.has(str(k)):
				errs.append("Pesquisa %s: conhecimento inexistente %s" % [rid, k])
		if str(rd.get("blueprint", "")) != "" and not blueprints.has(str(rd["blueprint"])):
			errs.append("Pesquisa %s: projeto inexistente %s" % [rid, rd["blueprint"]])
	for bid in blueprints:
		for r in blueprints[bid].get("recipes", []):
			if not recipes.has(str(r)):
				errs.append("Projeto %s: receita inexistente %s" % [bid, r])
	for sk in salvage:
		for it in salvage[sk].get("loot", {}):
			if not items.has(str(it)):
				errs.append("Sucata %s: item inexistente %s" % [sk, it])
	for tid in scan_targets:
		var st: Dictionary = scan_targets[tid]
		if area_name(str(st.get("area", ""))) == str(st.get("area", "")):
			errs.append("Alvo de análise %s: área inexistente %s" % [tid, st.get("area", "")])
		if st.has("document") and not documents.has(str(st["document"])):
			errs.append("Alvo de análise %s: documento inexistente %s" % [tid, st["document"]])
	for iid in items:
		var it: Dictionary = items[iid]
		for d in it.get("dismantle", {}):
			if not items.has(d):
				errs.append("Item %s: desmontagem gera item inexistente %s" % [iid, d])
		var w: Dictionary = it.get("weapon", {})
		if w.has("ammo") and not items.has(w["ammo"]):
			errs.append("Item %s: munição inexistente %s" % [iid, w["ammo"]])
	for qid in quests:
		var q: Dictionary = quests[qid]
		for nx in q.get("next", []):
			if not quests.has(nx):
				errs.append("Missão %s: próxima inexistente %s" % [qid, nx])
		for ob in q.get("objectives", []):
			var t := str(ob.get("type", ""))
			var tg := str(ob.get("target", ""))
			match t:
				"collect", "craft", "deliver":
					if not items.has(tg):
						errs.append("Missão %s: item alvo inexistente %s" % [qid, tg])
				"learn":
					if not knowledge.has(tg):
						errs.append("Missão %s: conhecimento alvo inexistente %s" % [qid, tg])
				"build":
					if not structures.has(tg):
						errs.append("Missão %s: estrutura alvo inexistente %s" % [qid, tg])
				"repair":
					if not machines.has(tg):
						errs.append("Missão %s: máquina alvo inexistente %s" % [qid, tg])
				"talk", "recruit":
					if not npcs.has(tg):
						errs.append("Missão %s: NPC alvo inexistente %s" % [qid, tg])
				"read":
					if not documents.has(tg):
						errs.append("Missão %s: documento inexistente %s" % [qid, tg])
				"puzzle":
					if not puzzles.has(tg):
						errs.append("Missão %s: enigma inexistente %s" % [qid, tg])
				"kill":
					if tg != "any" and not enemies.has(tg):
						errs.append("Missão %s: inimigo inexistente %s" % [qid, tg])
		for it_id in q.get("rewards", {}).get("items", {}):
			if not items.has(it_id):
				errs.append("Missão %s: recompensa inexistente %s" % [qid, it_id])
	for sid in structures:
		for ing in structures[sid].get("cost", {}):
			if not items.has(ing):
				errs.append("Estrutura %s: custo inexistente %s" % [sid, ing])
		for kn in structures[sid].get("knowledge", []):
			if not knowledge.has(kn):
				errs.append("Estrutura %s: conhecimento inexistente %s" % [sid, kn])
	for mid in machines:
		for c in machines[mid].get("components", {}):
			if not items.has(c):
				errs.append("Máquina %s: componente inexistente %s" % [mid, c])
		for kn in machines[mid].get("knowledge", []):
			if not knowledge.has(kn):
				errs.append("Máquina %s: conhecimento inexistente %s" % [mid, kn])
	for vid in vehicles:
		for c in vehicles[vid].get("components", {}):
			if not items.has(c):
				errs.append("Veículo %s: componente inexistente %s" % [vid, c])
	for did in dialogues:
		var nodes: Dictionary = dialogues[did].get("nodes", {})
		if not nodes.has("start"):
			errs.append("Diálogo %s: sem nó 'start'" % did)
		for nid in nodes:
			for ch in nodes[nid].get("choices", []):
				var nx := str(ch.get("next", "end"))
				if nx != "end" and not nodes.has(nx):
					errs.append("Diálogo %s/%s: próximo nó inexistente %s" % [did, nid, nx])
				for eff in ch.get("effects", []):
					if eff.get("type", "") in ["give_item", "take_item"] and not items.has(eff.get("id", "")):
						errs.append("Diálogo %s: item inexistente %s" % [did, eff.get("id", "")])
					if eff.get("type", "") == "start_quest" and not quests.has(eff.get("id", "")):
						errs.append("Diálogo %s: missão inexistente %s" % [did, eff.get("id", "")])
	for nid in npcs:
		var dlg := str(npcs[nid].get("dialogue", ""))
		if dlg != "" and not dialogues.has(dlg):
			errs.append("NPC %s: diálogo inexistente %s" % [nid, dlg])
	for doc_id in documents:
		var kg: Dictionary = documents[doc_id].get("knowledge", {})
		for area in kg:
			var ok := false
			for a in knowledge_areas:
				if a.get("id", "") == area:
					ok = true
			if not ok:
				errs.append("Documento %s: área inexistente %s" % [doc_id, area])
	for rid in regions:
		var r: Dictionary = regions[rid]
		if r.is_empty():
			continue
		for e in r.get("exits", []):
			if not regions.has(e.get("to", "")):
				errs.append("Região %s: saída para região inexistente %s" % [rid, e.get("to", "")])
		for e in r.get("enemies", []):
			if not enemies.has(e.get("type", "")):
				errs.append("Região %s: inimigo inexistente %s" % [rid, e.get("type", "")])
		for p in r.get("pickups", []):
			if not items.has(p.get("item", "")):
				errs.append("Região %s: coletável inexistente %s" % [rid, p.get("item", "")])
		for c in r.get("containers", []):
			for it_id in c.get("loot", {}):
				if not items.has(it_id):
					errs.append("Região %s: saque inexistente %s" % [rid, it_id])
		for m in r.get("machines", []):
			if not machines.has(m.get("id", "")):
				errs.append("Região %s: máquina inexistente %s" % [rid, m.get("id", "")])
		for d in r.get("documents", []):
			if not documents.has(d.get("id", "")):
				errs.append("Região %s: documento inexistente %s" % [rid, d.get("id", "")])
		for n in r.get("npcs", []):
			if not npcs.has(n.get("id", "")):
				errs.append("Região %s: NPC inexistente %s" % [rid, n.get("id", "")])
		for v in r.get("vehicles", []):
			if not vehicles.has(v.get("type", "")):
				errs.append("Região %s: veículo inexistente %s" % [rid, v.get("type", "")])
		for t in r.get("terminals", []):
			if t.has("puzzle") and not puzzles.has(t["puzzle"]):
				errs.append("Região %s: enigma inexistente %s" % [rid, t["puzzle"]])
			if t.has("document") and not documents.has(t["document"]):
				errs.append("Região %s: documento inexistente %s" % [rid, t["document"]])
	return errs
