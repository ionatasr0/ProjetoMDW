class_name Survival
extends RefCounted
## Estado de sobrevivência do personagem ativo.
## Tudo é configurável pela dificuldade (multiplicadores em data/config/difficulty.json).

var health: float = 100.0
var max_health: float = 100.0
var hunger: float = 85.0       # 100 = saciado
var thirst: float = 85.0       # 100 = hidratado
var energy: float = 90.0       # cansaço (descanso)
var stamina: float = 100.0     # fôlego de curto prazo
var max_stamina: float = 100.0
var body_temp: float = 36.8    # °C
var bleeding: int = 0          # 0..3 intensidade de sangramento
var infection: float = 0.0     # 0..100 (ferimento infeccionado -> febre)
var contamination: float = 0.0 # 0..100 (químico/radiológico)
var sick: bool = false         # doença ativa (febre)

# multiplicadores de dificuldade
var m_hunger: float = 1.0
var m_thirst: float = 1.0
var m_energy: float = 1.0
var m_temp: float = 1.0
var m_infection: float = 1.0
var m_contamination: float = 1.0

## Taxas por HORA de jogo.
const HUNGER_RATE := 2.2
const THIRST_RATE := 3.4
const ENERGY_RATE := 2.6


func set_difficulty(d: Dictionary) -> void:
	var s: Dictionary = d.get("survival", {})
	m_hunger = float(s.get("hunger", 1.0))
	m_thirst = float(s.get("thirst", 1.0))
	m_energy = float(s.get("energy", 1.0))
	m_temp = float(s.get("temperature", 1.0))
	m_infection = float(s.get("infection", 1.0))
	m_contamination = float(s.get("contamination", 1.0))


func is_dead() -> bool:
	return health <= 0.0


## Avança a simulação. hours = horas de jogo passadas. env = {"ambient_temp", "insulation", "sheltered", "contam_rate", "activity"}
## Retorna dano sofrido (para feedback).
func tick(hours: float, env: Dictionary = {}) -> float:
	if hours <= 0.0 or is_dead():
		return 0.0
	var activity := float(env.get("activity", 0.0))  # 0 parado .. 1 correndo
	var dmg := 0.0
	hunger = maxf(0.0, hunger - HUNGER_RATE * m_hunger * hours * (1.0 + activity * 0.5))
	thirst = maxf(0.0, thirst - THIRST_RATE * m_thirst * hours * (1.0 + activity * 0.6 + (0.4 if sick else 0.0)))
	energy = maxf(0.0, energy - ENERGY_RATE * m_energy * hours * (1.0 + activity * 0.4))

	# temperatura corporal tende a um alvo determinado pelo ambiente e pela roupa
	var ambient := float(env.get("ambient_temp", 26.0))
	var insulation := float(env.get("insulation", 0.0))
	var effective := ambient + insulation * 8.0 + (4.0 if env.get("sheltered", false) else 0.0)
	var target := 36.8
	if effective < 16.0:
		target = 36.8 - (16.0 - effective) * 0.12 * m_temp
	elif effective > 34.0:
		target = 36.8 + (effective - 34.0) * 0.1 * m_temp
	if sick:
		target += 1.4
	body_temp = lerpf(body_temp, target, clampf(hours * 0.8, 0.0, 1.0))

	# contaminação ambiente
	var contam_rate := float(env.get("contam_rate", 0.0))
	if contam_rate > 0.0:
		contamination = minf(100.0, contamination + contam_rate * m_contamination * hours)
	else:
		contamination = maxf(0.0, contamination - 1.5 * hours)

	# ferimentos -> infecção -> doença
	if bleeding > 0:
		dmg += bleeding * 6.0 * hours
		infection = minf(100.0, infection + bleeding * 3.0 * m_infection * hours)
	if infection > 0.0 and bleeding == 0:
		infection = maxf(0.0, infection - 0.8 * hours)
	if infection >= 60.0 and not sick:
		sick = true
		Events.toast("Você está com febre. Procure remédios.", "warn")

	# penalidades
	if hunger <= 0.0:
		dmg += 4.0 * hours
	if thirst <= 0.0:
		dmg += 7.0 * hours
	if body_temp < 35.0 or body_temp > 39.5:
		dmg += 5.0 * hours
	if contamination > 70.0:
		dmg += (contamination - 70.0) * 0.25 * hours
	if sick:
		dmg += 1.5 * hours

	# regeneração natural quando bem cuidado
	if dmg <= 0.0 and hunger > 50.0 and thirst > 50.0 and not sick and bleeding == 0:
		health = minf(max_health, health + 2.5 * hours)

	if dmg > 0.0:
		health = maxf(0.0, health - dmg)
	return dmg


