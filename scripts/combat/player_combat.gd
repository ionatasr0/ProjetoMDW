class_name PlayerCombat
extends Node
## Combate do jogador (LAB 04): ATACAR (corpo a corpo ou à distância com mira assistida), ESQUIVA (impulso
## com invulnerabilidade), receber dano (com flash na tela), morte e volta ao abrigo conforme a dificuldade.
## Arma na mão aparece no osso do antebraço direito.

signal attacked(weapon: Dictionary, hits: int)

const MELEE_ARC := 75.0          ## graus para cada lado
const AIM_RANGE_MELEE := 3.2     ## vira sozinho para o inimigo mais perto
const DODGE_STAMINA := 18.0
const IFRAMES := 0.35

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

## Usa a arma de longe se houver munição e o alvo estiver além do alcance corpo a corpo; senão bate.
## Retorna quantos inimigos acertou (-1 se não pôde atacar).
func attack() -> int:
	if cooldown_t > 0.0 or Game.is_dead():
		return -1
	var rw := CombatLogic.ranged_weapon()
	var near := nearest_enemy(AIM_RANGE_MELEE)
	if not rw.is_empty() and near == null:
		var far := nearest_enemy(float(rw.get("range", 15.0)), true)
		if far:
			return _shoot(rw, far)
	return _melee(CombatLogic.melee_weapon(), near)


func _melee(w: Dictionary, aim: Enemy) -> int:
	if not Game.survival.spend_stamina(float(w.get("stamina", 6.0))):
		Events.toast("Sem fôlego!", "warn")
		return -1
	cooldown_t = float(w.get("speed", 0.45))
	if aim:
		_face(aim.global_position)
	if player and player.has_method("play_action"):
		player.call("play_action", "Soco", cooldown_t, 1.6)
	_swing_anim()
	AudioManager.play_sfx("hit")
	Events.noise.emit(player.global_position, 7.0)
	Events.player_attacked.emit(str(w.get("id", "")))
	var hits := 0
	var p := player.global_position
	var fwd := player.facing()
	var reach := float(w.get("range", 1.3)) + 0.45
	for n: Node in enemies():
		var e := n as Enemy
		if e == null or e.is_dead():
			continue
		var to := e.global_position - p
		to.y = 0.0
		if to.length() > reach or absf(e.global_position.y - p.y) > 2.5:
			continue
		if to.length() > 0.4 and rad_to_deg(fwd.angle_to(to.normalized())) > MELEE_ARC:
			continue
		var behind := e._forward().dot(to.normalized()) > 0.3   # o inimigo está de costas para o golpe
		e.take_hit(CombatLogic.damage_to_enemy(w, e.def, behind, false), p, float(w.get("knockback", 1.0)))
		hits += 1
	if hits > 0 and str(w.get("id", "")) != "" and not bool(w.get("improvised", false)):
		CombatLogic.wear_weapon("melee", 1.0)
	attacked.emit(w, hits)
	return hits


func _shoot(w: Dictionary, e: Enemy) -> int:
	cooldown_t = float(w.get("speed", 0.5)) + 0.15
	Game.inventory.remove(str(w.get("ammo", "")), 1)
	_face(e.global_position)
	AudioManager.play_sfx("shot" if float(w.get("noise", 0.5)) >= 0.8 else "hit")
	Events.noise.emit(player.global_position, 4.0 + 20.0 * float(w.get("noise", 0.5)))
	Events.player_attacked.emit(str(w.get("id", "")))
	var d := player.global_position.distance_to(e.global_position)
	var acc := clampf(1.0 - d / (float(w.get("range", 15.0)) * 1.6), 0.35, 0.95)
	var hit := rng.randf() < acc
	if hit:
		var crit := rng.randf() < 0.2
		e.take_hit(CombatLogic.damage_to_enemy(w, e.def, false, crit), player.global_position, 0.6)
	CombatLogic.wear_weapon("ranged", 0.5)
	attacked.emit(w, 1 if hit else 0)
	return 1 if hit else 0


func _swing_anim() -> void:
	if player.model == null:
		return
	var tw := create_tween()
	tw.tween_property(player.model, "position", player.facing() * 0.25, 0.08)
	tw.tween_property(player.model, "position", Vector3.ZERO, 0.16)
	if _hand:
		var t2 := create_tween()
		t2.tween_property(_hand_mesh, "rotation:x", -1.6, 0.1)
		t2.tween_property(_hand_mesh, "rotation:x", 0.0, 0.2)


# ------------------------------------------------------------------ esquiva e dano

func dodge() -> bool:
	if Game.is_dead() or not Game.survival.spend_stamina(DODGE_STAMINA):
		return false
	var iv := player.input_vector()
	var dir := Vector3(iv.x, 0, iv.y)
	if player.camera:
		dir = dir.rotated(Vector3.UP, player.camera.global_rotation.y)
	player.dash(dir)
	invulnerable_t = IFRAMES
	return true


func on_hit(amount: float, from: Node3D) -> void:
	if invulnerable_t > 0.0 or Game.is_dead():
		return
	Game.survival.take_damage(amount)
	Events.player_damaged.emit(amount)
	if hud:
		hud.flash_damage()
	if from:
		var away := player.global_position - from.global_position
		player.dash(away, 4.0, 0.12)
	if Game.is_dead():
		_on_death()


## Morte: volta ao abrigo com parte da vida; a dificuldade decide o que fica para trás.
func _on_death() -> void:
	deaths += 1
	Events.player_died.emit()
	var pen := str(Game.difficulty.get("death_penalty", "drop_some"))
	if pen != "none":
		for i in Game.inventory.slots.size():
			var sl: Variant = Game.inventory.slots[i]
			if sl is Dictionary and str((sl as Dictionary).get("id", "")) != "" and (pen == "drop_all" or i % 2 == 1):
				Game.inventory.slots[i] = {}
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
	cooldown_t -= delta
	invulnerable_t -= delta
	_hand_t -= delta
	if _hand_t <= 0.0:
		_hand_t = 0.5
		_update_hand()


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
	var bm := BoxMesh.new()
	var length := clampf(float(w.get("range", 1.3)) * 0.38, 0.25, 0.8)
	bm.size = Vector3(0.035, length, 0.035)
	_hand_mesh.mesh = bm
	_hand_mesh.position = Vector3(0, -0.28 - length * 0.4, 0.04)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(str(DB.item(id).get("color", "#666666")))
	_hand_mesh.material_override = Stylize.material_from(m, 0.2, 0.0)
