class_name PlayerCombat
extends Node
## Combate do jogador — Combat Experience 2.0:
## - Golpe em 3 tempos (preparação → janela de acerto → recuperação): só acerta quem estiver em contato válido
##   DURANTE a janela (alcance da arma, arco à frente, nada entre o Caio e o alvo — paredes bloqueiam).
## - Golpe leve encadeia combo de 3 (o 3º é mais forte); golpe pesado: preparação longa, mais dano, derruba.
## - Pequeno avanço do corpo no golpe; esquiva direcional com invulnerabilidade; bloqueio com aparo perfeito.
## - Impacto: tremor de câmera, vibração (opcional), números de dano (opcional), reação do inimigo.
## - Distância: mira assistida (opcional) e tiro bloqueado por paredes.

signal attacked(weapon: Dictionary, hits: int)

const MELEE_ARC := 75.0          ## graus para cada lado
const AIM_RANGE_MELEE := 3.2     ## vira sozinho para o inimigo mais perto
const DODGE_STAMINA := 18.0
const IFRAMES := 0.35
const COMBO_WINDOW := 0.55        ## tempo depois da recuperação para encadear o próximo golpe leve
const BLOCK_REDUCTION := 0.75     ## dano bloqueado de frente
const BLOCK_ARC := 70.0
const PARRY_WINDOW := 0.25        ## bloqueio feito na hora certa: aparo (inimigo atordoado)
const BLOCK_STAMINA := 10.0

var player: PlayerController
var hud: GameHUD
var respawn_point: Callable = Callable()   ## () -> Vector3
var invulnerable_t: float = 0.0
var cooldown_t: float = 0.0
var deaths: int = 0
var _hand: BoneAttachment3D
var _hand_mesh: MeshInstance3D
var _hand_item: String = "-"
var _hand_t: float = 0.0
var rng := RandomNumberGenerator.new()
var combo_step: int = 0
var blocking: bool = false
var swing: Dictionary = {}          ## golpe em andamento: w, heavy, t, hit_at, end, step, resolved
var _combo_t: float = 0.0
var _block_t: float = 0.0
var last_hits: int = 0
var _hitstop_until: int = 0
## --- estudo dos RPGs (docs/estudo_combate_rpg.md) ---
signal chain_changed(n: int)
signal fury_changed(v: float, active: bool)
signal special_event(kind: String)       ## "esquiva_perfeita", "contra", "investida", "quebra", "misericordia", "chute", "adrenalina"
var _buffer: Dictionary = {}             ## toque guardado durante o golpe: {heavy, t}
var _dodge_age: float = 99.0             ## tempo desde a última esquiva
var counter_t: float = 0.0               ## > 0: próximo golpe é contra-ataque (esquiva perfeita)
var chain: int = 0                       ## sequência (FreeFlow): acertos seguidos sem apanhar
var _chain_t: float = 0.0
var kick_cd: float = 0.0
var fury: float = 0.0                    ## energia da ADRENALINA (0–100)
var fury_t: float = 0.0                  ## > 0: adrenalina ativa
var _slowmo_until: int = 0
var focus_target: Enemy = null      ## alvo marcado (anel no chão + barra de vida): quem o próximo golpe/tiro pega
var _ring: MeshInstance3D
var _focus_t: float = 0.0
const FOCUS_RANGE := 7.0


func setup(p_player: PlayerController, p_hud: GameHUD) -> void:
	player = p_player
	hud = p_hud
	player.combat = self
	var sk := player.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk:
		_hand = BoneAttachment3D.new()
		_hand.bone_name = "forearm_R"
		sk.add_child(_hand)
		_hand_mesh = MeshInstance3D.new()
		_hand.add_child(_hand_mesh)


func enemies() -> Array:
	return get_tree().get_nodes_in_group(Enemy.GROUP)


