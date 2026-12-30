class_name SectorBuilder
extends RefCounted
## Monta UM setor do bairro (64 m × 64 m) a partir do BairroLayout: chão (asfalto, calçada com meio-fio, terra,
## areia), casario colonial (paredes, cornija, platibanda ou telhado de barro, portas e janelas com moldura,
## ruínas sem teto), vegetação e objetos (carros largados, coreto, posto, barracas, barcos).
##
## Custo baixo para o M34: as malhas do setor são COMBINADAS por material (≈ 10 chamadas de desenho por setor),
## luz do sol "pré-calculada" no vértice (shader baked_lit em modo vertex_lit, sem luz em tempo real) e colisão
## só com caixas. Usa as texturas pintadas da cena feita à mão para manter o mesmo estilo.
## TEMPORÁRIO (direção de arte): o casario procedural é provisório até os GLBs do bairro ficarem prontos.

const TEX := "res://assets/models/cena_teste/rua_colonial_%s.jpg"
const TEX_A := "res://assets/models/cena_teste/rua_colonial_%s.png"   ## com recorte alfa
const BAKED := preload("res://shaders/baked_lit.gdshader")
const FOLIAGE := preload("res://shaders/foliage.gdshader")
const DECAY_MASK := preload("res://assets/materials/decay_mask.png")
const SUN_TO := Vector3(-0.75, 0.53, 0.40)        ## direção PARA o sol (igual ao bake da cena feita à mão)
const FLOOR_H := 3.6
const SIDEWALK_Y := 0.15

## material -> [textura, surface_kind do baked_lit, metros por repetição, tint_luma, oclusor]
const MATS := {
	"asfalto": ["asfalto", 1, 4.0, false, false],
	"faixa": ["concreto", 7, 2.0, true, false],
	"calcada": ["calcada", 2, 2.5, false, false],
	"chao": ["chao_mato", 9, 5.0, false, false],
	"areia": ["terra_seca", 9, 5.0, true, false],
	"praca": ["calcada", 2, 3.0, true, false],
	"parede": ["reboco_branco", 3, 3.0, true, true],
	"concreto": ["concreto", 8, 2.5, true, true],
	"telhado": ["telhado_barro", 4, 2.0, false, true],
	"madeira": ["madeira_verde", 6, 1.5, true, true],
	"metal": ["ferrugem", 5, 1.5, true, true],
	"tronco": ["tronco_coqueiro", 6, 1.0, false, true],
	"copa": ["chao_mato", 9, 2.0, true, true],
}

static var _mat_cache: Dictionary = {}
static var _leaf_mat: ShaderMaterial = null

var layout: BairroLayout
var sector: Vector2i
var _st: Dictionary = {}          ## material -> SurfaceTool
var _body: StaticBody3D
var _leaves: SurfaceTool
var rng := RandomNumberGenerator.new()
var stats: Dictionary = {"buildings": 0, "props": 0, "shapes": 0}


static func build(p_layout: BairroLayout, s: Vector2i) -> Node3D:
	var b := SectorBuilder.new()
	b.layout = p_layout
	b.sector = s
	return b._build()


func _build() -> Node3D:
	var root := Node3D.new()
	root.name = "Setor_%d_%d" % [sector.x, sector.y]
	_body = StaticBody3D.new()
	_body.name = "Colisao"
	_body.collision_layer = 1
	_body.collision_mask = 0
	root.add_child(_body)
	rng.seed = hash(root.name)
	for g: Dictionary in layout.ground_in(sector):
		_ground(g)
	for b: Dictionary in layout.buildings_in(sector):
		_building(b)
		stats["buildings"] += 1
	for p: Dictionary in layout.props_in(sector):
		_prop(p)
		stats["props"] += 1
	var mi := MeshInstance3D.new()
	mi.name = "Malha"
	var mesh := ArrayMesh.new()
	for k: String in _st:
		var st: SurfaceTool = _st[k]
		st.index()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material(k))
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if _leaves:
		var lm := MeshInstance3D.new()
		lm.name = "Folhas"
		lm.mesh = _leaves.commit()
		lm.material_override = leaf_material()
		lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lm)
	root.set_meta("stats", stats)
	return root


