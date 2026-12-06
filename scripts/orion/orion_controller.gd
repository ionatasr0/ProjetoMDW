class_name OrionController
extends Node
## Liga o OrionBrain (lógica) ao Orion no mundo (OrionFollower), ao jogador, à câmera e ao HUD.
## - Análise: procura o Scannable mais próximo, voa até ele, "processa" e mostra o resultado.
## - Controle direto: o joystick passa a pilotar o Orion (altitude, colisão, limite de sinal, bateria).
## - Falas contextuais por regras (checadas a cada poucos segundos, não a cada quadro).
## - Humor → expressão da tela.

signal control_changed(active: bool)
signal analysis_done(result: Dictionary)

const SCAN_RANGE := 4.5            ## m (horizontal) do jogador, modo voo
const CONTROL_SCAN_RANGE := 2.6    ## m (3D) do Orion, controle direto
const CONTROL_SPEED := 4.2
const CLIMB_SPEED := 2.2
const CONTROL_MAX_DIST := 20.0     ## alcance do sinal até o jogador
const ALT_MIN := 0.8
const ALT_MAX := 5.5
const CONTEXT_EVERY := 3.0

var brain: OrionBrain = OrionBrain.new()
var orion: OrionFollower
var player: PlayerController
var camera: CameraRig
var joystick: Node = null
var controlling: bool = false
var busy: bool = false
var scan_time: float = 1.4         ## duração da "análise" (testes podem reduzir)
var altitude_input: float = 0.0    ## -1..1, botões SUBIR/DESCER do HUD
var _ctrl_pos: Vector3 = Vector3.ZERO
var _context_t: float = -27.0    ## primeira fala espontânea só depois de ~30 s
var _smooth_default: float = 0.45


func setup(p_orion: OrionFollower, p_player: PlayerController, p_camera: CameraRig, p_joystick: Node) -> void:
	orion = p_orion
	player = p_player
	camera = p_camera
	joystick = p_joystick
	_smooth_default = orion.smooth_time
	Events.orion_mood.connect(_on_mood)
	Events.orion_say.connect(func(_t: String, m: String) -> void: _on_mood(m))


func is_awake() -> bool:
	return Game.get_flag("orion_ativo") and orion != null and orion.awake


func _on_mood(m: String) -> void:
	if orion and orion.awake and not busy:
		orion.set_expression(OrionBrain.expression_for(m))


# ------------------------------------------------------------------ análise

## Alvo mais próximo. Em voo: distância horizontal até o jogador. Em controle: distância 3D até o Orion.
## Em voo, alvos alcançáveis têm prioridade; um alvo "só com controle" só é devolvido se for o único perto.
func nearest_target(in_control: bool) -> Scannable:
	var best: Scannable = null
	var best_d: float = CONTROL_SCAN_RANGE if in_control else SCAN_RANGE
	var far: Scannable = null
	var far_d: float = best_d
	for n: Node in get_tree().get_nodes_in_group(Scannable.GROUP):
		var s := n as Scannable
		if s == null or not s.is_visible_in_tree():
			continue
		if absf(s.global_position.y - player.global_position.y) > 8.0:
			continue  # dentro x fora do mercado (o interior fica em outra altura)
		var d: float
		if in_control:
			d = s.global_position.distance_to(orion.global_position)
		else:
			var p := player.global_position
			d = Vector2(s.global_position.x - p.x, s.global_position.z - p.z).length()
		if not in_control and s.needs_control:
			if d < far_d:
				far_d = d
				far = s
		elif d < best_d:
			best_d = d
			best = s
	return best if best else far


## Rótulo para o botão de análise ("" = nada por perto).
func scan_hint() -> String:
	if not is_awake() or busy:
		return ""
	var t := nearest_target(controlling)
	if t == null:
		return ""
	return ("Reanalisar: " if t.is_analyzed() else "Analisar: ") + t.display_name()


func scan() -> Dictionary:
	if busy or not is_awake():
		return {"ok": false, "reason": "indisponivel"}
	var t := nearest_target(controlling)
	if t == null:
		brain.say("scan_none")
		return {"ok": false, "reason": "nada"}
	if t.needs_control and not controlling:
		brain.say("scan_unreachable")
		return {"ok": false, "reason": "inalcancavel", "id": t.target_id}
	busy = true
	orion.set_expression(OrionBrain.expression_for("processing"))
	var was_hold: Variant = orion.hold_point
	if not controlling:
		var to_player: Vector3 = (player.global_position - t.global_position)
		to_player.y = 0.0
		orion.hold_point = t.global_position + to_player.normalized() * 0.9 + Vector3(0, 0.7, 0)
	Events.orion_say.emit("Analisando: %s…" % t.display_name(), "processing")
	await get_tree().create_timer(scan_time).timeout
	var r: Dictionary = brain.analyze(t.kind, t.target_id)
	orion.hold_point = was_hold
	busy = false
	if not bool(r.get("ok", false)):
		if str(r.get("reason", "")) == "bateria":
			brain.say("battery_low")
		return r
	orion.set_expression(OrionBrain.expression_for(str(r.get("mood", "curious"))))
	var text := str(r.get("analysis", ""))
	if str(r.get("risk", "")) != "":
		text += "  Risco: " + str(r["risk"])
	if not bool(r.get("new", false)):
		text = brain.say("scan_known", -1.0, false) + " " + text
	Events.orion_say.emit(text, str(r.get("mood", "curious")))
	analysis_done.emit(r)
	return r


