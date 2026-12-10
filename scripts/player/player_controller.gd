class_name PlayerController
extends CharacterBody3D
## Protagonista controlável: joystick virtual (toque) ou teclado/controle.
## Movimento relativo à câmera, corrida automática com o joystick no limite,
## animações Idle/Walk/Run do GLB e sombra-mancha (cenário usa sombra assada).

const MODEL_SCENE := "res://assets/models/personagens/caio.glb"

@export var walk_speed: float = 2.4
@export var run_speed: float = 5.2
var speed_mult: float = 1.0           ## bloqueio deixa o Caio mais lento
@export var accel: float = 14.0
@export var turn_speed: float = 12.0
@export var run_threshold: float = 0.9

var joystick: Node = null          ## VirtualJoystick opcional (get_vector())
var camera: Camera3D = null
var run_held: bool = false         ## botão de correr (toque)
var input_enabled: bool = true     ## false enquanto o jogador pilota o Orion ou usa o tablet
var _dash_t: float = 0.0           ## esquiva: tempo restante do impulso
var _dash_v: Vector3 = Vector3.ZERO
var _noise_t: float = 0.0
var is_running: bool = false
var combat: Node = null            ## PlayerCombat (LAB 04): recebe os golpes dos inimigos
var model: Node3D
var anim: AnimationPlayer
var _current_anim: String = ""
var _action_t: float = 0.0        ## animação de ação (esquiva, soco, dano) tocando por cima da locomoção
var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))


func _ready() -> void:
	collision_layer = 1 << 1
	collision_mask = 1
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	shape.shape = cap
	shape.position.y = 0.875
	add_child(shape)
	var packed: PackedScene = load(MODEL_SCENE)
	model = packed.instantiate() as Node3D
	model.name = "Modelo"
	add_child(model)
	CharAnims.apply(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		for n: String in ["Idle", "Walk", "Run"]:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_play("Idle")
	add_child(BlobShadow.make(0.95))


func input_vector() -> Vector2:
	var v := Vector2.ZERO
	if not input_enabled:
		return v
	if joystick and joystick.has_method("get_vector"):
		v = joystick.get_vector()
	if v.length() < 0.05:
		v = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	return v.limit_length(1.0)


func _physics_process(delta: float) -> void:
	var iv := input_vector()
	var dir := Vector3(iv.x, 0.0, iv.y)
	if camera:
		var yaw: float = camera.global_rotation.y
		dir = dir.rotated(Vector3.UP, yaw)
	var mag: float = iv.length()
	var running: bool = run_held or Input.is_action_pressed("run") or mag >= run_threshold
	var target_speed: float = 0.0
	if mag > 0.08:
		target_speed = (run_speed if running else lerpf(walk_speed * 0.5, walk_speed, clampf(mag / run_threshold, 0.0, 1.0))) * speed_mult
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	hv = hv.move_toward(dir.normalized() * target_speed, accel * delta)
	if _dash_t > 0.0:
		_dash_t -= delta
		hv = _dash_v
	is_running = running and target_speed > walk_speed
	if is_running:   # correr faz barulho: inimigos por perto ouvem
		_noise_t -= delta
		if _noise_t <= 0.0:
			_noise_t = 0.5
			Events.noise.emit(global_position, 6.0)
	velocity.x = hv.x
	velocity.z = hv.z
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = -0.5
	move_and_slide()
	if hv.length() > 0.2 and model:
		var want: float = atan2(hv.x, hv.z)  # modelo olha para +Z (frente do GLB)
		model.rotation.y = lerp_angle(model.rotation.y, want, clampf(turn_speed * delta, 0.0, 1.0))
	_update_anim(hv.length())


## Golpe de inimigo (Enemy._attack).
func receive_hit(amount: float, from: Node3D) -> void:
	if combat and combat.has_method("on_hit"):
		combat.call("on_hit", amount, from)


## Esquiva: impulso curto numa direção (o combate cuida da invulnerabilidade).
## `anim` = false: só o impulso (avanço do golpe, empurrão ao apanhar), sem tocar a Esquiva por cima do Soco/Dano.
func dash(dir: Vector3, speed: float = 9.0, time: float = 0.22, anim_roll: bool = true) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = -facing()
	_dash_v = dir.normalized() * speed
	_dash_t = time
	if anim_roll:
		play_action("Esquiva", time + 0.15, 2.4)
		if model:
			model.rotation.y = atan2(_dash_v.x, _dash_v.z)


## Aviso do inimigo no instante do golpe (para a esquiva perfeita).
func attack_incoming(from: Node3D, in_reach: bool) -> void:
	if combat and combat.has_method("attack_incoming"):
		combat.call("attack_incoming", from, in_reach)


func facing() -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, model.rotation.y) if model else Vector3.BACK


func _update_anim(speed: float) -> void:
	if anim == null:
		return
	if _action_t > 0.0:
		_action_t -= get_physics_process_delta_time()
		return
	if speed < 0.25:
		_play("Idle")
		anim.speed_scale = 1.0
	elif speed < (walk_speed + run_speed) * 0.5:
		_play("Walk")
		anim.speed_scale = clampf(speed / walk_speed, 0.6, 1.4)
	else:
		_play("Run")
		anim.speed_scale = clampf(speed / run_speed, 0.8, 1.3)


## Ação curta (Esquiva, Soco, Dano — animações CC0 da Universal Animation Library); volta à locomoção depois.
func play_action(n: String, time: float, speed: float = 1.0) -> void:
	if anim == null or not anim.has_animation(n):
		return
	_current_anim = n
	_action_t = time
	anim.speed_scale = speed
	anim.play(n, 0.08)
	anim.seek(0.0, true)


func _play(n: String) -> void:
	if n == _current_anim or not anim.has_animation(n):
		return
	_current_anim = n
	anim.play(n, 0.2)