# ------------------------------------------------------------------ materiais

static func material(key: String) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var d: Array = MATS[key]
	var m := ShaderMaterial.new()
	m.shader = BAKED
	var path := TEX % str(d[0])
	if ResourceLoader.exists(path):
		m.set_shader_parameter("albedo_tex", load(path))
	m.set_shader_parameter("decay_mask", DECAY_MASK)
	m.set_shader_parameter("surface_kind", int(d[1]))
	m.set_shader_parameter("vertex_lit", true)
	m.set_shader_parameter("tint_luma", bool(d[3]))
	m.set_shader_parameter("occluder", bool(d[4]))
	m.set_shader_parameter("cam_fade", 6.5 if bool(d[4]) else 0.0)
	m.set_shader_parameter("albedo_contrast", 0.85)
	_mat_cache[key] = m
	return m


static func leaf_material() -> ShaderMaterial:
	if _leaf_mat == null:
		_leaf_mat = ShaderMaterial.new()
		_leaf_mat.shader = FOLIAGE
		_leaf_mat.set_shader_parameter("albedo_tex", load(TEX_A % "folha_coqueiro"))
		_leaf_mat.set_shader_parameter("sway", 0.16)
	return _leaf_mat


func _tool(key: String) -> SurfaceTool:
	if not _st.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[key] = st
	return _st[key]


## Luz "assada" no vértice: sol (rampa), céu e escurecimento no pé das paredes (contato).
static func _light(n: Vector3, y: float, ao: float = 1.0) -> float:
	var sun := maxf(0.0, n.dot(SUN_TO.normalized()))
	var l := 0.34 + 0.3 * sun + (0.12 if n.y > 0.5 else 0.0)
	if n.y < 0.5:
		l *= lerpf(0.72, 1.0, clampf(y / 1.4, 0.0, 1.0))
	return clampf(l * ao, 0.0, 1.0)


## Quadrilátero a→b→c→d (normal = (b−a)×(c−a), para fora), UV em metros / repetição.
func _quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color = Color.WHITE, ao: float = 1.0) -> void:
	var st := _tool(key)
	var n := (b - a).cross(c - a).normalized()
	var tile := float((MATS[key] as Array)[2])
	var uv := func(p: Vector3) -> Vector2:
		if absf(n.y) > 0.7:
			return Vector2(p.x, p.z) / tile
		var u := p.x if absf(n.z) > absf(n.x) else p.z
		return Vector2(u, -p.y) / tile
	for v: Vector3 in [a, c, b, a, d, c]:   # Godot: frente = sentido horário
		st.set_normal(n)
		st.set_uv(uv.call(v))
		st.set_color(Color(col.r, col.g, col.b, _light(n, v.y, ao)))
		st.add_vertex(v)


func _tri(key: String, a: Vector3, b: Vector3, c: Vector3, col: Color = Color.WHITE) -> void:
	var st := _tool(key)
	var n := (b - a).cross(c - a).normalized()
	var tile := float((MATS[key] as Array)[2])
	for v: Vector3 in [a, c, b]:
		st.set_normal(n)
		var u := v.x if absf(n.z) > absf(n.x) else v.z
		st.set_uv(Vector2(u, -v.y) / tile if absf(n.y) < 0.7 else Vector2(v.x, v.z) / tile)
		st.set_color(Color(col.r, col.g, col.b, _light(n, v.y)))
		st.add_vertex(v)


## Caixa (sem a face de baixo). min/max em coordenadas do mundo.
func _box(key: String, mn: Vector3, mx: Vector3, col: Color = Color.WHITE, top: bool = true) -> void:
	var p := [Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z)]
	var q := [Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z)]
	_quad(key, p[1], p[0], q[0], q[1], col)   # -z
	_quad(key, p[3], p[2], q[2], q[3], col)   # +z
	_quad(key, p[0], p[3], q[3], q[0], col)   # -x
	_quad(key, p[2], p[1], q[1], q[2], col)   # +x
	if top:
		_quad(key, q[0], q[3], q[2], q[1], col)


