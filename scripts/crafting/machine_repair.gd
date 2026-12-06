class_name MachineRepair
extends RefCounted
## Restauração de máquinas danificadas do mundo (geradores, bombas, rádios, terminais, veículos fixos).
## Fluxo: investigar (Orion diagnostica) -> obter componentes -> instalar -> restaurar.

static func def(mid: String) -> Dictionary:
	return DB.machines.get(mid, {})


static func diagnose(mid: String) -> void:
	var st := Game.machine_state(mid)
	if not st["diagnosed"]:
		st["diagnosed"] = true
		var area := str(def(mid).get("area", "mecanica"))
		Game.knowledge.add_fragments(area, int(def(mid).get("diagnose_fragments", 1)), "diagnóstico")
		Game.knowledge.discover("machine", mid, Game.day)
		Events.scanned.emit("machine", mid)


static func is_diagnosed(mid: String) -> bool:
	return bool(Game.machine_state(mid).get("diagnosed", false))


static func missing_components(mid: String) -> Dictionary:
	var st := Game.machine_state(mid)
	var out := {}
	var comps: Dictionary = def(mid).get("components", {})
	for c in comps:
		var have := int(st["installed"].get(c, 0))
		if have < int(comps[c]):
			out[c] = int(comps[c]) - have
	return out


## Instala todos os componentes que o jogador tiver. Retorna quantos foram instalados.
static func install_components(mid: String) -> int:
	var st := Game.machine_state(mid)
	var miss := missing_components(mid)
	var n := 0
	for c in miss:
		var can := mini(Game.inventory.count(str(c)), int(miss[c]))
		if can > 0:
			Game.inventory.remove(str(c), can)
			st["installed"][c] = int(st["installed"].get(c, 0)) + can
			n += can
	if n > 0:
		AudioManager.play_sfx("craft")
	return n


static func block_reason(mid: String) -> String:
	var d := def(mid)
	if Game.is_machine_repaired(mid):
		return "Já está funcionando."
	if not is_diagnosed(mid):
		return "Peça ao Orion para diagnosticar a máquina."
	for k in d.get("knowledge", []):
		if not Game.knowledge.is_learned(str(k)):
			return "Requer conhecimento: " + str(DB.knowledge.get(k, {}).get("name", k))
	var miss := missing_components(mid)
	if not miss.is_empty():
		var parts: Array[String] = []
		for c in miss:
			parts.append("%dx %s" % [int(miss[c]), DB.item_name(str(c))])
		return "Componentes faltando: " + ", ".join(parts)
	for t in d.get("tools", []):
		if not Game.inventory.has(str(t)):
			return "Requer ferramenta: " + DB.item_name(str(t))
	for f in d.get("requires_flags", []):
		if not Game.get_flag(str(f)):
			return str(d.get("requires_flags_text", "Algo ainda impede o funcionamento."))
	return ""


static func repair(mid: String) -> bool:
	if block_reason(mid) != "":
		return false
	var st := Game.machine_state(mid)
	st["repaired"] = true
	for f in def(mid).get("flags", []):
		Game.set_flag(str(f), true)
	var kg: Dictionary = def(mid).get("knowledge_reward", {})
	for area in kg:
		Game.knowledge.add_fragments(str(area), int(kg[area]), "restauração")
	Game.party.give_xp(int(def(mid).get("xp", 40)))
	AudioManager.play_sfx("repair")
	Events.machine_repaired.emit(mid)
	Events.toast("%s restaurado!" % str(def(mid).get("name", mid)), "quest_done")
	Events.world_state_changed.emit()
	return true