# ------------------------------------------------------------------ controle direto

func set_control(on: bool) -> bool:
	if on == controlling:
		return true
	if on and (not is_awake() or busy or brain.battery() < 5.0):
		if brain.battery() < 5.0:
			brain.say("battery_low")
		return false
	controlling = on
	player.input_enabled = not on
	altitude_input = 0.0
	if on:
		_ctrl_pos = orion.global_position
		orion.smooth_time = 0.15
		camera.target = orion
		brain.say("orion_control")
	else:
		orion.hold_point = null
		orion.smooth_time = _smooth_default
		camera.target = player
		brain.say("orion_control_end")
	Events.orion_control_changed.emit(on)
	control_changed.emit(on)
	return true


func toggle_control() -> bool:
	return set_control(not controlling)


func control_position() -> Vector3:
	return _ctrl_pos


## Um passo de pilotagem (separado para os testes poderem dirigir sem joystick).
func control_step(input: Vector2, climb: float, delta: float) -> void:
	var dir := Vector3(input.x, 0.0, input.y)
	if camera:
		dir = dir.rotated(Vector3.UP, camera.global_rotation.y)
	var motion: Vector3 = dir * CONTROL_SPEED * delta + Vector3.UP * climb * CLIMB_SPEED * delta
	var next: Vector3 = _ctrl_pos + _collide(_ctrl_pos, motion)
	next.y = clampf(next.y, ALT_MIN, ALT_MAX)
	var off := Vector3(next.x - player.global_position.x, 0.0, next.z - player.global_position.z)
	if off.length() > CONTROL_MAX_DIST:
		off = off.normalized() * CONTROL_MAX_DIST
		next.x = player.global_position.x + off.x
		next.z = player.global_position.z + off.z
		brain.say("control_far")
	_ctrl_pos = next
	orion.hold_point = _ctrl_pos
	brain.drain(OrionBrain.CONTROL_DRAIN * delta)
	if brain.battery() <= 0.0:
		set_control(false)
		brain.say("battery_low")


## Desliza ao longo de paredes (raio com folga do tamanho do Orion).
func _collide(from: Vector3, motion: Vector3) -> Vector3:
	if motion.length() < 0.0001 or orion == null or not orion.is_inside_tree():
		return motion
	var space := orion.get_world_3d().direct_space_state
	var m := motion
	for i in 2:
		var q := PhysicsRayQueryParameters3D.create(from, from + m + m.normalized() * 0.4)
		q.collision_mask = 1
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			return m
		var n: Vector3 = hit["normal"]
		m = m - n * m.dot(n)
		if m.length() < 0.0001:
			return Vector3.ZERO
	return Vector3.ZERO


func _physics_process(delta: float) -> void:
	if orion == null or player == null:
		return
	if controlling:
		var iv := Vector2.ZERO
		if joystick and joystick.has_method("get_vector"):
			iv = joystick.get_vector()
		if iv.length() < 0.05:
			iv = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		control_step(iv.limit_length(1.0), altitude_input, delta)
		return
	if is_awake():
		brain.recharge(delta)
		_context_t += delta
		if _context_t >= CONTEXT_EVERY and not busy:
			_context_t = 0.0
			_context_lines()


## Regras locais de fala: só o primeiro gatilho que valer (cada um tem seu intervalo mínimo).
func _context_lines() -> void:
	var s := Game.survival
	if brain.battery() < OrionBrain.LOW_BATTERY and brain.say("battery_low") != "":
		return
	if s and float(s.health) < 30.0 and brain.say("low_health") != "":
		return
	if s and float(s.thirst) < 25.0 and brain.say("thirsty") != "":
		return
	if s and float(s.hunger) < 25.0 and brain.say("hungry") != "":
		return
	if Game.is_night() and brain.say("night") != "":
		return
	brain.say("idle")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("orion_scan"):
		scan()
	elif event.is_action_pressed("orion_control"):
		toggle_control()
