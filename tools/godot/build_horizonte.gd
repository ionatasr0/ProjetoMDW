extends SceneTree
## Gera assets/models/cena_teste/horizonte.glb: a cidade em volta da cena de teste, vista ao fundo pela câmera
## (referência do proprietário, assets/concept/referencia_hud_rua.png). A rua continua, fileiras de casarões
## coloniais de 1–2 andares com telhado de barro, janelas, aparelhos de ar e trepadeiras, uma torre de igreja
## fictícia, postes, coqueiros e o mar no horizonte. Tudo em vertex color e poucas malhas (1 desenho para a
## cidade, 1 para o mar) para pesar pouco no celular. Não tem colisão: é só cenário de fundo.
## Rodar: godot --headless --path . -s res://tools/godot/build_horizonte.gd

const OUT := "res://assets/models/cena_teste/horizonte.glb"
const WALLS := [Color(0.93, 0.78, 0.42), Color(0.92, 0.9, 0.82), Color(0.55, 0.74, 0.6), Color(0.45, 0.62, 0.82),
	Color(0.93, 0.66, 0.6), Color(0.86, 0.74, 0.58)]
const ROOF := Color(0.72, 0.36, 0.22)
const WINDOW := Color(0.16, 0.17, 0.18)
const FRAME := Color(0.95, 0.94, 0.88)
const VINE := Color(0.27, 0.45, 0.2)
const LEAF := Color(0.32, 0.55, 0.22)
const TRUNK := Color(0.5, 0.42, 0.32)
const ASPHALT := Color(0.27, 0.27, 0.28)
const STRIPE := Color(0.88, 0.72, 0.25)
const SIDEWALK := Color(0.68, 0.64, 0.58)
const GROUND := Color(0.52, 0.5, 0.4)
const SAND := Color(0.86, 0.78, 0.6)

var rng := RandomNumberGenerator.new()
var st := SurfaceTool.new()


func _init() -> void:
	rng.seed = 2412
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# chão de base sob a cidade (um pouco abaixo do chão assado da cena)
	_box(Vector3(0, -0.17, -30), Vector3(300, 0.1, 110), GROUND)
	# praia na borda (o mar fica em volta)
	for sx in [-1.0, 1.0]:
		_box(Vector3(sx * 150, -0.2, -30), Vector3(4, 0.1, 110), SAND)
	_box(Vector3(0, -0.2, -86), Vector3(304, 0.1, 4), SAND)
	# a rua continua para os dois lados (x < -30 e x > 30), com calçadas e faixa amarela
	for dir in [-1.0, 1.0]:
		_box(Vector3(dir * 90, -0.11, 0), Vector3(120, 0.04, 8), ASPHALT)
		for side in [-1.0, 1.0]:
			_box(Vector3(dir * 90, -0.05, side * 5.5), Vector3(120, 0.16, 3), SIDEWALK)
		var x := 32.0
		while x < 150.0:
			_box(Vector3(dir * x, -0.08, 0), Vector3(2.0, 0.02, 0.18), STRIPE)
			x += 4.0
		# fileiras dos dois lados da rua estendida
		for side in [-1.0, 1.0]:
			x = 31.0
			while x < 146.0:
				var w := rng.randf_range(7.0, 12.0)
				_house(Vector3(dir * (x + w * 0.5), 0, side * 11.5), w, side < 0.0)
				if rng.randf() < 0.35:
					_palm(Vector3(dir * (x + w + 0.5), 0, side * 7.2))
				elif rng.randf() < 0.5:
					_post(Vector3(dir * (x + 0.5), 0, side * 6.6))
				x += w + rng.randf_range(0.0, 1.5)
	# quarteirões atrás dos prédios do lado norte da cena (telhados vistos ao fundo)
	for row in 4:
		var x2 := 140.0
		var z := -27.0 - row * 13.0
		while x2 > -140.0:
			var w2 := rng.randf_range(8.0, 14.0)
			_house(Vector3(x2 - w2 * 0.5, 0, z), w2, true)
			x2 -= w2 + rng.randf_range(0.5, 3.0)
		for k in 10:
			_palm(Vector3(rng.randf_range(-140, 140), 0, z - 6.5 + rng.randf_range(-1, 1)))
	# torre de igreja fictícia, ao fundo (do lado que a câmera vê)
	_church(Vector3(42, 0, -48))
	st.index()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mesh.surface_set_material(0, mat)
	var top := Node3D.new()
	top.name = "Horizonte"
	var city := MeshInstance3D.new()
	city.name = "Cidade"
	city.mesh = mesh
	top.add_child(city)
	city.owner = top
	# mar: um plano grande em volta de tudo
	var sea_st := SurfaceTool.new()
	sea_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st = sea_st
	_box(Vector3(-60, -0.45, -20), Vector3(700, 0.1, 700), Color(0.16, 0.52, 0.66))
	var sea := sea_st.commit()
	var sm := StandardMaterial3D.new()
	sm.vertex_color_use_as_albedo = true
	sm.roughness = 0.2
	sea.surface_set_material(0, sm)
	var sea_mi := MeshInstance3D.new()
	sea_mi.name = "Mar"
	sea_mi.mesh = sea
	top.add_child(sea_mi)
	sea_mi.owner = top
	root.add_child(top)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(top, state)
	if err == OK:
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(OUT))
	print("horizonte.glb: ", error_string(err), " (", mesh.surface_get_array_len(0), " vértices na cidade)")
	quit(0 if err == OK else 1)