func update_stamina(delta: float, draining: float, regen_allowed: bool) -> void:
	if draining > 0.0:
		stamina = maxf(0.0, stamina - draining * delta)
	elif regen_allowed:
		var regen := 22.0 * (0.45 if energy < 20.0 else 1.0) * (0.7 if hunger < 15.0 else 1.0)
		stamina = minf(max_stamina, stamina + regen * delta)


func spend_stamina(amount: float) -> bool:
	if stamina < amount * 0.5:
		return false
	stamina = maxf(0.0, stamina - amount)
	return true


func take_damage(amount: float, can_bleed: bool = true) -> void:
	health = maxf(0.0, health - amount)
	if can_bleed and amount >= 12.0 and randf() < 0.35:
		bleeding = mini(3, bleeding + 1)


func heal(amount: float) -> void:
	health = minf(max_health, health + amount)


## Aplica o efeito de uso de um item (definido em items.json -> "use").
func apply_use(use: Dictionary) -> void:
	hunger = clampf(hunger + float(use.get("hunger", 0.0)), 0.0, 100.0)
	thirst = clampf(thirst + float(use.get("thirst", 0.0)), 0.0, 100.0)
	energy = clampf(energy + float(use.get("energy", 0.0)), 0.0, 100.0)
	stamina = clampf(stamina + float(use.get("stamina", 0.0)), 0.0, max_stamina)
	contamination = clampf(contamination + float(use.get("contamination", 0.0)), 0.0, 100.0)
	infection = clampf(infection + float(use.get("infection", 0.0)), 0.0, 100.0)
	body_temp += float(use.get("temperature", 0.0))
	heal(float(use.get("health", 0.0)))
	for c in use.get("cure", []):
		match str(c):
			"bleeding":
				bleeding = 0
			"sick":
				sick = false
				infection = minf(infection, 20.0)
			"infection":
				infection = maxf(0.0, infection - 40.0)


func rest(hours: float, quality: float = 1.0) -> void:
	energy = minf(100.0, energy + 12.0 * hours * quality)
	heal(3.0 * hours * quality)
	stamina = max_stamina
	hunger = maxf(0.0, hunger - HUNGER_RATE * 0.5 * m_hunger * hours)
	thirst = maxf(0.0, thirst - THIRST_RATE * 0.5 * m_thirst * hours)


func status_labels() -> Array[String]:
	var out: Array[String] = []
	if bleeding > 0:
		out.append("Sangrando")
	if sick:
		out.append("Febre")
	elif infection > 30.0:
		out.append("Ferimento infeccionando")
	if contamination > 40.0:
		out.append("Contaminado")
	if body_temp < 35.6:
		out.append("Hipotermia")
	elif body_temp > 38.6:
		out.append("Hipertermia")
	if hunger < 15.0:
		out.append("Faminto")
	if thirst < 15.0:
		out.append("Desidratado")
	if energy < 15.0:
		out.append("Exausto")
	return out


func to_dict() -> Dictionary:
	return {
		"health": health, "max_health": max_health, "hunger": hunger, "thirst": thirst,
		"energy": energy, "stamina": stamina, "body_temp": body_temp, "bleeding": bleeding,
		"infection": infection, "contamination": contamination, "sick": sick,
	}


func from_dict(d: Dictionary) -> void:
	health = float(d.get("health", 100.0))
	max_health = float(d.get("max_health", 100.0))
	hunger = float(d.get("hunger", 85.0))
	thirst = float(d.get("thirst", 85.0))
	energy = float(d.get("energy", 90.0))
	stamina = float(d.get("stamina", 100.0))
	body_temp = float(d.get("body_temp", 36.8))
	bleeding = int(d.get("bleeding", 0))
	infection = float(d.get("infection", 0.0))
	contamination = float(d.get("contamination", 0.0))
	sick = bool(d.get("sick", false))