## Inimigo vivo mais perto dentro de `max_range`, de preferência à frente.
func nearest_enemy(max_range: float, need_sight: bool = false) -> Enemy:
	var best: Enemy = null
	var best_score := INF
	var p := player.global_position
	for n: Node in enemies():
		var e := n as Enemy
		if e == null or e.is_dead() or absf(e.global_position.y - p.y) > 6.0:
			continue
		var d := Vector2(e.global_position.x - p.x, e.global_position.z - p.z).length()
		if d > max_range:
			continue
		if need_sight and not _clear(p, e.global_position):
			continue
		var ang := player.facing().angle_to(Vector3(e.global_position.x - p.x, 0, e.global_position.z - p.z).normalized())
		var score := d + ang * 1.5
		if score < best_score:
			best_score = score
			best = e
	return best


func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 1.3, 0), b + Vector3(0, 1.0, 0))
	q.collision_mask = 1
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _face(p: Vector3) -> void:
	var d := p - player.global_position
	if player.model and Vector2(d.x, d.z).length() > 0.05:
		player.model.rotation.y = atan2(d.x, d.z)


# ------------------------------------------------------------------ ataque

## Usa a arma de longe se houver munição e o alvo estiver além do alcance corpo a corpo; senão golpeia.
## Retorna -1 se não deu para atacar; no corpo a corpo, 0 = golpe iniciado (o acerto vem na janela).
func attack(heavy: bool = false) -> int:
	if Game.is_dead() or blocking:
		return -1
	if not swing.is_empty() or cooldown_t > 0.0:
		# fila de toque (Elden Ring): o toque durante o golpe sai assim que ele terminar
		_buffer = {"heavy": heavy, "t": CombatLogic.tune("input_buffer", 0.3)}
		return -1
	var rw := CombatLogic.ranged_weapon()
	var near := nearest_enemy(AIM_RANGE_MELEE)
	if not rw.is_empty() and near == null and not heavy:
		var far := nearest_enemy(float(rw.get("range", 15.0)), true) if bool(Settings.get_value("aim_assist")) else null
		return _shoot(rw, far)
	return _start_melee(CombatLogic.melee_weapon(), near, heavy)


func _start_melee(w: Dictionary, aim: Enemy, heavy: bool) -> int:
	var wc := CombatLogic.weapon_class(w)
	var cost := float(w.get("stamina", 6.0)) * (2.0 if heavy else 1.0) * float(wc["stamina"])
	if fury_t > 0.0:
		cost = 0.0
	if not Game.survival.spend_stamina(cost):
		Events.toast("Sem fôlego!", "warn")
		return -1
	var spd := float(w.get("speed", 0.45)) * float(wc["speed"])
	if fury_t > 0.0:
		spd /= CombatLogic.tune_in("fury", "speed", 1.35)
	var dash_atk := not heavy and _dodge_age <= CombatLogic.tune("dash_attack_window", 0.4)
	if heavy:
		combo_step = 0
	elif _combo_t > 0.0:
		combo_step = (combo_step % 3) + 1
	else:
		combo_step = 1
	var windup := spd * (0.75 if heavy else 0.32)
	var total := spd * (1.9 if heavy else 1.0) + (0.12 if combo_step == 3 else 0.0)
	var counter := counter_t > 0.0
	if counter or dash_atk:
		windup = minf(windup, 0.12)       # contra-ataque e investida saem rápido
	swing = {"w": w, "heavy": heavy, "t": 0.0, "hit_at": windup, "end": total, "step": combo_step, "resolved": false,
		"counter": counter, "dash": dash_atk}
	if counter:
		counter_t = 0.0
		special_event.emit("contra")
	if dash_atk:
		_dodge_age = 99.0
		special_event.emit("investida")
	# golpe de misericórdia: alvo quebrado na frente — vira para ele
	if aim == null:
		for n: Node in enemies():
			var eb := n as Enemy
			if eb and eb.is_broken() and eb.global_position.distance_to(player.global_position) <= AIM_RANGE_MELEE + 0.5:
				aim = eb
				break
	cooldown_t = total
	if aim:
		_face(aim.global_position)
	if player and player.has_method("play_action"):
		player.call("play_action", "Golpe" if str(w.get("id", "")) != "" else "Soco", total, (1.0 if heavy else 1.6) / maxf(spd / 0.45, 0.6))
	_swing_anim(windup, heavy, dash_atk)
	Events.player_attacked.emit(str(w.get("id", "")))
	return 0


