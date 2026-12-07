class_name MenuInicial
extends Node3D
## Menu de início com "lobby": vinheta IN LABS, o Caio e o Orion num cantinho do abrigo à beira de uma
## fogueira (câmera girando devagar) e os botões Continuar, Novo jogo, Configurações, Créditos e Sair.

const GAME_SCENE := "res://scenes/test/cena_teste.tscn"
const SAVE_SLOT := "slot1"
const AMBER := Color(1.0, 0.72, 0.25)
const CREAM := Color(1.0, 0.95, 0.84)

var ui: Control
var _buttons: VBoxContainer
var _sub: Control
var _cam: Camera3D
var _cam_t: float = 0.0
var _fire: OmniLight3D
var _orion: Node3D


func _ready() -> void:
	_build_world()
	_build_ui()
	_splash()


# ------------------------------------------------------------------ lobby 3D

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.11, 0.1)
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.glow_hdr_threshold = 0.9
	e.fog_enabled = true
	e.fog_light_color = Color(0.3, 0.18, 0.12)
	e.fog_density = 0.06
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.62, 0.4)
	sun.light_energy = 0.7
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.6, -0.5, -0.4), Vector3.UP)
	# chão de ladrilho gasto
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14, 14)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.3, 0.24)
	floor_mi.material_override = Stylize.material_from(fm, 0.0, 0.0)
	add_child(floor_mi)
	# Caio sentado-de-pé ao lado da fogueira; Orion flutuando
	var caio: Node3D = (load("res://assets/models/personagens/caio.glb") as PackedScene).instantiate()
	add_child(caio)
	caio.position = Vector3(-0.7, 0, 0.2)
	caio.rotation.y = 0.7
	Stylize.apply_tree(caio, 0.45, 0.2)
	CharAnims.apply(caio)
	var ap := caio.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap:
		ap.play("Idle")
	_orion = (load("res://assets/models/personagens/orion.glb") as PackedScene).instantiate()
	add_child(_orion)
	_orion.position = Vector3(0.75, 1.35, 0.1)
	_orion.rotation.y = -0.5
	Stylize.apply_tree(_orion, 0.35, 0.0)
	var tela := _orion.find_child("Tela", true, false) as MeshInstance3D
	if tela:
		var face := ShaderMaterial.new()
		face.shader = load("res://shaders/orion_face.gdshader")
		face.set_shader_parameter("expression", 1)
		tela.material_override = face
	# fogueira com galhos e pedras do entulho
	var ent: Node = (load(DebrisScatter.GLB) as PackedScene).instantiate()
	for k in 6:
		var src := ent.find_child("Galho" if k < 3 else "Pedra_B", true, false) as MeshInstance3D
		if src:
			var mi := MeshInstance3D.new()
			mi.mesh = src.mesh
			add_child(mi)
			var a := k * 1.05
			mi.position = Vector3(0.05 + cos(a) * (0.12 if k < 3 else 0.38), 0.0, 0.9 + sin(a) * (0.12 if k < 3 else 0.38))
			mi.rotation.y = a
			Stylize.apply_tree(mi, 0.1, 0.0)
	for nm: String in ["Saco_Lixo", "Lixeira_Tombada", "Tijolo", "Pneu"]:
		var s2 := ent.find_child(nm, true, false) as MeshInstance3D
		if s2:
			var mi2 := MeshInstance3D.new()
			mi2.mesh = s2.mesh
			add_child(mi2)
			mi2.position = Vector3(randf_range(-3, 3), 0, randf_range(-2.5, -1.0))
			mi2.rotation.y = randf() * TAU
			Stylize.apply_tree(mi2, 0.1, 0.0)
	ent.free()
	var flame := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.07
	sp.height = 0.32
	flame.mesh = sp
	var flm := StandardMaterial3D.new()
	flm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flm.albedo_color = Color(1.0, 0.55, 0.15)
	flame.material_override = flm
	add_child(flame)
	flame.position = Vector3(0.05, 0.16, 0.9)
	_fire = OmniLight3D.new()
	_fire.light_color = Color(1.0, 0.55, 0.25)
	_fire.omni_range = 6.0
	_fire.light_energy = 2.2
	add_child(_fire)
	_fire.position = Vector3(0.05, 0.6, 0.9)
	_cam = Camera3D.new()
	_cam.fov = 38
	add_child(_cam)
	_cam.current = true