## Caixa girada em volta do eixo Y (carros, bancos).
func _obox(key: String, c: Vector3, half: Vector3, rot: float, col: Color = Color.WHITE) -> void:
	var bas := Basis(Vector3.UP, rot)
	var pt := func(x: float, y: float, z: float) -> Vector3:
		return c + bas * Vector3(x * half.x, y * half.y, z * half.z)
	var p: Array = [pt.call(-1, -1, -1), pt.call(1, -1, -1), pt.call(1, -1, 1), pt.call(-1, -1, 1)]
	var q: Array = [pt.call(-1, 1, -1), pt.call(1, 1, -1), pt.call(1, 1, 1), pt.call(-1, 1, 1)]
	_quad(key, p[1], p[0], q[0], q[1], col)
	_quad(key, p[3], p[2], q[2], q[3], col)
	_quad(key, p[0], p[3], q[3], q[0], col)
	_quad(key, p[2], p[1], q[1], q[2], col)
	_quad(key, q[0], q[3], q[2], q[1], col)


func _collide_box(center: Vector3, size: Vector3, rot: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	cs.rotation.y = rot
	_body.add_child(cs)
	stats["shapes"] += 1


# ------------------------------------------------------------------ chão

func _ground(g: Dictionary) -> void:
	var r: Rect2 = g["rect"]
	var kind := str(g["kind"])
	var y := 0.0
	var key := kind
	var col := Color.WHITE
	match kind:
		"calcada":
			y = SIDEWALK_Y
		"chao":
			y = 0.01
		"praca":
			y = 0.04
			col = Color(0.95, 0.88, 0.74)
		"areia":
			y = 0.01
			col = Color(1.0, 0.9, 0.68)
	var a := Vector3(r.position.x, y, r.position.y)
	var b := Vector3(r.position.x, y, r.end.y)
	var c := Vector3(r.end.x, y, r.end.y)
	var d := Vector3(r.end.x, y, r.position.y)
	_quad(key, a, b, c, d, col)
	if kind == "calcada":
		# meio-fio: faces laterais de 15 cm (só onde encosta em asfalto/terra, o lado de cima não aparece mesmo)
		var lo := 0.0
		_quad("concreto", Vector3(r.position.x, lo, r.end.y), Vector3(r.end.x, lo, r.end.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), Color(0.85, 0.84, 0.8))
		_quad("concreto", Vector3(r.end.x, lo, r.position.y), Vector3(r.position.x, lo, r.position.y), Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Color(0.85, 0.84, 0.8))
		_quad("concreto", Vector3(r.position.x, lo, r.position.y), Vector3(r.position.x, lo, r.end.y), Vector3(r.position.x, y, r.end.y), Vector3(r.position.x, y, r.position.y), Color(0.85, 0.84, 0.8))
		_quad("concreto", Vector3(r.end.x, lo, r.end.y), Vector3(r.end.x, lo, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Color(0.85, 0.84, 0.8))
		_collide_box(Vector3(r.get_center().x, y * 0.5, r.get_center().y), Vector3(r.size.x, y, r.size.y))
	elif kind == "asfalto":
		# faixa amarela tracejada no meio (só nas ruas largas)
		var ew := bool(g.get("ew", true))
		var length := r.size.x if ew else r.size.y
		var mid := r.get_center()
		var start := r.position.x if ew else r.position.y
		var dash := 3.0
		var i := 0.0
		while i + dash < length:
			if int(floor((start + i) / 6.0)) % 2 == 0:
				var s0 := start + i
				var s1 := s0 + dash
				if ew and absf(mid.y - roundf(mid.y / 64.0) * 64.0) < 0.6 and r.size.y > 5.0:
					_quad("faixa", Vector3(s0, 0.012, mid.y - 0.08), Vector3(s0, 0.012, mid.y + 0.08), Vector3(s1, 0.012, mid.y + 0.08), Vector3(s1, 0.012, mid.y - 0.08), Color(0.95, 0.78, 0.25))
			i += dash


# ------------------------------------------------------------------ casario

func _building(b: Dictionary) -> void:
	var r: Rect2 = b["rect"]
	var style := str(b["style"])
	var h := float(b["h"])
	var wall: Color = b["wall"]
	var wood: Color = b["wood"]
	var lr := RandomNumberGenerator.new()
	lr.seed = int(b.get("seed", 1))
	var y0 := 0.0
	var mn := Vector3(r.position.x, y0, r.position.y)
	var mx := Vector3(r.end.x, y0 + h, r.end.y)
	if style == "galpao":
		wall = Color(0.78, 0.76, 0.72)
		h = 7.0
		mx.y = h
	if style == "ruina":
		_ruin(r, h, wall, lr)
		_collide_box(Vector3(r.get_center().x, h * 0.5, r.get_center().y), Vector3(r.size.x, h, r.size.y))
		return
	_box("parede" if style != "galpao" else "concreto", mn, mx, wall, false)
	if bool(b["roofless"]) or str(b["roof"]) == "platibanda":
		# laje: concreto escuro e manchado (não ofusca quando a câmera passa por cima)
		_quad("concreto", Vector3(mn.x, mx.y, mn.z), Vector3(mn.x, mx.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mx.y, mn.z), Color(0.4, 0.38, 0.35))
	_collide_box(Vector3(r.get_center().x, h * 0.5, r.get_center().y), Vector3(r.size.x, h, r.size.y))
	# rodapé escuro e cornija entre andares (moldura colonial)
	var trim := wall.lightened(0.35)
	_band(r, 0.0, 0.55, wall.darkened(0.35), 0.03)
	for f in range(1, int(b["floors"])):
		_band(r, FLOOR_H * f - 0.12, FLOOR_H * f + 0.12, trim, 0.12)
	if style == "igreja":
		_church(r, h, wall, wood)
		return
	if bool(b["roofless"]):
		pass
	elif str(b["roof"]) == "platibanda":
		_band(r, h, h + 0.9, wall, 0.0)               # platibanda (esconde o telhado)
		_band(r, h + 0.9, h + 1.05, trim, 0.1)
	else:
		_band(r, h - 0.25, h, trim, 0.15)
		_hip_roof(r.grow(0.45), h, 1.6 if style != "galpao" else 1.2, Color(0.95, 0.85, 0.8) if style != "galpao" else Color(0.7, 0.6, 0.55), "telhado" if style != "galpao" else "metal")
	_facade(r, b["front"] as Vector2, int(b["floors"]), wall, wood, lr, style)


## Faixa em volta do prédio entre y0 e y1, saindo `out` metros das paredes.
func _band(r: Rect2, y0: float, y1: float, col: Color, out: float) -> void:
	var g := r.grow(out)
	_box("parede", Vector3(g.position.x, y0, g.position.y), Vector3(g.end.x, y1, g.end.y), col, out > 0.05)


## Telhado de quatro águas (barro), cumeeira ao longo do lado maior.
func _hip_roof(r: Rect2, y: float, rise: float, col: Color, key: String) -> void:
	var c := r.get_center()
	var top := y + rise
	var a := Vector3(r.position.x, y, r.position.y)
	var b := Vector3(r.end.x, y, r.position.y)
	var cc := Vector3(r.end.x, y, r.end.y)
	var d := Vector3(r.position.x, y, r.end.y)
	if r.size.x >= r.size.y:
		var inset := r.size.y * 0.5
		var r0 := Vector3(r.position.x + inset, top, c.y)
		var r1 := Vector3(r.end.x - inset, top, c.y)
		_quad(key, b, a, r0, r1, col)     # água norte (-z)
		_quad(key, d, cc, r1, r0, col)    # água sul (+z)
		_tri(key, a, d, r0, col)          # oeste
		_tri(key, cc, b, r1, col)         # leste
	else:
		var inset := r.size.x * 0.5
		var r0 := Vector3(c.x, top, r.position.y + inset)
		var r1 := Vector3(c.x, top, r.end.y - inset)
		_quad(key, a, d, r1, r0, col)     # oeste
		_quad(key, cc, b, r0, r1, col)    # leste
		_tri(key, b, a, r0, col)          # norte
		_tri(key, d, cc, r1, col)         # sul


## Portas e janelas na fachada voltada para a rua (moldura clara + folhas de madeira).
func _facade(r: Rect2, front: Vector2, floors: int, wall: Color, wood: Color, lr: RandomNumberGenerator, style: String) -> void:
	var along_x := absf(front.y) > 0.5
	var width := r.size.x if along_x else r.size.y
	var n := int(floor(width / 2.6))
	if n < 1:
		return
	var step := width / n
	var door_i := lr.randi_range(0, n - 1)
	var frame := wall.lightened(0.45)
	for f in floors:
		for i in n:
			var t := (i + 0.5) * step
			var is_door := f == 0 and i == door_i
			var w := 1.15 if is_door else 0.95
			var y0 := 0.15 if is_door else FLOOR_H * f + 1.0
			var y1 := FLOOR_H * f + (2.45 if is_door else 2.55)
			if style == "galpao":
				if f > 0 or (i != door_i and i % 2 == 1):
					continue
				w = 1.8 if is_door else 1.2
				y1 = 3.4 if is_door else 4.8
				y0 = 0.15 if is_door else 3.4
			var boarded := lr.randf() < 0.25
			var c := wood if not boarded else Color(0.55, 0.45, 0.35)
			if lr.randf() < 0.15 and not is_door:
				c = Color(0.07, 0.07, 0.08)      # janela arrombada: buraco escuro
			_opening(r, front, t, w, y0, y1, frame, c)


func _opening(r: Rect2, front: Vector2, t: float, w: float, y0: float, y1: float, frame: Color, col: Color) -> void:
	var off := 0.04
	var fr := 0.14
	var p0: Vector3
	var dir: Vector3       # ao longo da fachada
	var nrm := Vector3(front.x, 0, front.y)
	if front.y < -0.5:
		p0 = Vector3(r.position.x + t, 0, r.position.y)
		dir = Vector3(-1, 0, 0)
	elif front.y > 0.5:
		p0 = Vector3(r.position.x + t, 0, r.end.y)
		dir = Vector3(1, 0, 0)
	elif front.x < -0.5:
		p0 = Vector3(r.position.x, 0, r.position.y + t)
		dir = Vector3(0, 0, 1)
	else:
		p0 = Vector3(r.end.x, 0, r.position.y + t)
		dir = Vector3(0, 0, -1)
	var hw := w * 0.5
	var quad := func(key: String, h2: float, ya: float, yb: float, o: float, c: Color) -> void:
		var a := p0 + nrm * o - dir * h2 + Vector3.UP * ya
		var b := p0 + nrm * o + dir * h2 + Vector3.UP * ya
		_quad(key, a, b, b + Vector3.UP * (yb - ya), a + Vector3.UP * (yb - ya), c)
	quad.call("parede", hw + fr, y0 - fr * 0.6, y1 + fr, off, frame)
	quad.call("madeira", hw, y0, y1, off + 0.02, col)


## Ruína: paredes com alturas diferentes, sem teto, entulho no meio.
func _ruin(r: Rect2, h: float, wall: Color, lr: RandomNumberGenerator) -> void:
	var t := 0.25
	var hs: Array = []
	for i in 4:
		hs.append(maxf(1.2, h - lr.randf_range(0.0, 2.4)))
	_box("parede", Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, hs[0], r.position.y + t), wall)
	_box("parede", Vector3(r.position.x, 0, r.end.y - t), Vector3(r.end.x, hs[1], r.end.y), wall)
	_box("parede", Vector3(r.position.x, 0, r.position.y), Vector3(r.position.x + t, hs[2], r.end.y), wall)
	_box("parede", Vector3(r.end.x - t, 0, r.position.y), Vector3(r.end.x, hs[3], r.end.y), wall)
	for i in 6:
		var c := Vector3(lr.randf_range(r.position.x + 1, r.end.x - 1), 0.25, lr.randf_range(r.position.y + 1, r.end.y - 1))
		_obox("concreto", c, Vector3(lr.randf_range(0.4, 1.1), lr.randf_range(0.2, 0.5), lr.randf_range(0.3, 0.8)), lr.randf() * TAU, Color(0.8, 0.74, 0.66))


func _church(r: Rect2, h: float, wall: Color, wood: Color) -> void:
	# nave com telhado de duas águas + torre na frente
	_hip_roof(r.grow(0.5), h, 3.2, Color(0.95, 0.85, 0.8), "telhado")
	var tw := 6.0
	var c := r.get_center()
	var t0 := Vector3(c.x - tw * 0.5, 0, r.position.y - 3.0)
	_box("parede", t0, t0 + Vector3(tw, h + 9.0, 6.0), wall)
	_box("parede", t0 + Vector3(-0.15, h + 9.0, -0.15), t0 + Vector3(tw + 0.15, h + 9.4, 6.15), wall.lightened(0.4))
	_hip_roof(Rect2(t0.x, t0.z, tw, 6.0), h + 9.4, 4.0, Color(0.9, 0.85, 0.85), "telhado")
	_collide_box(t0 + Vector3(tw * 0.5, (h + 9.0) * 0.5, 3.0), Vector3(tw, h + 9.0, 6.0))
	_opening(Rect2(t0.x, t0.z, tw, 6.0), Vector2(0, -1), tw * 0.5, 2.0, 0.15, 3.6, wall.lightened(0.5), wood)
	_opening(Rect2(t0.x, t0.z, tw, 6.0), Vector2(0, -1), tw * 0.5, 1.2, h + 5.0, h + 7.5, wall.lightened(0.5), Color(0.08, 0.08, 0.1))


# ------------------------------------------------------------------ objetos

func _prop(p: Dictionary) -> void:
	var pos: Vector3 = p["pos"]
	var rot := float(p["rot"])
	match str(p["kind"]):
		"arvore":
			_tree(pos, rot)
		"coqueiro":
			_palm(pos, rot)
		"carro":
			_car(pos, rot)
		"banco":
			_obox("madeira", pos + Vector3(0, 0.45, 0), Vector3(0.9, 0.06, 0.22), rot, Color(0.55, 0.38, 0.25))
			_obox("concreto", pos + Vector3(0, 0.22, 0), Vector3(0.75, 0.22, 0.15), rot, Color(0.8, 0.78, 0.74))
		"coreto":
			_coreto(pos)
		"bomba":
			_obox("metal", pos + Vector3(0, 0.8, 0), Vector3(0.4, 0.8, 0.3), rot, Color(0.85, 0.35, 0.25))
			_collide_box(pos + Vector3(0, 0.8, 0), Vector3(0.8, 1.6, 0.6), rot)
		"cobertura_posto":
			for dx: float in [-6.0, 6.0]:
				_box("concreto", pos + Vector3(dx - 0.25, 0, -0.25), pos + Vector3(dx + 0.25, 4.6, 0.25), Color(0.9, 0.9, 0.86))
				_collide_box(pos + Vector3(dx, 2.3, 0), Vector3(0.5, 4.6, 0.5))
			_box("metal", pos + Vector3(-8.5, 4.6, -4.0), pos + Vector3(8.5, 5.3, 4.0), Color(0.92, 0.9, 0.85))
		"barraca":
			var b := Basis(Vector3.UP, rot)
			var a := pos + b * Vector3(-1.2, 0, -1.4)
			var c := pos + b * Vector3(1.2, 0, -1.4)
			var d := pos + b * Vector3(1.2, 0, 1.4)
			var e := pos + b * Vector3(-1.2, 0, 1.4)
			var t0 := pos + b * Vector3(0, 1.6, -1.4)
			var t1 := pos + b * Vector3(0, 1.6, 1.4)
			var col := Color(0.55, 0.6, 0.42)
			_quad("madeira", d, c, t0, t1, col)
			_quad("madeira", a, e, t1, t0, col)
			_tri("madeira", c, a, t0, col.darkened(0.1))
			_tri("madeira", e, d, t1, col.darkened(0.1))
			_collide_box(pos + Vector3(0, 0.8, 0), Vector3(2.4, 1.6, 2.8), rot)
		"fogueira":
			for i in 5:
				_obox("madeira", pos + Vector3(0, 0.12, 0), Vector3(0.6, 0.06, 0.07), TAU * i / 5.0, Color(0.3, 0.2, 0.15))
		"barricada":
			for k in 3:
				_obox("concreto", pos + Vector3((k - 1) * 2.1, 0.45, 0), Vector3(1.0, 0.45, 0.3), 0.0, Color(0.85, 0.83, 0.78))
			_collide_box(pos + Vector3(0, 0.45, 0), Vector3(6.3, 0.9, 0.6))
		"traves":
			var b := Basis(Vector3.UP, rot)
			for dz: float in [-3.6, 3.6]:
				_obox("concreto", pos + b * Vector3(0, 1.2, dz), Vector3(0.07, 1.2, 0.07), rot, Color.WHITE)
			_obox("concreto", pos + Vector3(0, 2.4, 0), Vector3(0.07, 0.07, 3.6), rot, Color.WHITE)
		"barco":
			_obox("madeira", pos + Vector3(0, 0.35, 0), Vector3(0.9, 0.35, 2.6), rot, Color(0.35, 0.55, 0.75))
			_obox("madeira", pos + Vector3(0, 0.72, 0), Vector3(0.95, 0.04, 2.7), rot, Color(0.9, 0.86, 0.7))
			_collide_box(pos + Vector3(0, 0.4, 0), Vector3(1.8, 0.8, 5.2), rot)


func _tree(pos: Vector3, rot: float) -> void:
	_obox("tronco", pos + Vector3(0, 1.4, 0), Vector3(0.18, 1.4, 0.18), rot, Color(0.75, 0.62, 0.5))
	_collide_box(pos + Vector3(0, 1.2, 0), Vector3(0.4, 2.4, 0.4))
	var lr := RandomNumberGenerator.new()
	lr.seed = int(pos.x * 13.0) ^ int(pos.z * 7.0)
	var green := Color(0.45, 0.7, 0.3).lerp(Color(0.6, 0.75, 0.32), lr.randf())
	for i in 4:
		var c := pos + Vector3(lr.randf_range(-1.0, 1.0), 3.2 + lr.randf_range(0.0, 1.2), lr.randf_range(-1.0, 1.0))
		_blob(c, lr.randf_range(1.2, 1.9), green.darkened(lr.randf_range(0.0, 0.2)))


## Copa "pintada": octaedro esticado (poucos vértices, lê bem com a luz de rampa).
func _blob(c: Vector3, r: float, col: Color) -> void:
	var top := c + Vector3(0, r * 0.8, 0)
	var bot := c - Vector3(0, r * 0.55, 0)
	var ring: Array = []
	for i in 6:
		var a := TAU * i / 6.0
		ring.append(c + Vector3(cos(a) * r, 0, sin(a) * r))
	for i in 6:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 6]
		_tri("copa", b, a, top, col)
		_tri("copa", a, b, bot, col.darkened(0.15))