## Avança o golpe até o fim (usado pelos testes e quando o jogo pausa no meio).
func finish_swing() -> int:
	if swing.is_empty():
		return 0
	_tick_swing(float(swing["end"]) + 0.01)
	return last_hits


func _tick_swing(delta: float) -> void:
	if swing.is_empty():
		return
	var t0 := float(swing["t"])
	swing["t"] = t0 + delta
	if not bool(swing["resolved"]) and float(swing["t"]) >= float(swing["hit_at"]):
		swing["resolved"] = true
		last_hits = _resolve_melee(swing)
	if float(swing["t"]) >= float(swing["end"]):
		_combo_t = COMBO_WINDOW if not bool(swing["heavy"]) else 0.0
		swing = {}


## Janela de acerto: contato válido agora (alcance da arma + arco + linha livre — parede bloqueia).
func _resolve_melee(sw: Dictionary) -> int:
	var w: Dictionary = sw["w"]
	var heavy: bool = sw["heavy"]
	var step: int = sw["step"]
	CaixaPreta.marca("golpe acertando (pesado=%s passo=%d arma=%s)" % [heavy, step, w.get("id", "")])
	AudioManager.play_sfx("hit")
	Events.noise.emit(player.global_position, 9.0 if heavy else 7.0)
	var hits := 0
	var p := player.global_position
	var fwd := player.facing()
	var reach := float(w.get("range", 1.3)) + 0.45
	var mult := 1.8 if heavy else (1.4 if step == 3 else 1.0)
	var is_counter := bool(sw.get("counter", false))
	var is_dash := bool(sw.get("dash", false))
	if is_counter:
		mult *= CombatLogic.tune("counter_mult", 2.0)
	if is_dash:
		mult *= CombatLogic.tune("dash_attack_mult", 1.5)
		reach += 0.6
	mult *= chain_bonus()
	if fury_t > 0.0:
		mult *= CombatLogic.tune_in("fury", "damage", 1.5)
	var pmult := CombatLogic.tune_in("posture", "heavy", 2.4) if heavy else (CombatLogic.tune_in("posture", "combo3", 1.6) if step == 3 else CombatLogic.tune_in("posture", "light", 1.0))
	if is_counter:
		pmult = CombatLogic.tune_in("posture", "counter", 3.0)
	if fury_t > 0.0:
		pmult *= CombatLogic.tune_in("fury", "posture", 2.0)
	var wc := CombatLogic.weapon_class(w)
	var kb := float(w.get("knockback", 1.0)) * (2.2 if heavy else (1.6 if step == 3 else 1.0)) * float(wc["knock"])
	var arc := float(wc["arc"]) + (20.0 if heavy else 0.0)
	var max_targets := int(wc["targets"]) + (1 if heavy else 0)
	# mais perto primeiro: a arma para no número de alvos da classe
	var cands: Array = []
	for n: Node in enemies():
		var e0 := n as Enemy
		if e0 and not e0.is_dead():
			cands.append(e0)
	cands.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.global_position.distance_squared_to(p) < b.global_position.distance_squared_to(p))
	for n: Node in cands:
		if hits >= max_targets:
			break
		var e := n as Enemy
		if e == null or e.is_dead():
			continue
		var to := e.global_position - p
		to.y = 0.0
		if to.length() > reach or absf(e.global_position.y - p.y) > 2.5:
			continue
		if to.length() > 0.4 and rad_to_deg(fwd.angle_to(to.normalized())) > arc:
			continue
		if not _clear(p, e.global_position):
			continue   # parede/objeto no meio: o golpe não atravessa
		var behind := e._forward().dot(to.normalized()) > 0.3
		var dmg := CombatLogic.damage_to_enemy(w, e.def, behind, false) * mult
		var execute := e.is_broken()
		if execute:   # golpe de misericórdia (postura quebrada)
			dmg *= CombatLogic.tune_in("posture", "execute_mult", 3.0)
			special_event.emit("misericordia")
		CaixaPreta.marca("  dano %.0f em %s (vida %.0f)" % [dmg, e.type_id, e.hp])
		e.take_hit(dmg, p, kb, dmg * pmult)
		if heavy or step == 3 or is_counter:
			e.stagger(0.6 if heavy or is_counter else 0.35)
		_impact_fx(e.global_position, dmg, heavy or is_counter or execute)
		if execute or is_counter:
			_slowmo(0.25)
		hits += 1
	if hits > 0 and str(w.get("id", "")) != "" and not bool(w.get("improvised", false)):
		CombatLogic.wear_weapon("melee", 1.5 if heavy else 1.0)
	if hits > 0:
		_on_landed(hits)
	attacked.emit(w, hits)
	CaixaPreta.marca("golpe terminou (%d acertos)" % hits)
	return hits


