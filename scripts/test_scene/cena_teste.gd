extends Node3D
## CENA DE TESTE (LAB 01): rua colonial fictícia abandonada, fim de tarde.
## - Cenário GLB com iluminação pré-calculada (lightmaps do Cycles) → shader baked_lit.
## - Vegetação com shader foliage (vento). Personagens: luz direcional sem sombra + sombra-mancha.
## - Protagonista com joystick virtual, Orion seguindo, painel de FPS/tempo de frame.

const ENV_SCENE := "res://assets/models/cena_teste/rua_colonial.glb"
const LIGHTMAP_DIR := "res://assets/models/cena_teste/lightmaps/"
const BAKED := preload("res://shaders/baked_lit.gdshader")
const FOLIAGE := preload("res://shaders/foliage.gdshader")
const DECAY_MASK := preload("res://assets/materials/decay_mask.png")
## Tipo de superfície do shader baked_lit (desgaste) por nome de material do GLB: [tipo, contraste do albedo].
const SURFACE_KINDS := {
	"asfalto": [1, 1.0], "faixa_amarela": [7, 1.0], "calcada": [2, 1.0], "meio_fio": [8, 0.8],
	"chao_mato": [9, 0.9], "terra_seca": [9, 0.9], "reboco_amarelo": [3, 1.0], "reboco_branco": [3, 1.0],
	"reboco_verde": [3, 1.0], "tinta_azul": [3, 1.0], "madeira_verde": [6, 1.0], "madeira_azul": [6, 1.0],
	"telhado_barro": [4, 1.0], "ferrugem": [5, 1.0], "concreto": [8, 1.0], "listras_alerta": [5, 0.8],
	"madeira_velha": [6, 1.0], "ferro_verde": [5, 1.0], "placa_mercado": [8, 1.0], "tronco_coqueiro": [6, 1.0],
}
## Direção do sol usada no bake (Blender → Godot): mantém personagens coerentes com as sombras.
const SUN_DIR := Vector3(0.75, -0.53, -0.40)
## Texturas realistas já trazem o próprio desgaste: a máscara do shader entra mais leve.
const DECAY := {3: 0.45, 4: 0.6, 5: 0.4, 6: 0.3, 8: 0.6, 2: 0.55, 1: 0.8}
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
var debris: DebrisScatter
var combat: PlayerCombat
var spawner: EnemySpawner
var streamer: WorldStreamer
var horizon: Node3D
var environment: Environment
var indoor: bool = false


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
	_build_debris()
	_build_horizon()
	_build_world()
	_build_street_props()
	_build_ui()
	orion_ctl = OrionController.new()
	orion_ctl.name = "OrionCtl"
	add_child(orion_ctl)
	orion_ctl.setup(orion, player, camera, joystick)
	hud.attach_orion(orion_ctl)
	combat = PlayerCombat.new()
	combat.name = "Combate"
	add_child(combat)
	combat.setup(player, hud)
	hud.combat = combat
	combat.respawn_point = func() -> Vector3:
		if mission and mission.defense and mission.defense.active:
			return MissaoMercado.SETTLE_POS + Vector3(0, 0.1, 0)
		if Game.settlement.has(MissaoMercado.SETTLEMENT_ID):
			return MissaoMercado.SETTLE_POS + Vector3(0, 0.1, 0)
		return Vector3(-6, 0.3, 1)
	mission = MissaoMercado.new()
	mission.name = "Missao"
	add_child(mission)
	mission.setup(player, orion, hud, env_root)
	_build_enemies()
	# visual estilizado (rampa pintada + contorno de luz) em personagens e objetos da missão
	Stylize.apply_tree(player, 0.75, 0.2)
	Stylize.apply_tree(orion, 0.35, 0.0)
	Stylize.apply_tree(mission, 0.25, 0.3)
	var rs: float = float(Settings.get_value("render_scale")) if Settings else 0.75
	perf.set_render_scale(rs)
	# bordas suavizadas só no computador até medir no celular (memória e estabilidade no Galaxy A14)
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if OS.has_feature("mobile") else Viewport.MSAA_2X
	if CaixaPreta.modo_seguro:
		environment.glow_enabled = false
	CaixaPreta.marca("cena pronta")
	if Game.get_flag("abertura_pendente"):
		_start_story()


