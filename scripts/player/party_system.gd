class_name PartySystem
extends RefCounted
## Grupo jogável: progressão individual (nível, XP, atributos), roupas e personagem ativo.

var members: Dictionary = {}  # char_id -> {"unlocked", "level", "xp", "points", "attrs", "outfit", "ability_cd"}
var active_id: String = "caio"

const ATTRS := ["vigor", "forca", "destreza", "intelecto"]
const ATTR_NAMES := {"vigor": "Vigor", "forca": "Força", "destreza": "Destreza", "intelecto": "Intelecto"}


func init_defaults() -> void:
	members.clear()
	for cid in DB.characters:
		var c: Dictionary = DB.characters[cid]
		members[cid] = {
			"unlocked": bool(c.get("start_unlocked", false)),
			"level": 1, "xp": 0, "points": 0,
			"attrs": {"vigor": 0, "forca": 0, "destreza": 0, "intelecto": 0},
			"outfit": 0,
		}
	active_id = "caio"


func is_unlocked(cid: String) -> bool:
	return members.has(cid) and bool(members[cid]["unlocked"])


func unlock(cid: String) -> void:
	if members.has(cid) and not members[cid]["unlocked"]:
		members[cid]["unlocked"] = true
		Events.party_changed.emit()
		Events.toast("%s entrou para o grupo!" % DB.characters.get(cid, {}).get("name", cid), "quest_done")


func unlocked_ids() -> Array[String]:
	var out: Array[String] = []
	for cid in members:
		if members[cid]["unlocked"]:
			out.append(cid)
	return out


func set_active(cid: String) -> bool:
	if not is_unlocked(cid) or DB.characters.get(cid, {}).get("kind", "human") != "human":
		return false
	active_id = cid
	Events.party_changed.emit()
	return true


func active_def() -> Dictionary:
	return DB.characters.get(active_id, {})


static func xp_for_level(level: int) -> int:
	return 100 + (level - 1) * 75


## XP vai para o personagem ativo e metade para os demais desbloqueados (aprendizado compartilhado).
func give_xp(amount: int, cid: String = "") -> void:
	if cid == "":
		cid = active_id
	for id in members:
		if not members[id]["unlocked"]:
			continue
		var gain: int = amount if id == cid else int(amount / 2.0)
		_add_xp(id, gain)


func _add_xp(cid: String, amount: int) -> void:
	var m: Dictionary = members[cid]
	m["xp"] = int(m["xp"]) + amount
	while int(m["xp"]) >= xp_for_level(int(m["level"])):
		m["xp"] = int(m["xp"]) - xp_for_level(int(m["level"]))
		m["level"] = int(m["level"]) + 1
		m["points"] = int(m["points"]) + 2
		Events.character_level_up.emit(cid, int(m["level"]))
		Events.toast("%s alcançou o nível %d!" % [DB.characters.get(cid, {}).get("name", cid), m["level"]], "level")


func spend_point(cid: String, attr: String) -> bool:
	if not members.has(cid) or attr not in ATTRS:
		return false
	var m: Dictionary = members[cid]
	if int(m["points"]) <= 0:
		return false
	m["points"] = int(m["points"]) - 1
	m["attrs"][attr] = int(m["attrs"][attr]) + 1
	Events.party_changed.emit()
	return true


## Estatísticas efetivas = base do personagem + atributos.
func stats(cid: String = "") -> Dictionary:
	if cid == "":
		cid = active_id
	var base: Dictionary = DB.characters.get(cid, {}).get("stats", {}).duplicate()
	var a: Dictionary = members.get(cid, {}).get("attrs", {})
	var lvl := int(members.get(cid, {}).get("level", 1))
	base["max_health"] = float(base.get("max_health", 100)) + int(a.get("vigor", 0)) * 8 + (lvl - 1) * 3
	base["max_stamina"] = float(base.get("max_stamina", 100)) + int(a.get("vigor", 0)) * 5
	base["melee"] = float(base.get("melee", 1.0)) * (1.0 + int(a.get("forca", 0)) * 0.08)
	base["carry"] = float(base.get("carry", 35.0)) + int(a.get("forca", 0)) * 3.0
	base["ranged"] = float(base.get("ranged", 1.0)) * (1.0 + int(a.get("destreza", 0)) * 0.07)
	base["speed"] = float(base.get("speed", 4.2)) * (1.0 + int(a.get("destreza", 0)) * 0.015)
	base["craft_speed"] = float(base.get("craft_speed", 1.0)) * (1.0 + int(a.get("intelecto", 0)) * 0.08)
	base["repair"] = float(base.get("repair", 1.0)) * (1.0 + int(a.get("intelecto", 0)) * 0.06)
	base["study_bonus"] = int(a.get("intelecto", 0)) / 3
	return base


func outfit(cid: String) -> int:
	return int(members.get(cid, {}).get("outfit", 0))


func set_outfit(cid: String, idx: int) -> void:
	if members.has(cid):
		members[cid]["outfit"] = idx
		Events.party_changed.emit()


func to_dict() -> Dictionary:
	return {"members": members.duplicate(true), "active": active_id}


func from_dict(d: Dictionary) -> void:
	init_defaults()
	var m: Dictionary = d.get("members", {})
	for cid in m:
		if members.has(cid):
			for k in m[cid]:
				members[cid][k] = m[cid][k]
	active_id = str(d.get("active", "caio"))
	if not is_unlocked(active_id):
		active_id = "caio"
