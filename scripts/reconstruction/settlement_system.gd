class_name SettlementSystem
extends RefCounted
## Assentamentos: estruturas construídas, sobreviventes, estoque e indicadores.
## Simulação diária: produção/consumo de comida, água e energia; moral; crescimento.

const INDICATORS := ["populacao", "alimentacao", "agua", "energia", "saude", "seguranca", "infraestrutura", "producao", "tecnologia"]
const INDICATOR_NAMES := {
	"populacao": "População", "alimentacao": "Alimentação", "agua": "Água", "energia": "Energia",
	"saude": "Saúde", "seguranca": "Segurança", "infraestrutura": "Infraestrutura",
	"producao": "Produção", "tecnologia": "Desenvolvimento tecnológico",
}

var settlements: Dictionary = {}


func create(id: String, display_name: String, region: String) -> void:
	if settlements.has(id):
		return
	settlements[id] = {
		"name": display_name, "region": region, "built": {}, "survivors": [],
		"food": 10.0, "water": 10.0, "morale": 50.0, "founded": true,
	}


func has(id: String) -> bool:
	return settlements.has(id)


func get_s(id: String) -> Dictionary:
	return settlements.get(id, {})


func is_built(id: String, structure: String) -> bool:
	return settlements.has(id) and settlements[id]["built"].has(structure)


func built_level(id: String, structure: String) -> int:
	if not settlements.has(id):
		return 0
	return int(settlements[id]["built"].get(structure, 0))


func population(id: String) -> int:
	if not settlements.has(id):
		return 0
	return settlements[id]["survivors"].size() + 1  # +1: o grupo do jogador


func capacity(id: String) -> int:
	var cap := 2
	for st in get_s(id).get("built", {}):
		cap += int(DB.structures.get(st, {}).get("effects", {}).get("capacidade", 0))
	return cap


## Verifica se pode construir. Retorna "" se ok ou motivo do impedimento.
func build_block_reason(id: String, structure: String, inv: Inventory, know: KnowledgeSystem) -> String:
	var d: Dictionary = DB.structures.get(structure, {})
	if d.is_empty():
		return "Projeto desconhecido."
	if not settlements.has(id):
		return "Nenhum assentamento aqui."
	if is_built(id, structure):
		return "Já construído."
	for k in d.get("knowledge", []):
		if not know.is_learned(str(k)):
			return "Requer conhecimento: " + str(DB.knowledge.get(k, {}).get("name", k))
	for r in d.get("requires", []):
		if not is_built(id, str(r)):
			return "Requer estrutura: " + str(DB.structures.get(r, {}).get("name", r))
	for it in d.get("cost", {}):
		if inv.count(str(it)) < int(d["cost"][it]):
			return "Faltam materiais: %s (%d/%d)" % [DB.item_name(str(it)), inv.count(str(it)), int(d["cost"][it])]
	return ""


func build(id: String, structure: String, inv: Inventory, know: KnowledgeSystem) -> bool:
	if build_block_reason(id, structure, inv, know) != "":
		return false
	var d: Dictionary = DB.structures[structure]
	inv.remove_all(d.get("cost", {}))
	settlements[id]["built"][structure] = 1
	Events.structure_built.emit(structure)
	Events.settlement_changed.emit()
	return true


func add_survivor(id: String, npc_id: String) -> bool:
	if not settlements.has(id):
		return false
	var arr: Array = settlements[id]["survivors"]
	if npc_id in arr:
		return false
	arr.append(npc_id)
	Events.settlement_changed.emit()
	return true


## Calcula um indicador 0..100 (população é absoluta).
func indicator(id: String, key: String) -> float:
	if not settlements.has(id):
		return 0.0
	var s: Dictionary = settlements[id]
	if key == "populacao":
		return float(population(id))
	var v := 0.0
	for st in s["built"]:
		v += float(DB.structures.get(st, {}).get("effects", {}).get(key, 0.0))
	for e in _machine_effects(id):
		v += float(e.get(key, 0.0))
	for npc in s["survivors"]:
		var prof := str(DB.npcs.get(npc, {}).get("profession", ""))
		var bonus: Dictionary = DB.npcs.get(npc, {}).get("bonus", {})
		v += float(bonus.get(key, 0.0))
		if prof == "" and key == "producao":
			v += 2.0
	match key:
		"alimentacao":
			v += clampf(float(s["food"]) * 2.0, 0.0, 30.0)
		"agua":
			v += clampf(float(s["water"]) * 2.0, 0.0, 30.0)
		"saude":
			v += float(s["morale"]) * 0.2
	return clampf(v, 0.0, 100.0)


## Avança um dia. Retorna relatório textual.
func daily_tick(id: String) -> String:
	if not settlements.has(id):
		return ""
	var s: Dictionary = settlements[id]
	var pop := population(id)
	var food_prod := 0.0
	var water_prod := 0.0
	for st in s["built"]:
		var e: Dictionary = DB.structures.get(st, {}).get("effects", {})
		food_prod += float(e.get("food_per_day", 0.0))
		water_prod += float(e.get("water_per_day", 0.0))
	for e in _machine_effects(id):
		food_prod += float(e.get("food_per_day", 0.0))
		water_prod += float(e.get("water_per_day", 0.0))
	for npc in s["survivors"]:
		var b: Dictionary = DB.npcs.get(npc, {}).get("bonus", {})
		food_prod += float(b.get("food_per_day", 0.0))
		water_prod += float(b.get("water_per_day", 0.0))
	s["food"] = maxf(0.0, float(s["food"]) + food_prod - pop * 1.0)
	s["water"] = maxf(0.0, float(s["water"]) + water_prod - pop * 1.2)
	var morale := float(s["morale"])
	if float(s["food"]) <= 0.0 or float(s["water"]) <= 0.0:
		morale -= 10.0
	else:
		morale += 2.0
	morale += (indicator(id, "seguranca") - 30.0) * 0.05
	s["morale"] = clampf(morale, 0.0, 100.0)
	Events.settlement_changed.emit()
	return "%s: comida %.0f (+%.0f), água %.0f (+%.0f), moral %.0f" % [s["name"], s["food"], food_prod, s["water"], water_prod, s["morale"]]


func deposit(id: String, food: float, water: float) -> void:
	if not settlements.has(id):
		return
	settlements[id]["food"] = float(settlements[id]["food"]) + food
	settlements[id]["water"] = float(settlements[id]["water"]) + water
	Events.settlement_changed.emit()


## Efeitos de máquinas restauradas que abastecem este assentamento.
func _machine_effects(id: String) -> Array:
	var out: Array = []
	for mid in DB.machines:
		var m: Dictionary = DB.machines[mid]
		if str(m.get("settlement", "")) == id and Game.is_machine_repaired(mid):
			out.append(m.get("effects", {}))
	return out


## Nível de desenvolvimento 0..5, usado para transformações visíveis no mundo.
func development_stage(id: String) -> int:
	if not settlements.has(id):
		return 0
	var n: int = settlements[id]["built"].size()
	return clampi(int(n / 2.0), 0, 5)


func to_dict() -> Dictionary:
	return settlements.duplicate(true)


func from_dict(d: Dictionary) -> void:
	settlements = d.duplicate(true)
