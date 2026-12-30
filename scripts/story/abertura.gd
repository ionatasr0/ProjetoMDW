class_name Abertura
extends Node
## Abertura do jogo novo: a cidade vazia, o Caio agachado na rua e o pedido de socorro do Orion.
## Roda por cima da cena do jogo com uma câmera própria; "Pular" vai direto para o controle.

signal finished

var scene: Node
var cine: Cinema
var _cam: Camera3D
var _skip: bool = false
var _tw: Tween
var _frozen: bool = false


func play(p_scene: Node, p_cine: Cinema) -> void:
	scene = p_scene
	cine = p_cine
	var player: PlayerController = scene.get("player")
	var hud: Control = scene.get("hud")
	var joy: Control = scene.get("joystick")
	var rig: CameraRig = scene.get("camera")
	player.input_enabled = false
	hud.visible = false
	joy.visible = false
	_cam = Camera3D.new()
	_cam.fov = 46
	_cam.near = 0.1
	_cam.far = 260.0
	scene.add_child(_cam)
	_cam.make_current()
	_freeze(true)
	var p := player.global_position
	player.model.rotation.y = 0.9
	player.play_action("Consertar", 600.0)
	cine.skipped.connect(func() -> void: _skip = true)
	cine.allow_skip(true)
	cine.bars(true, 0.01)
	cine.fade(1.0, 0.01, 1.0)
	AudioManager.set_ambience("wind", 0.5)
	AudioManager.set_ambience("sea", 0.22)
	AudioManager.set_music("calm", 3.0)

	cine.subtitle("Maceió. 731 dias depois do Silêncio.")
	await _wait(3.4)
	cine.fade(0.0, 2.2)
	_shot(Vector3(-27, 13.5, 11), Vector3(6, 3, -5), Vector3(-15, 7.5, 7), Vector3(8, 3, -4.5), 7.0)
	await _wait(1.2)
	cine.subtitle("Primeiro calou o rádio. Depois, as pessoas.", 2.4)
	await _wait(5.4)
	_shot(Vector3(1.0, 0.7, 1.4), Vector3(8.5, 1.9, -5), Vector3(3.4, 1.0, 0.6), Vector3(9.4, 2.4, -6), 6.0)
	cine.subtitle("Quem sobrou aprendeu a andar baixo e a não confiar em porta fechada.", 2.6)
	await _wait(5.6)
	var f := player.facing()
	var side := f.cross(Vector3.UP).normalized()
	_shot(p + f * 2.6 + side * 1.3 + Vector3(0, 0.75, 0), p + Vector3(0, 0.75, 0), p + f * 1.9 + side * 0.9 + Vector3(0, 0.95, 0), p + Vector3(0, 0.85, 0), 6.5)
	cine.subtitle("Caio não fala com ninguém há sete meses.", 2.0)
	await _wait(3.6)
	AudioManager.play_sfx("radio", null, -4.0)
	cine.subtitle("“…bateria… quase zero… alguém aí? …perto do carro velho…”", 2.6)
	await _wait(1.6)
	player.play_action("Usar", 1.4, 0.9)
	await _wait(0.6)
	_shot(p + f * 1.15 + side * 0.35 + Vector3(0, 1.66, 0), p + Vector3(0, 1.63, 0), p + f * 1.0 + side * 0.25 + Vector3(0, 1.67, 0), p + Vector3(0, 1.64, 0), 3.4)
	await _wait(2.8)
	# volta para a câmera do jogo num movimento só
	rig.snap()
	_shot(_cam.global_position, p + Vector3(0, 1.64, 0), rig.global_position, p + Vector3(0, rig.look_height, 0), 1.7)
	cine.bars(false, 1.4)
	await _wait(1.6)
	_finish(player, hud, joy, rig)


## Ninguém ataca durante a abertura: infectados ficam parados, longe da vista.
func _freeze(on: bool) -> void:
	_frozen = on
	for n: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		n.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
		(n as Node3D).visible = not on


func _process(_d: float) -> void:
	if _frozen:      # os setores carregam aos poucos: congela também quem nasce no meio
		_freeze(true)


func _finish(player: PlayerController, hud: Control, joy: Control, rig: CameraRig) -> void:
	if _tw:
		_tw.kill()
	player.play_action("Idle", 0.01)
	_freeze(false)
	player.input_enabled = true
	hud.visible = true
	joy.visible = true
	rig.snap()
	rig.make_current()
	_cam.queue_free()
	cine.allow_skip(false)
	cine.bars(false, 0.4)
	cine.fade(0.0, 0.4)
	cine.title("MY DAYS AFTER WORLD", "Capítulo 1  ·  O Mercado", 2.6)
	Game.set_flag("abertura_vista")
	finished.emit()
	queue_free()


func _shot(a: Vector3, la: Vector3, b: Vector3, lb: Vector3, t: float) -> void:
	if _skip:
		return
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(func(k: float) -> void:
		var e := smoothstep(0.0, 1.0, k)
		_cam.look_at_from_position(a.lerp(b, e), la.lerp(lb, e), Vector3.UP), 0.0, 1.0, t)


func _wait(t: float) -> void:
	var left := t
	while left > 0.0 and not _skip:
		await get_tree().process_frame
		left -= get_process_delta_time()