## Caixa com faces viradas para fora (vértices com cor; sombreado leve no topo/laterais pintado na cor).
func _box(c: Vector3, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	var p := [c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z)]
	_quad(p[4], p[5], p[6], p[7], col)                 # +z
	_quad(p[1], p[0], p[3], p[2], col.darkened(0.08))  # -z
	_quad(p[5], p[1], p[2], p[6], col.darkened(0.04))  # +x
	_quad(p[0], p[4], p[7], p[3], col.darkened(0.12))  # -x
	_quad(p[7], p[6], p[2], p[3], col.lightened(0.05)) # topo
	_quad(p[0], p[1], p[5], p[4], col.darkened(0.3))   # base


## Quadrilátero a,b,c,d em sentido anti-horário visto de fora; Godot usa horário como frente, então invertemos.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	for v: Vector3 in [a, c, b, a, d, c]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)


## Telhado de duas águas ao longo de x, cumeeira a `rh` acima do topo.
func _roof(c: Vector3, w: float, d: float, rh: float) -> void:
	var y := c.y
	var a := Vector3(c.x - w * 0.5 - 0.3, y, c.z - d * 0.5 - 0.4)
	var b := Vector3(c.x + w * 0.5 + 0.3, y, c.z - d * 0.5 - 0.4)
	var e := Vector3(c.x + w * 0.5 + 0.3, y, c.z + d * 0.5 + 0.4)
	var f := Vector3(c.x - w * 0.5 - 0.3, y, c.z + d * 0.5 + 0.4)
	var r1 := Vector3(c.x - w * 0.5 - 0.3, y + rh, c.z)
	var r2 := Vector3(c.x + w * 0.5 + 0.3, y + rh, c.z)
	var col := ROOF.darkened(rng.randf_range(0.0, 0.15))
	_quad(f, e, r2, r1, col)
	_quad(b, a, r1, r2, col.darkened(0.15))
	# oitões
	for t: Array in [[a, f, r1], [e, b, r2]]:
		var n := ((t[1] as Vector3) - (t[0] as Vector3)).cross((t[2] as Vector3) - (t[0] as Vector3)).normalized()
		for v: Vector3 in [t[0], t[2], t[1]]:
			st.set_color(col.darkened(0.25))
			st.set_normal(n)
			st.add_vertex(v)