# ------------------------------------------------------------------ sequência, adrenalina, chute

## Bônus da sequência (FreeFlow): +4% por acerto seguido, até +40%.
func chain_bonus() -> float:
	return 1.0 + minf(chain * CombatLogic.tune("chain_bonus", 0.04), CombatLogic.tune("chain_max_bonus", 0.4))


func _on_landed(hits: int) -> void:
	chain += hits
	_chain_t = CombatLogic.tune("chain_window", 2.5)
	chain_changed.emit(chain)
	add_fury(CombatLogic.tune_in("fury", "per_hit", 6.0) * hits)


func _break_chain() -> void:
	if chain != 0:
		chain = 0
		chain_changed.emit(0)


func add_fury(v: float) -> void:
	if fury_t > 0.0:
		return
	fury = clampf(fury + v, 0.0, 100.0)
	fury_changed.emit(fury, false)


func fury_ready() -> bool:
	return fury >= 100.0 and fury_t <= 0.0


## ADRENALINA (supremo, estilo Genshin/Diablo): onda que empurra e atordoa em volta + 8 s mais forte.
func activate_fury() -> bool:
	if not fury_ready() or Game.is_dead():
		return false
	fury = 0.0
	fury_t = CombatLogic.tune_in("fury", "duration", 8.0)
	var p := player.global_position
	var rad := CombatLogic.tune_in("fury", "wave_radius", 4.2)
	for n: Node in enemies():
		var e := n as Enemy
		if e and not e.is_dead() and e.global_position.distance_to(p) <= rad:
			e.take_hit(8.0, p, CombatLogic.tune_in("fury", "wave_knock", 3.0), e.max_posture * 0.35)
			e.stagger(1.0)
	invulnerable_t = maxf(invulnerable_t, 0.6)
	_slowmo(0.3)
	if player.camera and player.camera.has_method("shake"):
		player.camera.call("shake", 0.3)
	if player.has_method("play_action"):
		player.call("play_action", "Soco", 0.5, 0.8)
	_set_glow(true)
	AudioManager.play_sfx("hit")
	special_event.emit("adrenalina")
	fury_changed.emit(0.0, true)
	return true


func _set_glow(on: bool) -> void:
	if player.model == null:
		return
	for mi: Node in player.model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for si in m3.mesh.get_surface_count():
			var m := m3.get_surface_override_material(si)
			if m is ShaderMaterial and (m as ShaderMaterial).shader == Stylize.SHADER:
				(m as ShaderMaterial).set_shader_parameter("emission_color", Vector3(0.45, 0.16, 0.02) if on else Vector3.ZERO)