## Jogo novo pelo menu: abertura de cinema, depois o tutorial. Carregar um save pula a abertura.
func _start_story() -> void:
	var cine := Cinema.new()
	cine.name = "Cinema"
	add_child(cine)
	mission.cine = cine
	var guide := TutorialGuide.new()
	guide.name = "Tutorial"
	guide.player = player
	guide.hud = hud
	guide.combat = combat
	hud.get_parent().add_child(guide)
	mission.guide = guide
	if Game.get_flag("abertura_vista"):
		hud.set_stage(3 if Game.get_flag("mercado_aberto") else 2)
		return
	hud.set_stage(0)
	var ab := Abertura.new()
	ab.name = "Abertura"
	add_child(ab)
	ab.finished.connect(guide.start)
	ab.play(self, cine)


func get_player() -> PlayerController:
	return player


func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	# Céu tropical (a câmera mais baixa mostra o horizonte, como na referência do proprietário).
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.5, 0.86)
	sky_mat.sky_horizon_color = Color(0.78, 0.86, 0.93)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.45, 0.42, 0.36)
	sky_mat.ground_horizon_color = Color(0.78, 0.84, 0.88)
	sky_mat.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.66, 0.8)
	e.ambient_light_energy = 0.55
	# Cor de cinema: curva fílmica, brilho nas luzes quentes e um pouco mais de contraste.
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.05
	e.tonemap_white = 4.0
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_strength = 0.9
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 0.95
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.1
	e.adjustment_saturation = 1.12
	e.fog_enabled = true
	e.fog_light_color = Color(0.74, 0.82, 0.9)
	e.fog_light_energy = 1.0
	e.fog_density = 0.0036
	e.fog_sun_scatter = 0.15
	e.fog_sky_affect = 0.0
	we.environment = e
	environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sol"
	sun.light_color = Color(1.0, 0.86, 0.7)
	sun.light_energy = 1.25
	sun.shadow_enabled = false  # sombras do cenário são assadas; personagens usam sombra-mancha
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, SUN_DIR, Vector3.UP)


## Dentro do Mercado: fundo escuro, sem céu nem névoa; os personagens perdem o sol. `lit` = lâmpadas acesas.
func set_indoor(inside: bool, lit: bool = false) -> void:
	indoor = inside
	environment.background_mode = Environment.BG_COLOR if inside else Environment.BG_SKY
	environment.background_color = Color(0.012, 0.011, 0.012)
	environment.fog_enabled = not inside
	environment.adjustment_contrast = 1.06 if inside else 1.08
	RenderingServer.global_shader_parameter_set("mdw_ambient", (0.62 if lit else 0.34) if inside else 1.0)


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
				bm.set_shader_parameter("cam_fade", 0.0 if nm == "BK_Chao" else 4.5)  # coqueiro/quina colada na câmera some
				mi.set_surface_override_material(s, bm)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nm.begins_with("LUZ_"):
			var lm_mat := StandardMaterial3D.new()  # luz quente "acesa" (sem estourar no branco)
			lm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			lm_mat.albedo_color = Color(1.0, 0.7, 0.36) if nm == "LUZ_Mercado" else Color(1.0, 0.88, 0.6)
			mi.material_override = lm_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nm.begins_with("DIN_"):   # porta e tábuas do Mercado (a missão anima)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Stylize.apply_mesh(mi, 0.0, 0.0)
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


