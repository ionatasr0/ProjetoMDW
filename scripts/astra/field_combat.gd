class_name AstraFieldCombat
extends PlayerCombat
## Abstract field technologies use Orion charge. Conventional reserve stays in Inventory.
var reloading := false
var inhibited: Callable
var brain: OrionBrain
var pulse_mesh: MeshInstance3D
const CLIP := {"pistola":6,"rifle_pressao":3}


func attack(heavy: bool = false) -> int:
	if _busy() or reloading:
		return -1
	return super.attack(heavy)


func _busy() -> bool:
	return Game.is_dead() or (inhibited.is_valid() and inhibited.call())


func _shoot(w: Dictionary, e: Enemy) -> int:
	var id := str(w.id)
	if CLIP.has(id):
		var used: Dictionary = Game.world.get_or_add("astra_disparos",{})
		if int(used.get(id,0)) >= int(CLIP[id]):
			hud.toast("Carregador vazio · Recarregar")
			return -1
		used[id] = int(used.get(id,0))+1
	return super._shoot(w,e)


func reload_clip() -> bool:
	var id := Game.equipped_id("ranged")
	var used: Dictionary = Game.world.get_or_add("astra_disparos",{})
	if _busy() or reloading or not CLIP.has(id) or int(used.get(id,0))==0 or CombatLogic.ranged_weapon().is_empty():
		return false
	reloading = true
	await get_tree().create_timer(.85).timeout
	reloading = false
	if _busy() or Game.equipped_id("ranged") != id:
		return false
	used[id] = 0
	AudioManager.play_sfx("ui_click")
	return true


func discharge(ion: bool) -> bool:
	if _busy() or cooldown_t>0 or brain==null or not Game.get_flag("astra_emissor"):
		return false
	var cost := 12.0 if ion else 8.0
	if brain.battery()<cost:
		hud.toast("Carga insuficiente no Orion")
		return false
	var target := nearest_enemy(10,true)
	if not ion and target==null:
		hud.toast("Sem alvo visível ao alcance")
		return false
	brain.drain(cost)
	cooldown_t = 1.2
	if ion:
		for e: Enemy in enemies():
			if e.flying and e.position.distance_to(player.position)<9 and _clear(player.position,e.position):
				e.stagger(3)
	else:
		_face(target.position)
		target.take_hit(16,player.position,1)
	_show_pulse(player.position if ion else target.position,ion)
	AudioManager.play_sfx("orion_scan" if ion else "drone_shot")
	return true


func _show_pulse(at: Vector3, ion: bool) -> void:
	if not pulse_mesh:
		pulse_mesh = MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = .91
		ring.outer_radius = 1.0
		ring.rings = 24
		ring.ring_segments = 6
		pulse_mesh.mesh = ring
		add_child(pulse_mesh)
	pulse_mesh.material_override = MeshKit.mat(Color("#69dab9") if ion else Color("#ec986a"),1.2)
	pulse_mesh.position = at+Vector3.UP
	pulse_mesh.visible = true
	pulse_mesh.scale = Vector3.ONE*.3
	var tw := create_tween()
	tw.tween_property(pulse_mesh,"scale",Vector3.ONE*(8 if ion else 1.3),.24)
	tw.tween_callback(pulse_mesh.hide)