## CHUTE (habilidade com recarga — Arkham/Hades/Diablo): cone curto, empurra longe, enche postura,
## interrompe quem está preparando golpe.
func kick() -> int:
	if Game.is_dead() or kick_cd > 0.0 or blocking:
		return -1
	if not Game.survival.spend_stamina(0.0 if fury_t > 0.0 else CombatLogic.tune_in("kick", "stamina", 12.0)):
		Events.toast("Sem fôlego!", "warn")
		return -1
	swing = {}
	_buffer = {}
	kick_cd = CombatLogic.tune_in("kick", "cooldown", 6.0)
	cooldown_t = 0.45
	var near := nearest_enemy(AIM_RANGE_MELEE)
	if near:
		_face(near.global_position)
	if player.has_method("play_action"):
		player.call("play_action", "Chute", 0.55, 1.4)
	var p := player.global_position
	var fwd := player.facing()
	var rng_k := CombatLogic.tune_in("kick", "range", 2.7)
	var arc := CombatLogic.tune_in("kick", "arc", 60.0)
	var w := CombatLogic.melee_weapon()
	var hits := 0
	for n: Node in enemies():
		var e := n as Enemy
		if e == null or e.is_dead():
			continue
		var to := e.global_position - p
		to.y = 0.0
		if to.length() > rng_k or (to.length() > 0.4 and rad_to_deg(fwd.angle_to(to.normalized())) > arc) or not _clear(p, e.global_position):
			continue
		var dmg := float(CombatLogic.PUNHO["damage"]) * CombatLogic.tune_in("kick", "damage", 0.6) * chain_bonus()
		e.take_hit(dmg, p, CombatLogic.tune_in("kick", "knockback", 3.2), e.max_posture * CombatLogic.tune_in("kick", "posture", 0.4))
		e.stagger(CombatLogic.tune_in("kick", "stagger", 0.9))
		e.telegraphing = false
		_impact_fx(e.global_position, dmg, true)
		hits += 1
	player.dash(fwd, 2.0, 0.06, false)
	Events.noise.emit(p, 7.0)
	AudioManager.play_sfx("hit")
	special_event.emit("chute")
	if hits > 0:
		_on_landed(hits)
	attacked.emit(w, hits)
	return hits


## Câmera lenta curta (tempo real), para esquiva perfeita/contra-ataque/quebra.
func _slowmo(t: float) -> void:
	if not is_inside_tree():
		return
	Engine.time_scale = 0.3
	_slowmo_until = Time.get_ticks_msec() + int(t * 1000.0)
	_hitstop_until = 0


## Aviso do golpe inimigo (Enemy._attack): esquivou há pouco e o golpe vinha → ESQUIVA PERFEITA.
func attack_incoming(from: Node3D, in_reach: bool) -> void:
	if not in_reach or Game.is_dead():
		return
	if _dodge_age <= CombatLogic.tune("perfect_dodge", 0.25):
		_dodge_age = 99.0
		invulnerable_t = maxf(invulnerable_t, 0.3)
		counter_t = CombatLogic.tune("counter_window", 1.4)
		add_fury(CombatLogic.tune_in("fury", "perfect", 20.0))
		_slowmo(CombatLogic.tune("perfect_slowmo", 0.45))
		if from is Enemy:
			(from as Enemy).stagger(0.5)
		special_event.emit("esquiva_perfeita")


func _shoot(w: Dictionary, e: Enemy) -> int:
	cooldown_t = float(w.get("speed", 0.5)) + 0.15
	Game.inventory.remove(str(w.get("ammo", "")), 1)
	var p := player.global_position
	var aim_to := e.global_position if e else p + player.facing() * float(w.get("range", 15.0))
	_face(aim_to)
	AudioManager.play_sfx("shot" if float(w.get("noise", 0.5)) >= 0.8 else "hit")
	Events.noise.emit(p, 4.0 + 20.0 * float(w.get("noise", 0.5)))
	Events.player_attacked.emit(str(w.get("id", "")))
	if player and player.has_method("play_action"):
		player.call("play_action", "Soco", 0.25, 2.0)
	if e == null:
		attacked.emit(w, 0)
		return 0
	if not _clear(p, e.global_position):
		attacked.emit(w, 0)   # o tiro bate na parede
		return 0
	var d := p.distance_to(e.global_position)
	var acc := clampf(1.0 - d / (float(w.get("range", 15.0)) * 1.6), 0.35, 0.95)
	var hit := rng.randf() < acc
	if hit:
		var crit := rng.randf() < 0.2
		var dmg := CombatLogic.damage_to_enemy(w, e.def, false, crit)
		e.take_hit(dmg, p, 0.6)
		_impact_fx(e.global_position, dmg, crit)
	CombatLogic.wear_weapon("ranged", 0.5)
	attacked.emit(w, 1 if hit else 0)
	return 1 if hit else 0


