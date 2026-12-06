extends Node3D
## CENA DE TESTE (LAB 01): rua colonial fictícia abandonada, fim de tarde.
## - Cenário GLB com iluminação pré-calculada (lightmaps do Cycles) → shader baked_lit.
## - Vegetação com shader foliage (vento). Personagens: luz direcional sem sombra + sombra-mancha.
## - Protagonista com joystick virtual, Orion seguindo, painel de FPS/tempo de frame.

const ENV_SCENE := "res://assets/models/cena_teste/rua_colonial.glb"
const LIGHTMAP_DIR := "res://assets/models/cena_teste/lightmaps/"
const BAKED := preload("res://shaders/baked_lit.gdshader")
const FOLIAGE := preload("res://shaders/foliage.gdshader")
## Direção do sol usada no bake (Blender → Godot): mantém personagens coerentes com as sombras.
const SUN_DIR := Vector3(0.75, -0.53, -0.40)
const SWAY := {"VG_Folhas": 0.16, "VG_Mato": 0.05, "VG_Trepadeira": 0.015}

var env_root: Node3D
var player: PlayerController
var orion: OrionFollower
var camera: CameraRig
var joystick: VirtualJoystick
var perf: PerfPanel
var hud: GameHUD
var mission: MissaoMercado
var orion_ctl: OrionController


func _ready() -> void:
	if not Game.active_session:
		Game.new_game("sobrevivente")
		Game.hour = 16.0  # fim de tarde (a luz da cena é assada nesse horário)
	_setup_environment()
	env_root = (load(ENV_SCENE) as PackedScene).instantiate() as Node3D
	env_root.name = "Cenario"
	add_child(env_root)
	_apply_materials(env_root)
	var spawn: Node3D = env_root.find_child("SPAWN_Jogador", true, false) as Node3D
	var ospawn: Node3D = env_root.find_child("SPAWN_Orion", true, false) as Node3D
	player = PlayerController.new()
	player.name = "Jogador"
	add_child(player)
	player.global_position = spawn.global_position if spawn else Vector3(-6, 0.1, 1)
	orion = OrionFollower.new()
	orion.name = "Orion"
	add_child(orion)
	orion.global_position = ospawn.global_position if ospawn else player.global_position + Vector3(-1, 1.5, 1)
	orion.target = player
	camera = CameraRig.new()
	camera.name = "Camera"
	camera.target = player
	add_child(camera)
	camera.make_current()
	player.camera = camera
	_build_ui()
	orion_ctl = OrionController.new()
	orion_ctl.name = "OrionCtl"
	add_child(orion_ctl)
	orion_ctl.setup(orion, player, camera, joystick)
	hud.attach_orion(orion_ctl)
	mission = MissaoMercado.new()
	mission.name = "Missao"
	add_child(mission)
	mission.setup(player, orion, hud, env_root)
	var rs: float = float(Settings.get_value("render_scale")) if Settings else 0.75
	perf.set_render_scale(rs)


func get_player() -> PlayerController:
	return player


func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.86, 0.76, 0.62)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.66, 0.8)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.fog_enabled = true
	e.fog_light_color = Color(0.93, 0.78, 0.6)
	e.fog_light_energy = 1.0
	e.fog_density = 0.0075
	e.fog_sun_scatter = 0.15
	e.fog_sky_affect = 0.0
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sol"
	sun.light_color = Color(1.0, 0.8, 0.6)
	sun.light_energy = 1.35
	sun.shadow_enabled = false  # sombras do cenário são assadas; personagens usam sombra-mancha
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, SUN_DIR, Vector3.UP)


func _apply_materials(root: Node) -> void:
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm: String = String(mi.name)
		if nm.begins_with("BK_"):
			var lm_path: String = LIGHTMAP_DIR + nm + ".png"
			var lm: Texture2D = load(lm_path) if ResourceLoader.exists(lm_path) else null
			for s in mi.mesh.get_surface_count():
				var bm := _baked_material(mi.mesh.surface_get_material(s), lm)
				bm.set_shader_parameter("occluder", nm != "BK_Chao")  # chão nunca some
				mi.set_surface_override_material(s, bm)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nm.begins_with("LUZ_"):
			var lm_mat := StandardMaterial3D.new()  # luz quente "acesa" (sem estourar no branco)
			lm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			lm_mat.albedo_color = Color(1.0, 0.7, 0.36) if nm == "LUZ_Mercado" else Color(1.0, 0.88, 0.6)
			mi.material_override = lm_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nm.begins_with("VG_"):
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, _foliage_material(mi.mesh.surface_get_material(s), float(SWAY.get(nm, 0.05))))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _albedo_of(src: Material) -> Array:
	var tex: Texture2D = null
	var col := Color.WHITE
	if src is BaseMaterial3D:
		tex = (src as BaseMaterial3D).albedo_texture
		col = (src as BaseMaterial3D).albedo_color
	if tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGB8)
		img.fill(Color.WHITE)
		tex = ImageTexture.create_from_image(img)
	return [tex, col]


func _baked_material(src: Material, lm: Texture2D) -> ShaderMaterial:
	var a: Array = _albedo_of(src)
	var m := ShaderMaterial.new()
	m.shader = BAKED
	m.set_shader_parameter("albedo_tex", a[0])
	m.set_shader_parameter("tint", a[1])
	if lm:
		m.set_shader_parameter("lightmap_tex", lm)
	else:
		push_warning("Lightmap ausente — usando branco")
		m.set_shader_parameter("lightmap_gain", 1.0)
	return m


func _foliage_material(src: Material, sway: float) -> ShaderMaterial:
	var a: Array = _albedo_of(src)
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE
	m.set_shader_parameter("albedo_tex", a[0])
	m.set_shader_parameter("sway", sway)
	return m


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	joystick = VirtualJoystick.new()
	joystick.name = "Joystick"
	ui.add_child(joystick)
	player.joystick = joystick
	hud = GameHUD.new()
	hud.name = "HUD"
	hud.player = player
	hud.camera = camera
	hud.map_features = [
		{"rect": Rect2(-30, -3.5, 60, 7), "color": Color(0.25, 0.25, 0.26)},
		{"rect": Rect2(-30, -6.5, 60, 3), "color": Color(0.62, 0.58, 0.5)},
		{"rect": Rect2(-30, 3.5, 60, 3), "color": Color(0.62, 0.58, 0.5)},
		{"rect": Rect2(-17, -14.5, 16, 8), "color": Color(0.78, 0.45, 0.3)},
		{"rect": Rect2(2.5, -13, 13, 6.5), "color": Color(0.85, 0.55, 0.35)},
	]
	ui.add_child(hud)
	perf = PerfPanel.new()
	perf.name = "PainelDesempenho"
	perf.position = Vector2(400, 52)
	perf.visible = false  # toque no FPS (topo) para abrir
	ui.add_child(perf)
	perf.render_scale_changed.connect(func(v: float) -> void:
		if Settings:
			Settings.data["render_scale"] = v
			Settings.save_settings())
	hud.perf = perf