func _palm(pos: Vector3, rot: float) -> void:
	var lean := Vector3(cos(rot), 0, sin(rot)) * 0.9
	var segs := 5
	var hgt := 7.0
	for i in segs:
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		var c0 := pos + lean * t0 * t0 + Vector3(0, hgt * t0, 0)
		var c1 := pos + lean * t1 * t1 + Vector3(0, hgt * t1, 0)
		var rr := 0.2 - 0.06 * t0
		for k in 4:
			var a0 := TAU * k / 4.0 + PI * 0.25
			var a1 := TAU * (k + 1) / 4.0 + PI * 0.25
			var o0 := Vector3(cos(a0), 0, sin(a0)) * rr
			var o1 := Vector3(cos(a1), 0, sin(a1)) * rr
			_quad("tronco", c0 + o1, c0 + o0, c1 + o0 * 0.9, c1 + o1 * 0.9, Color(0.9, 0.82, 0.7))
	_collide_box(pos + Vector3(0, 1.2, 0), Vector3(0.45, 2.4, 0.45))
	# folhas: quads com a textura de folha de coqueiro (alfa), caindo em arco
	if _leaves == null:
		_leaves = SurfaceTool.new()
		_leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown := pos + lean + Vector3(0, hgt, 0)
	for i in 8:
		var a := TAU * i / 8.0 + rot
		var d := Vector3(cos(a), 0, sin(a))
		var side := d.cross(Vector3.UP) * 0.55
		var tip := crown + d * 3.2 + Vector3(0, -1.3, 0)
		var mid := crown + d * 1.6 + Vector3(0, 0.35, 0)
		var pts := [crown - side * 0.3, crown + side * 0.3, mid + side, mid - side, tip + side * 0.4, tip - side * 0.4]
		var uvs := [Vector2(0.35, 1.0), Vector2(0.65, 1.0), Vector2(1.0, 0.5), Vector2(0.0, 0.5), Vector2(0.7, 0.0), Vector2(0.3, 0.0)]
		for tri: Array in [[0, 1, 2], [0, 2, 3], [3, 2, 4], [3, 4, 5]]:
			for idx: int in tri:
				_leaves.set_normal(Vector3.UP)
				_leaves.set_uv(uvs[idx])
				_leaves.add_vertex(pts[idx])