## Avanço do corpo no golpe (o pesado recua antes de avançar) e giro da arma na mão.
func _swing_anim(windup: float, heavy: bool, dash_atk: bool = false) -> void:
	if player.model == null:
		return
	var fwd := player.facing()
	var tw := create_tween()
	if heavy:
		tw.tween_property(player.model, "position", -fwd * 0.12, windup * 0.8)
	else:
		tw.tween_interval(windup * 0.5)
	tw.tween_property(player.model, "position", fwd * (0.4 if heavy else 0.22), 0.08)
	tw.tween_property(player.model, "position", Vector3.ZERO, 0.18)
	player.dash(fwd, 7.5 if dash_atk else (3.5 if heavy else 2.2), 0.16 if dash_atk else 0.08, false)


## Sensação de impacto: tremor curto da câmera, vibração (opcional), número de dano (opcional), faíscas leves.
func _impact_fx(at: Vector3, dmg: float, strong: bool) -> void:
	if not CaixaPreta.modo_seguro:
		_hit_stop(0.07 if strong else 0.04)
	if player.camera and player.camera.has_method("shake"):
		player.camera.call("shake", 0.18 if strong else 0.08)
	if bool(Settings.get_value("vibration")) and not CaixaPreta.modo_seguro and not OS.has_feature("mobile"):   # desligada no celular até achar o crash do A14
		CaixaPreta.marca("  vibrar")
		Input.vibrate_handheld(60 if strong else 30)
	if bool(Settings.get_value("damage_numbers")) and not CaixaPreta.modo_seguro:
		CaixaPreta.marca("  número de dano")
		DamageNumber.spawn(get_tree().current_scene if get_tree().current_scene else player.get_parent(), at + Vector3(0, 2.0, 0), dmg, strong)


## Congela o jogo por uma fração de segundo no impacto (dá peso ao golpe); usa tempo real.
func _hit_stop(t: float) -> void:
	if not is_inside_tree() or Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.05
	_hitstop_until = Time.get_ticks_msec() + int(t * 1000.0)


# ------------------------------------------------------------------ bloqueio

func set_block(on: bool) -> void:
	if on == blocking:
		return
	if on and (Game.is_dead() or not swing.is_empty()):
		return
	blocking = on
	_block_t = 0.0
	if player:
		player.speed_mult = 0.4 if on else 1.0


# ------------------------------------------------------------------ esquiva e dano

func dodge() -> bool:
	if Game.is_dead() or not Game.survival.spend_stamina(DODGE_STAMINA):
		return false
	var iv := player.input_vector()
	var dir := Vector3(iv.x, 0, iv.y)
	if player.camera:
		dir = dir.rotated(Vector3.UP, player.camera.global_rotation.y)
	if not swing.is_empty():   # cancelamento (God of War): a esquiva corta o golpe, antes ou depois do acerto
		swing = {}
		cooldown_t = 0.0
		_buffer = {}
	player.dash(dir)
	invulnerable_t = IFRAMES
	_dodge_age = 0.0
	return true


func on_hit(amount: float, from: Node3D) -> void:
	if invulnerable_t > 0.0 or Game.is_dead():
		return
	CaixaPreta.marca("Caio apanha %.0f" % amount)
	if blocking and from:
		var to := from.global_position - player.global_position
		to.y = 0.0
		if to.length() < 0.05 or rad_to_deg(player.facing().angle_to(to.normalized())) <= BLOCK_ARC:
			if _block_t <= PARRY_WINDOW and from is Enemy:
				var fe := from as Enemy
				fe.stagger(1.2)                      # aparo perfeito: nada de dano, inimigo atordoado
				fe.add_posture(fe.max_posture * CombatLogic.tune_in("posture", "parry", 0.5))   # Sekiro: aparo pesa na postura
				add_fury(CombatLogic.tune_in("fury", "perfect", 20.0))
				counter_t = CombatLogic.tune("counter_window", 1.4)
				AudioManager.play_sfx("hit")
				Events.toast("Aparo perfeito!", "info")
				return
			if Game.survival.spend_stamina(BLOCK_STAMINA):
				amount *= 1.0 - BLOCK_REDUCTION
				AudioManager.play_sfx("hit")
			else:
				set_block(false)                     # sem fôlego: guarda quebrada
	if fury_t > 0.0:
		amount *= CombatLogic.tune_in("fury", "taken", 0.7)
	if not blocking:
		_break_chain()
	add_fury(CombatLogic.tune_in("fury", "hurt", 3.0))
	Game.survival.take_damage(amount)
	if player and player.has_method("play_action") and amount > 3.0 and not blocking and swing.is_empty():
		player.call("play_action", "Dano", 0.3, 1.6)
	if player.camera and player.camera.has_method("shake"):
		player.camera.call("shake", 0.12)
	Events.player_damaged.emit(amount)
	if hud:
		hud.flash_damage()
	if from:
		var away := player.global_position - from.global_position
		player.dash(away, 4.0, 0.12, false)
	if Game.is_dead():
		_on_death()