func _process(delta: float) -> void:
	_cam_t += delta * 0.08
	var a := -0.6 + sin(_cam_t) * 0.35
	_cam.look_at_from_position(Vector3(sin(a) * 4.2 - 1.2, 1.7, cos(a) * 4.2), Vector3(-0.9, 1.0, 0.4), Vector3.UP)
	if _fire:
		_fire.light_energy = 2.0 + sin(Time.get_ticks_msec() * 0.013) * 0.25 + sin(Time.get_ticks_msec() * 0.031) * 0.15
	if _orion:
		_orion.position.y = 1.35 + sin(Time.get_ticks_msec() * 0.002) * 0.06


# ------------------------------------------------------------------ interface

func _lbl(t: String, size: int, c: Color = CREAM) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(320, 56)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_hover_color", AMBER)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.45, 0.4))
	b.add_theme_stylebox_override("normal", CraftingPanel._sb(Color(0.08, 0.06, 0.05, 0.75), Color(0.45, 0.33, 0.16), 12))
	b.add_theme_stylebox_override("hover", CraftingPanel._sb(Color(0.16, 0.11, 0.07, 0.9), AMBER, 12))
	b.add_theme_stylebox_override("pressed", CraftingPanel._sb(Color(0.3, 0.2, 0.08, 0.9), AMBER, 12))
	b.add_theme_stylebox_override("disabled", CraftingPanel._sb(Color(0.08, 0.06, 0.05, 0.5), Color(0.25, 0.2, 0.15), 12))
	b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		cb.call())
	return b


func _build_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(ui)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 520
	ui.add_child(shade)
	var vb := VBoxContainer.new()
	vb.position = Vector2(70, 60)
	vb.add_theme_constant_override("separation", 10)
	ui.add_child(vb)
	vb.add_child(_lbl("IN LABS apresenta", 18, Color(0.85, 0.75, 0.6)))
	vb.add_child(_lbl("MY DAYS", 64, AMBER))
	vb.add_child(_lbl("AFTER WORLD", 40, AMBER))
	vb.add_child(_lbl("O mundo acabou. A humanidade, não.", 18))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	vb.add_child(gap)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 10)
	vb.add_child(_buttons)
	_main_buttons()
	var ver := _lbl("Versão de desenvolvimento", 14, Color(0.7, 0.62, 0.52))
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = Vector2(-280, -40)
	ui.add_child(ver)


func _clear_buttons() -> void:
	for c in _buttons.get_children():
		c.queue_free()


func _main_buttons() -> void:
	_clear_buttons()
	var cont := _btn("Continuar", continue_game)
	cont.disabled = not SaveManager.has_save(SAVE_SLOT)
	if not cont.disabled:
		cont.tooltip_text = SaveManager.describe(SAVE_SLOT)
	_buttons.add_child(cont)
	_buttons.add_child(_btn("Novo jogo", _difficulty_buttons))
	_buttons.add_child(_btn("Expedição costeira · Astra", _astra_modes))
	_buttons.add_child(_btn("Configurações", _settings_buttons))
	_buttons.add_child(_btn("Créditos", _credits))
	_buttons.add_child(_btn("Sair", func() -> void: get_tree().quit()))