## LAB 04: inimigos da Vila do Trapiche (longe do começo; o mercado é zona segura).
func _build_enemies() -> void:
	spawner = EnemySpawner.new()
	spawner.name = "Inimigos"
	spawner.target = player
	spawner.spawns = [
		{"id": "silente_calcada", "type": "silente", "pos": Vector3(4.6, 0.2, -5.0)},
		{"id": "silente_oeste_1", "type": "silente", "pos": Vector3(-22, 0.2, -1.0), "patrol": [Vector3(-22, 0, -1), Vector3(-16, 0, 2), Vector3(-25, 0, 2.5)]},
		{"id": "silente_oeste_2", "type": "silente", "pos": Vector3(-26, 0.2, -4.6)},
		{"id": "corredor_leste", "type": "corredor", "pos": Vector3(23, 0.2, 1.5), "patrol": [Vector3(23, 0, 1.5), Vector3(17, 0, -1.5)]},
		{"id": "saqueador_leste", "type": "saqueador", "pos": Vector3(27, 0.2, -4.4)},
		{"id": "drone_rua", "type": "drone", "pos": Vector3(15, 2.6, 4.0), "patrol": [Vector3(15, 2.6, 4), Vector3(-5, 2.6, 4), Vector3(-5, 2.6, -2)]},
		{"id": "brutamontes_beco", "type": "brutamontes", "pos": Vector3(-27, 0.2, 5.0)},
	]
	add_child(spawner)


## Cidade ao fundo e mar (assets/models/cena_teste/horizonte.glb): só cenário, sem colisão nem sombra.
func _build_horizon() -> void:
	var h: Node3D = (load("res://assets/models/cena_teste/horizonte.glb") as PackedScene).instantiate()
	h.name = "Horizonte"
	horizon = h
	add_child(h)
	Stylize.apply_tree(h, 0.12, 0.0)
	for m in h.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Mundo semiaberto (bloco 1): o bairro em setores de 64 m em volta da Vila do Trapiche, sem tela de carregamento.
## A cidade de fundo antiga sai (agora as ruas de verdade continuam até o horizonte, atrás da névoa).
func _build_world() -> void:
	if not WorldStreamer.enabled:
		return
	streamer = WorldStreamer.new()
	streamer.name = "Bairro"
	streamer.target = player
	add_child(streamer)
	if horizon:
		horizon.visible = false


## Peças de rua da referência (assets/models/props/rua.glb): barreiras de concreto (com colisão), cones e placa verde.
const STREET_PROPS := [
	["Barreira", Vector3(13.2, 0, 2.6), 0.25], ["Barreira", Vector3(15.1, 0, 3.3), 0.45],
	["Barreira", Vector3(-9.5, 0, -2.6), -0.1],
	["Cone", Vector3(11.4, 0, 2.0), 0.0], ["Cone", Vector3(11.9, 0, 3.4), 0.3], ["Cone", Vector3(16.6, 0, 1.6), 0.0],
	["Cone", Vector3(-7.8, 0, -2.2), 0.0], ["Cone", Vector3(-11.2, 0, -1.8), 0.0],
	["Placa", Vector3(1.5, 0, -4.4), 0.0],
]
const SIGN_TEXT := ["Centro", "Porto", "Mercado Público"]

func _build_street_props() -> void:
	var src: Node = (load("res://assets/models/props/rua.glb") as PackedScene).instantiate()
	var holder := Node3D.new()
	holder.name = "PropsRua"
	add_child(holder)
	for e: Array in STREET_PROPS:
		var nm: String = e[0]
		var mesh_src := src.find_child(nm, true, false) as MeshInstance3D
		if mesh_src == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh_src.mesh
		mi.name = nm
		var body := StaticBody3D.new()
		body.position = e[1]
		body.rotation.y = e[2]
		holder.add_child(body)
		body.add_child(mi)
		Stylize.apply_tree(mi, 0.2, 0.3)
		if nm == "Barreira":
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(2.0, 0.8, 0.6)
			cs.shape = bs
			cs.position.y = 0.4
			body.add_child(cs)
		elif nm == "Placa":
			for i in SIGN_TEXT.size():
				var l := Label3D.new()
				l.text = SIGN_TEXT[i]
				l.font_size = 52
				l.pixel_size = 0.004
				l.outline_size = 0
				l.modulate = Color(0.96, 0.96, 0.92)
				l.position = Vector3(1.03, 3.45 - i * 0.42, 0.045)
				l.shaded = false
				body.add_child(l)
		else:
			body.collision_layer = 0
	src.free()