## Morte: volta ao abrigo com parte da vida; a dificuldade decide o que fica para trás.
func _exit_tree() -> void:
	if _hitstop_until > 0 or _slowmo_until > 0:
		Engine.time_scale = 1.0


## O que as missões ativas pedem (e as ferramentas do Mercado) nunca se perde: esses itens não voltam para o mapa.
func _mission_items() -> Dictionary:
	var keep := {}
	for pid: String in MissaoMercado.PICKUPS:
		keep[str(MissaoMercado.PICKUPS[pid]["item"])] = true
	for qid: String in Game.quests.active:
		for o: Dictionary in Game.quests.def(qid).get("objectives", []):
			if str(o.get("type", "")) in ["collect", "deliver"]:
				keep[str(o.get("target", ""))] = true
	return keep


func _on_death() -> void:
	deaths += 1
	CaixaPreta.marca("Caio caiu")
	Events.player_died.emit()
	var pen := str(Game.difficulty.get("death_penalty", "drop_some"))
	if pen != "none":
		# tira o espaço da lista: deixar um {} vazio quebrava a mochila inteira (peso, contagem, coleta, tela)
		var keep := _mission_items()
		var left: Array = []
		for i in Game.inventory.slots.size():
			var sl: Dictionary = Game.inventory.slots[i]
			if keep.has(str(sl.get("id", ""))) or not (pen == "drop_all" or i % 2 == 1):
				left.append(sl)
		Game.inventory.slots = left
		Game.inventory.changed.emit()
	Game.survival.health = Game.survival.max_health * 0.5
	Game.advance_minutes(120.0)
	var to: Vector3 = respawn_point.call() if respawn_point.is_valid() else player.global_position
	player.global_position = to
	var cam := player.get_viewport().get_camera_3d() as CameraRig
	if cam:
		cam.snap()
	invulnerable_t = 3.0
	Events.toast("Você apagou… e acordou no abrigo." + (" Parte da mochila ficou para trás." if pen != "none" else ""), "warn")


func _process(delta: float) -> void:
	if _hitstop_until > 0 and Time.get_ticks_msec() >= _hitstop_until:
		_hitstop_until = 0
		Engine.time_scale = 1.0 if _slowmo_until == 0 else 0.3
	if _slowmo_until > 0 and Time.get_ticks_msec() >= _slowmo_until:
		_slowmo_until = 0
		if _hitstop_until == 0:
			Engine.time_scale = 1.0
	# tempos de jogo em tempo real quando a câmera lenta está ligada (o jogador não fica "lento")
	var rd := delta / maxf(Engine.time_scale, 0.05) if _slowmo_until > 0 else delta
	_dodge_age += delta
	counter_t -= rd
	kick_cd -= delta
	if _chain_t > 0.0:
		_chain_t -= delta
		if _chain_t <= 0.0:
			_break_chain()
	if fury_t > 0.0:
		fury_t -= delta
		if fury_t <= 0.0:
			_set_glow(false)
			fury_changed.emit(fury, false)
	if not _buffer.is_empty():
		if swing.is_empty() and cooldown_t - delta <= 0.0:
			var hv := bool(_buffer["heavy"])
			_buffer = {}
			cooldown_t = 0.0
			attack(hv)
		else:
			_buffer["t"] = float(_buffer["t"]) - delta
			if float(_buffer["t"]) <= 0.0:
				_buffer = {}
	cooldown_t -= delta
	invulnerable_t -= delta
	_combo_t -= delta
	_block_t += delta
	_tick_swing(delta)
	if _combo_t <= 0.0 and swing.is_empty():
		combo_step = 0
	_focus_t -= delta
	if _focus_t <= 0.0:
		_focus_t = 0.1
		_update_focus()
	if _ring and _ring.visible and focus_target and is_instance_valid(focus_target):
		_ring.global_position = focus_target.global_position + Vector3(0, 0.06, 0)
		_ring.rotate_y(delta * 1.5)
	_hand_t -= delta
	if _hand_t <= 0.0:
		_hand_t = 0.5
		_update_hand()