func _difficulty_buttons() -> void:
	_clear_buttons()
	for d: String in DB.difficulties:
		var info := DB.difficulty(d)
		var b := _btn("%s" % str(info.get("name", d)), start_new_game.bind(d))
		b.tooltip_text = str(info.get("desc", ""))
		_buttons.add_child(b)
	_buttons.add_child(_btn("← Voltar", _main_buttons))


func _settings_buttons() -> void:
	_clear_buttons()
	var fps := int(Settings.get_value("fps_cap"))
	_buttons.add_child(_btn("Limite de FPS: %d" % fps, func() -> void:
		Settings.set_value("fps_cap", 60 if fps == 30 else 30)
		_settings_buttons()))
	var rs := float(Settings.get_value("render_scale"))
	_buttons.add_child(_btn("Escala 3D: %d%%" % int(rs * 100.0), func() -> void:
		var steps: Array[float] = [0.6, 0.75, 0.9, 1.0]
		var i := steps.find(snappedf(rs, 0.05))
		Settings.set_value("render_scale", steps[(i + 1) % steps.size()])
		_settings_buttons()))
	var vol := float(Settings.get_value("vol_master"))
	_buttons.add_child(_btn("Volume: %d%%" % int(vol * 100.0), func() -> void:
		Settings.set_value("vol_master", 0.0 if vol >= 0.95 else minf(1.0, vol + 0.25))
		_settings_buttons()))
	_buttons.add_child(_btn("Controles da expedição", _field_settings))
	_buttons.add_child(_btn("← Voltar", _main_buttons))


func _credits() -> void:
	_clear_buttons()
	var l := _lbl("IN LABS — My Days After World\nDireção: jooj\nDesenvolvimento: jooj e Cláudio\nModelos, texturas e sons: originais, gerados por script", 18)
	_buttons.add_child(l)
	_buttons.add_child(_btn("← Voltar", _main_buttons))


func start_new_game(diff: String) -> void:
	Game.new_game(diff)
	SceneRouter.goto(GAME_SCENE, 0.5)


func continue_game() -> void:
	if SaveManager.load_game(SAVE_SLOT):
		SceneRouter.goto(GAME_SCENE, 0.5)


## Vinheta IN LABS (1,4 s) antes do menu.
func _splash() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 50
	add_child(cl)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.025, 0.02)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(bg)
	var l := _lbl("IN LABS", 72, AMBER)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position -= Vector2(170, 50)
	bg.add_child(l)
	var tw := create_tween()
	tw.tween_interval(1.1)
	tw.tween_property(bg, "modulate:a", 0.0, 0.6)
	tw.tween_callback(cl.queue_free)

func _astra_modes() -> void:
	_clear_buttons()
	_buttons.add_child(_btn("Expedição · Ilhéus e Maceió", _expedition.bind(false)))
	_buttons.add_child(_btn("Pista de testes · veículos", _expedition.bind(true)))
	_buttons.add_child(_btn("← Voltar", _main_buttons))


func _expedition(practice: bool) -> void:
	var slot := "astra_pista" if practice else "astra"
	if not SaveManager.load_game(slot):
		Game.new_game("sobrevivente")
		Game.set_flag("orion_ativo")
		Game.world["region"] = "ilheus"
	Game.world["astra_pista"] = practice
	Game.current_slot = slot
	SceneRouter.goto("res://scenes/astra/expedition.tscn")


func _field_settings() -> void:
	_clear_buttons()
	for setting: Array in [["touch_scale","Tamanho do joystick",[.8,1.0,1.2]],["field_dead_zone","Zona morta",[.08,.12,.2]],
			["touch_opacity","Opacidade",[.55,.75,1.0]]]:
		var key := str(setting[0])
		var values: Array = setting[2]
		var value := float(Settings.get_value(key))
		_buttons.add_child(_btn("%s · %d%%" % [setting[1],roundi(value*100)],func() -> void:
			Settings.set_value(key,values[(values.find(value)+1)%values.size()])
			_field_settings()))
	_buttons.add_child(_btn("← Voltar", _settings_buttons))