func _house(base: Vector3, w: float, faces_plus_z: bool) -> void:
	var d := rng.randf_range(7.0, 9.0)
	var floors := 1 if rng.randf() < 0.35 else 2
	var h := 3.4 * floors + 0.6
	var col: Color = WALLS[rng.randi() % WALLS.size()]
	col = col.darkened(rng.randf_range(0.0, 0.12))
	_box(base + Vector3(0, h * 0.5, 0), Vector3(w, h, d), col)
	# faixa de barrado (desgaste) e platibanda
	_box(base + Vector3(0, 0.45, 0), Vector3(w + 0.05, 0.9, d + 0.05), col.darkened(0.25))
	_box(base + Vector3(0, h + 0.15, 0), Vector3(w + 0.1, 0.3, d + 0.1), FRAME.darkened(0.1))
	_roof(base + Vector3(0, h + 0.3, 0), w, d, rng.randf_range(1.6, 2.4))
	var fz := d * 0.5 + 0.03
	var sgn := 1.0 if faces_plus_z else -1.0
	var n_win := maxi(1, int(w / 2.6))
	for f in floors:
		for i in n_win:
			var wx := -w * 0.5 + (i + 0.5) * w / n_win
			var wy := 1.9 + f * 3.4
			_box(base + Vector3(wx, wy, sgn * fz), Vector3(1.3, 1.9, 0.08), FRAME)
			_box(base + Vector3(wx, wy, sgn * (fz + 0.03)), Vector3(1.0, 1.6, 0.06), WINDOW if rng.randf() < 0.8 else col.darkened(0.45))
			if f == 1 and rng.randf() < 0.25:
				_box(base + Vector3(wx + 0.9, wy + 0.6, sgn * (fz + 0.3)), Vector3(0.7, 0.5, 0.5), Color(0.82, 0.82, 0.8))
	# trepadeira descendo de um canto
	if rng.randf() < 0.6:
		var vx := -w * 0.5 + rng.randf_range(0.3, w - 0.3)
		var vh := rng.randf_range(2.0, h)
		_box(base + Vector3(vx, h - vh * 0.5, sgn * (fz + 0.12)), Vector3(rng.randf_range(1.0, 2.5), vh, 0.2), VINE.lightened(rng.randf_range(0.0, 0.15)))


func _palm(p: Vector3) -> void:
	var h := rng.randf_range(6.0, 9.0)
	var lean := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
	for k in 6:
		var t := float(k) / 6.0
		_box(p + lean * t * t + Vector3(0, h * (t + 1.0 / 12.0), 0), Vector3(0.35, h / 6.0 + 0.05, 0.35), TRUNK.darkened(t * 0.15))
	var top := p + lean + Vector3(0, h, 0)
	for k in 7:
		var a := k * TAU / 7.0 + rng.randf()
		var dir := Vector3(cos(a), 0, sin(a))
		var tip := top + dir * 2.6 + Vector3(0, -1.1, 0)
		var side := dir.cross(Vector3.UP) * 0.45
		var mid := top + dir * 1.3 + Vector3(0, 0.3, 0)
		_quad(top, mid + side, tip, mid - side, LEAF.lightened(rng.randf_range(0.0, 0.15)))
		_quad(top, mid - side, tip, mid + side, LEAF.darkened(0.2))


func _post(p: Vector3) -> void:
	_box(p + Vector3(0, 3.5, 0), Vector3(0.18, 7.0, 0.18), Color(0.55, 0.55, 0.53))
	_box(p + Vector3(0, 6.9, 0.6), Vector3(0.12, 0.12, 1.3), Color(0.5, 0.5, 0.48))


func _church(p: Vector3) -> void:
	var white := Color(0.94, 0.92, 0.85)
	_box(p + Vector3(0, 4.5, 6), Vector3(10, 9, 14), white)
	_roof(p + Vector3(0, 9.0, 6), 10, 14, 3.0)
	_box(p + Vector3(0, 8, 0), Vector3(4.5, 16, 4.5), white)
	_box(p + Vector3(0, 13.5, -2.3), Vector3(1.4, 2.4, 0.1), WINDOW)
	_box(p + Vector3(0, 16.3, 0), Vector3(5, 0.6, 5), FRAME.darkened(0.1))
	# cúpula em pirâmide + cruz simples
	var t := p + Vector3(0, 16.6, 0)
	var c := [t + Vector3(-2.2, 0, -2.2), t + Vector3(2.2, 0, -2.2), t + Vector3(2.2, 0, 2.2), t + Vector3(-2.2, 0, 2.2)]
	var tip := t + Vector3(0, 3.2, 0)
	for i in 4:
		var a: Vector3 = c[i]
		var b: Vector3 = c[(i + 1) % 4]
		var n := (a - tip).cross(b - tip).normalized()
		for v: Vector3 in [tip, a, b]:
			st.set_color(ROOF.darkened(0.1))
			st.set_normal(-n)
			st.add_vertex(v)
	_box(tip + Vector3(0, 0.8, 0), Vector3(0.15, 1.6, 0.15), Color(0.3, 0.28, 0.25))
	_box(tip + Vector3(0, 1.1, 0), Vector3(0.8, 0.15, 0.15), Color(0.3, 0.28, 0.25))