## Alvo marcado: o mesmo critério do ataque (perto e à frente; de longe com arma e mira assistida).
func _update_focus() -> void:
	if player == null or not player.is_inside_tree():
		return
	var rng_ranged := 0.0
	var rw := CombatLogic.ranged_weapon()
	if not rw.is_empty() and bool(Settings.get_value("aim_assist")):
		rng_ranged = float(rw.get("range", 15.0))
	var t := nearest_enemy(AIM_RANGE_MELEE + 0.6)
	if t == null:
		t = nearest_enemy(maxf(FOCUS_RANGE, rng_ranged), rng_ranged > 0.0)
	if t != focus_target:
		if focus_target and is_instance_valid(focus_target):
			focus_target.show_bar(false)
		focus_target = t
		if t:
			t.show_bar(true)
	if _ring == null:
		_ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.62
		tm.outer_radius = 0.74
		tm.rings = 24
		tm.ring_segments = 4
		_ring.mesh = tm
		_ring.scale = Vector3(1, 0.08, 1)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.62, 0.18)
		_ring.material_override = m
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.top_level = true
		add_child(_ring)
	_ring.visible = focus_target != null
	if focus_target:
		var big := str(focus_target.type_id) == "brutamontes"
		_ring.scale = Vector3(1.4, 0.08, 1.4) if big else Vector3(1, 0.08, 1)


## Mostra a arma corpo a corpo na mão (caixa fina na cor do item).
func _update_hand() -> void:
	if _hand_mesh == null:
		return
	var w := CombatLogic.melee_weapon()
	var id := str(w.get("id", ""))
	if id == _hand_item:
		return
	_hand_item = id
	if id == "":
		_hand_mesh.mesh = null
		return
	var length := clampf(float(w.get("range", 1.3)) * 0.5, 0.35, 0.95)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.017
	cyl.bottom_radius = 0.02
	cyl.height = length
	cyl.radial_segments = 8
	_hand_mesh.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(str(DB.item(id).get("color", "#666666")))
	for c in _hand_mesh.get_children():
		c.queue_free()
	if id in ["martelo", "pe_de_cabra"]:      # cabeça/gancho na ponta
		var hd := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.05, 0.06, 0.17) if id == "martelo" else Vector3(0.03, 0.025, 0.12)
		hd.mesh = hb
		hd.position = Vector3(0, length * 0.5, 0.05)
		hd.material_override = Stylize.material_from(m, 0.2, 0.0)
		_hand_mesh.add_child(hd)
	# no punho fechado, ponta para a frente e um pouco para cima (medido na pose de descanso do esqueleto)
	var sk := _hand.get_parent() as Skeleton3D
	var bi := sk.find_bone("forearm_R") if sk else -1
	if bi >= 0:
		var dir := Vector3(0.05, 0.45, 1.0).normalized()
		var bx := dir.cross(Vector3.BACK).normalized()
		var grip := Transform3D(Basis(bx, dir, bx.cross(dir)), Vector3(-0.213, 0.775, 0.085) + dir * length * 0.32)
		_hand_mesh.transform = sk.get_bone_global_rest(bi).affine_inverse() * grip
	_hand_mesh.material_override = Stylize.material_from(m, 0.2, 0.0)