## Entulho e poças: rua abandonada há anos (assets/models/props/entulho.glb).
func _build_debris() -> void:
	debris = DebrisScatter.new()
	debris.name = "Entulho"
	var keep: Array = [[MissaoMercado.ORION_REST, 1.4], [MissaoMercado.GEN_POS, 1.6], [MissaoMercado.PANEL_POS, 1.3],
		[Vector3(-6, 0, 1), 1.5], [Vector3(7.5, 0, 2.15), 2.4]]
	for pid: String in MissaoMercado.PICKUPS:
		keep.append([MissaoMercado.PICKUPS[pid]["pos"], 1.0])
	debris.exclude = keep
	var gutter := {"Folhas": 5.0, "Papel": 3.0, "Jornal": 2.0, "Lata": 1.5, "Garrafa": 1.0, "Pedra_B": 1.5, "Galho": 1.0}
	var wall_base := {"Tijolo": 4.0, "Tijolo_Meio": 3.0, "Reboco_Caido": 4.0, "Pedra_A": 2.0, "Concreto_Quebrado": 1.0, "Folhas": 2.0, "Tabua": 1.0, "Saco_Lixo": 0.8}
	var walk := {"Folhas": 3.0, "Papel": 1.5, "Pedra_B": 1.5, "Tijolo_Meio": 1.0, "Galho": 1.0, "Saco_Lixo": 0.6, "Garrafa": 0.6, "Lata": 0.6}
	var road := {"Tijolo_Meio": 0.8, "Folhas": 3.0, "Pedra_B": 0.8, "Papel": 1.0, "Galho": 0.6, "Pneu": 0.15, "Lixeira_Tombada": 0.1, "Saco_Lixo": 0.3}
	var rubble := {"Pedra_A": 4.0, "Concreto_Quebrado": 2.0, "Tijolo": 3.0, "Tijolo_Meio": 2.0, "Reboco_Caido": 3.0, "Tabua": 0.7, "Pedra_B": 2.0}
	debris.zones = [
		{"rect": Rect2(-28, -3.75, 56, 0.6), "count": 60, "items": gutter, "scale": 1.0},
		{"rect": Rect2(-28, 3.15, 56, 0.6), "count": 60, "items": gutter, "scale": 1.0},
		{"rect": Rect2(-28, -6.4, 56, 0.9), "count": 46, "items": wall_base, "tilt": 0.3, "scale": 1.05},
		{"rect": Rect2(-26, -6.2, 52, 0.5), "count": 9, "piles": 9, "radius": 0.75, "items": rubble, "tilt": 0.5, "scale": 1.4},
		{"rect": Rect2(-28, -5.5, 56, 1.7), "count": 30, "items": walk, "scale": 1.0},
		{"rect": Rect2(-28, 3.8, 56, 2.6), "count": 34, "items": walk, "scale": 1.0},
		{"rect": Rect2(-28, -3.0, 56, 6.0), "count": 26, "items": road, "scale": 1.0},
	]
	debris.puddle_rect = Rect2(-30, -3.5, 60, 7)
	add_child(debris)


func _baked_material(src: Material, lm: Texture2D) -> ShaderMaterial:
	var a: Array = _albedo_of(src)
	var m := ShaderMaterial.new()
	m.shader = BAKED
	m.set_shader_parameter("albedo_tex", a[0])
	m.set_shader_parameter("tint", a[1])
	m.set_shader_parameter("decay_mask", DECAY_MASK)
	var kind: Array = SURFACE_KINDS.get(String(src.resource_name) if src else "", [0, 1.0])
	m.set_shader_parameter("surface_kind", int(kind[0]))
	m.set_shader_parameter("albedo_contrast", 1.0)
	m.set_shader_parameter("decay", float(DECAY.get(int(kind[0]), 1.0)))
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
	if streamer:
		hud.map_provider = streamer.map_features
		streamer.area_changed.connect(func(street: String, poi: String) -> void:
			var t := poi if poi != "" else street
			if t != "" and t != hud.region_name:
				hud.set_region(t))
