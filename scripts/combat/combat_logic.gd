class_name CombatLogic
extends RefCounted
## Regras de combate (LAB 04) sem cena: arma em uso, dano (ponto fraco, dificuldade), dano no jogador e drops.
## Tudo vem dos dados: items.json ("weapon") e characters/enemies.json.

const PUNHO := {"id": "", "name": "Punhos", "type": "melee", "class": "leve", "damage": 6.0, "range": 1.25, "speed": 0.45, "stamina": 5.0, "knockback": 0.6}
const BACKSTAB := 2.0      ## ponto fraco "back" atingido por trás
const HEADSHOT := 1.6      ## ponto fraco "head" (acerto crítico à distância)
const ELECTRIC := 2.5      ## ponto fraco "electric" contra bastão de choque


## Arma corpo a corpo em uso: a equipada; senão o pé de cabra da mochila (improvisado); senão os punhos.
## Classes de arma corpo a corpo (identidade além do dano):
## leve — rápida, gasta pouco fôlego, acerta 1 alvo, arco estreito; média — equilibrada, até 2 alvos;
## pesada — lenta, gasta mais, arco largo, empurra longe e acerta até 3 alvos.
const CLASSES := {
	"leve": {"speed": 0.8, "stamina": 0.75, "targets": 1, "arc": 55.0, "knock": 0.8},
	"medio": {"speed": 1.0, "stamina": 1.0, "targets": 2, "arc": 75.0, "knock": 1.0},
	"pesado": {"speed": 1.3, "stamina": 1.4, "targets": 3, "arc": 100.0, "knock": 1.6},
}


static var _tuning: Dictionary = {}

## Ajustes do combate (data/config/combat.json): fila de toque, esquiva perfeita, postura, chute, adrenalina…
static func tuning() -> Dictionary:
	if _tuning.is_empty():
		var f := FileAccess.open("res://data/config/combat.json", FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_tuning = d
	return _tuning


static func tune(key: String, default: float) -> float:
	return float(tuning().get(key, default))


static func tune_in(group: String, key: String, default: float) -> float:
	var g: Dictionary = tuning().get(group, {})
	return float(g.get(key, default))


static func weapon_class(w: Dictionary) -> Dictionary:
	return CLASSES.get(str(w.get("class", "medio")), CLASSES["medio"])


static func melee_weapon() -> Dictionary:
	var e: Dictionary = Game.equipment.get("melee", {})
	if not e.is_empty():
		var w: Dictionary = DB.item(str(e["id"])).get("weapon", {}).duplicate()
		w["id"] = str(e["id"])
		w["name"] = DB.item_name(str(e["id"]))
		return w
	if Game.inventory.has("pe_de_cabra"):
		var pc: Dictionary = DB.item("pe_de_cabra").get("weapon", {}).duplicate()
		if not pc.is_empty():
			pc["id"] = "pe_de_cabra"
			pc["name"] = DB.item_name("pe_de_cabra")
			pc["improvised"] = true
			return pc
	return PUNHO.duplicate()


## Arma de longe equipada com munição na mochila ({} se não houver).
static func ranged_weapon() -> Dictionary:
	var e: Dictionary = Game.equipment.get("ranged", {})
	if e.is_empty():
		return {}
	var w: Dictionary = DB.item(str(e["id"])).get("weapon", {}).duplicate()
	if w.is_empty() or not Game.inventory.has(str(w.get("ammo", ""))):
		return {}
	w["id"] = str(e["id"])
	w["name"] = DB.item_name(str(e["id"]))
	return w


## Dano no inimigo. from_behind: o golpe veio pelas costas; crit: acerto crítico (tiro na cabeça).
static func damage_to_enemy(weapon: Dictionary, enemy: Dictionary, from_behind: bool, crit: bool) -> float:
	var d := float(weapon.get("damage", 6.0))
	var weak := str(enemy.get("weak", ""))
	if weak == "back" and from_behind:
		d *= BACKSTAB
	elif weak == "head" and crit:
		d *= HEADSHOT
	elif weak == "electric" and str(weapon.get("id", "")) == "bastao_choque":
		d *= ELECTRIC
	var key := "melee" if str(weapon.get("type", "melee")) == "melee" else "ranged"
	d *= float(Game.party.stats().get(key + "_damage", 1.0)) if Game.party else 1.0
	return d / maxf(0.25, float(Game.difficulty.get("enemy_health", 1.0)))


static func damage_to_player(enemy: Dictionary) -> float:
	var d := float(enemy.get("damage", 10.0)) * float(Game.difficulty.get("enemy_damage", 1.0))
	var outfit: Dictionary = Game.equipment.get("outfit", {})
	if not outfit.is_empty():
		d *= 1.0 - clampf(float(DB.item(str(outfit["id"])).get("armor", 0.0)), 0.0, 0.6)
	return d


## Drops: {"item": [min, max, chance]} → quantidades sorteadas (loot da dificuldade multiplica a chance).
static func roll_drops(enemy: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	var loot := float(Game.difficulty.get("loot", 1.0))
	var drops: Dictionary = enemy.get("drops", {})
	for it: String in drops:
		var r: Array = drops[it]
		if rng.randf() <= float(r[2]) * loot:
			var q := rng.randi_range(int(r[0]), int(r[1]))
			if q > 0:
				out[it] = q
	return out


## Gasta durabilidade da arma equipada; true se quebrou.
static func wear_weapon(slot: String, amount: float = 1.0) -> bool:
	var e: Dictionary = Game.equipment.get(slot, {})
	if e.is_empty():
		return false
	e["dur"] = maxf(0.0, float(e.get("dur", 1.0)) - amount)
	if float(e["dur"]) <= 0.0:
		Events.toast("%s quebrou! Conserte na oficina." % DB.item_name(str(e["id"])), "warn")
		Game.equipment[slot] = {}
		return true
	return false