func _car(pos: Vector3, rot: float) -> void:
	var lr := RandomNumberGenerator.new()
	lr.seed = int(pos.x * 31.0) ^ int(pos.z * 17.0)
	var cols := [Color(0.75, 0.25, 0.2), Color(0.3, 0.45, 0.65), Color(0.85, 0.82, 0.75), Color(0.35, 0.5, 0.35), Color(0.8, 0.65, 0.3)]
	var col: Color = cols[lr.randi_range(0, cols.size() - 1)]
	_obox("metal", pos + Vector3(0, 0.55, 0), Vector3(0.9, 0.35, 2.1), rot, col)
	var cab := pos + Basis(Vector3.UP, rot) * Vector3(0, 0, -0.2)
	_obox("metal", cab + Vector3(0, 1.12, 0), Vector3(0.8, 0.25, 1.05), rot, col.darkened(0.15))
	for sx: float in [-0.82, 0.82]:
		for sz: float in [-1.35, 1.35]:
			_obox("concreto", pos + Basis(Vector3.UP, rot) * Vector3(sx, 0.28, sz), Vector3(0.1, 0.28, 0.28), rot, Color(0.18, 0.18, 0.2))
	_collide_box(pos + Vector3(0, 0.7, 0), Vector3(1.8, 1.4, 4.2), rot)


func _coreto(pos: Vector3) -> void:
	_box("concreto", pos + Vector3(-3.5, 0, -3.5), pos + Vector3(3.5, 0.6, 3.5), Color(0.92, 0.88, 0.8))
	_collide_box(pos + Vector3(0, 0.3, 0), Vector3(7, 0.6, 7))
	for dx: float in [-3.0, 3.0]:
		for dz: float in [-3.0, 3.0]:
			_box("parede", pos + Vector3(dx - 0.15, 0.6, dz - 0.15), pos + Vector3(dx + 0.15, 3.6, dz + 0.15), Color(0.95, 0.95, 0.9))
	_hip_roof(Rect2(pos.x - 3.8, pos.z - 3.8, 7.6, 7.6), 3.6, 2.0, Color(0.85, 0.7, 0.65), "telhado")
