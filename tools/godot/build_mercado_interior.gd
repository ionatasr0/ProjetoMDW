extends SceneTree
## MDW — interior do Mercado Público (original, por script). Sala 14 x 10 m, origem no centro do piso.
## Paredes do fundo (-z) e da esquerda (-x) inteiras; frente (+z, com a porta) e direita (+x) baixas
## (corte "casa de boneca": a câmera isométrica fica do lado +x/+z). Ladrilho hidráulico gasto,
## barrado azul, reboco amarelo descascado, colunas de ferro, bancas de feira, prateleiras, caixotes,
## viga caída e a tomada da parede. Colisões em nós "-colonly" (o importador cria os corpos).
## Uso: timeout 120 godot --headless --path . --script res://tools/godot/build_mercado_interior.gd

const OUT := "res://assets/models/interiores/mercado_interior.glb"
const W := 7.0     ## meia largura (x)
const D := 5.0     ## meia profundidade (z)
const H := 4.2
const LOW := 1.0

var rng := RandomNumberGenerator.new()
var top := Node3D.new()


func _init() -> void:
	rng.seed = 1931
	top.name = "MercadoInterior"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/models/interiores"))
	_floor()
	_wall("Parede_Fundo", Vector3(-W, 0, -D), Vector3(W, 0, -D), H, [])
	_wall("Parede_Esquerda", Vector3(-W, 0, D), Vector3(-W, 0, -D), H, [])
	_wall("Parede_Frente", Vector3(-W, 0, D), Vector3(W, 0, D), LOW, [[-1.0, 1.0]])
	_wall("Parede_Direita", Vector3(W, 0, -D), Vector3(W, 0, D), LOW, [])
	for p: Vector3 in [Vector3(-3.5, 0, -1.6), Vector3(3.5, 0, -1.6), Vector3(-3.5, 0, 2.0), Vector3(3.5, 0, 2.0)]:
		_column(p)
	_box_mesh("Viga_Fundo", Vector3(0, H - 0.15, -1.6), Vector3(W * 2, 0.22, 0.22), Color(0.32, 0.36, 0.3), 0.0, false)
	_box_mesh("Viga_Caida", Vector3(-1.6, 0.25, 2.6), Vector3(4.2, 0.22, 0.22), Color(0.3, 0.34, 0.28), 0.45, true)
	_stall("Banca_A", Vector3(-5.2, 0, -2.9), 0.0, false)
	_stall("Banca_B", Vector3(-5.2, 0, 0.6), 0.0, true)
	_stall("Banca_C", Vector3(-0.8, 0, -2.9), 0.0, false)
	_shelf("Prateleira", Vector3(-6.7, 0, -1.2))
	for c: Array in [[Vector3(-6.2, 0, 3.6), 0.3], [Vector3(-5.6, 0, 3.9), 1.1], [Vector3(-6.1, 0.56, 3.7), 0.7], [Vector3(2.4, 0, 3.4), 0.2]]:
		_box_mesh("Caixote", (c[0] as Vector3) + Vector3(0, 0.28, 0), Vector3(0.6, 0.56, 0.45), Color(0.55, 0.42, 0.27), float(c[1]), true)
	# tomada na parede do fundo (o Orion é ligado aqui)
	_box_mesh("Tomada", Vector3(1.2, 0.45, -D + 0.14), Vector3(0.09, 0.13, 0.03), Color(0.88, 0.86, 0.8), 0.0, false)
	for s: float in [-1.0, 1.0]:
		_box_mesh("Tomada_Furo", Vector3(1.2, 0.45 + s * 0.025, -D + 0.157), Vector3(0.018, 0.018, 0.01), Color(0.08, 0.08, 0.08), 0.0, false)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	for n in top.get_children():
		n.owner = top
	var err := doc.append_from_scene(top, state)
	if err == OK:
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(OUT))
	print("mercado_interior.glb: ", error_string(err), " (", top.get_child_count(), " nós)")
	top.free()
	quit(0 if err == OK else 1)


func _mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.resource_name = "interior"
	return m


func _add(name: String, st: SurfaceTool) -> void:
	st.generate_normals()
	st.set_material(_mat())
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = st.commit()
	top.add_child(mi)


func _collider(name: String, center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cube(st, Transform3D(Basis(Vector3.UP, yaw), center), size, Color.WHITE)
	var mi := MeshInstance3D.new()
	mi.name = name + "-colonly"
	mi.mesh = st.commit()
	top.add_child(mi)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for p: Vector3 in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(p)


## Quadrado visível dos dois lados (paredes e colunas: independe da ordem dos vértices).
func _quad2(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_quad(st, a, b, c, d, col)
	_quad(st, d, c, b, a, col)


func _cube(st: SurfaceTool, xf: Transform3D, s: Vector3, col: Color, shade: bool = false) -> void:
	var h := s * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return xf * Vector3(x * h.x, y * h.y, z * h.z)
	var faces := [
		[p.call(-1, 1, -1), p.call(1, 1, -1), p.call(1, 1, 1), p.call(-1, 1, 1), 1.0],
		[p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, -1, -1), p.call(-1, -1, -1), 0.6],
		[p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, -1, 1), 0.9],
		[p.call(1, -1, -1), p.call(1, 1, -1), p.call(-1, 1, -1), p.call(-1, -1, -1), 0.8],
		[p.call(1, -1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(1, -1, -1), 0.85],
		[p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(-1, 1, 1), p.call(-1, -1, 1), 0.75],
	]
	for f: Array in faces:
		var c := col
		if shade:
			c = col * rng.randf_range(0.9, 1.06)
		_quad(st, f[0], f[1], f[2], f[3], c)


func _box_mesh(name: String, center: Vector3, size: Vector3, col: Color, yaw: float, collide: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var b := Basis(Vector3.UP, yaw)
	if name == "Viga_Caida":
		b = b.rotated(Vector3(0, 0, 1), 0.12)
	_cube(st, Transform3D(b, center), size, col, true)
	_add(name, st)
	if collide:
		_collider(name, center, size, yaw)


## Ladrilho hidráulico 0,5 m: creme e terracota em xadrez, gasto, com peças quebradas e terra.
func _floor() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var t := 0.5
	var nx := int(W * 2 / t)
	var nz := int(D * 2 / t)
	for i in nx:
		for j in nz:
			var x0 := -W + i * t
			var z0 := -D + j * t
			var base := Color(0.78, 0.72, 0.6) if (i + j) % 2 == 0 else Color(0.62, 0.36, 0.26)
			var c := base * rng.randf_range(0.82, 1.02)
			var dirt := clampf(0.5 + 0.5 * sin(i * 0.7) * cos(j * 0.9) + rng.randf_range(-0.2, 0.2), 0.0, 1.0)
			c = c.lerp(Color(0.38, 0.32, 0.25), dirt * 0.35)
			var y := 0.0
			if rng.randf() < 0.07:   # ladrilho quebrado: terra mais funda
				c = Color(0.3, 0.24, 0.18) * rng.randf_range(0.8, 1.1)
				y = -0.015
			var g := 0.012          # rejunte
			_quad(st, Vector3(x0 + g, y, z0 + g), Vector3(x0 + t - g, y, z0 + g), Vector3(x0 + t - g, y, z0 + t - g), Vector3(x0 + g, y, z0 + t - g), c)
	# rejunte (por baixo dos ladrilhos)
	_quad(st, Vector3(-W, -0.004, -D), Vector3(W, -0.004, -D), Vector3(W, -0.004, D), Vector3(-W, -0.004, D), Color(0.26, 0.23, 0.2))
	_add("Piso", st)
	_collider("Piso", Vector3(0, -0.1, 0), Vector3(W * 2 + 1, 0.2, D * 2 + 1))


## Parede de a -> b, altura h, com vãos [[t0, t1]] em metros a partir do centro do trecho.
func _wall(name: String, a: Vector3, b: Vector3, h: float, gaps: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var dir := (b - a).normalized()
	var length := a.distance_to(b)
	var inward := Vector3.UP.cross(dir).normalized()
	if inward.dot(-(a + b) * 0.5) < 0.0:
		inward = -inward
	var th := 0.25
	var seg := 0.5
	var n := int(length / seg)
	for i in n:
		var s0 := i * seg
		var mid := s0 + seg * 0.5 - length * 0.5
		var blocked := false
		for g: Array in gaps:
			if mid > float(g[0]) and mid < float(g[1]):
				blocked = true
		if blocked:
			continue
		var p0 := a + dir * s0
		var p1 := a + dir * (s0 + seg)
		var rows := int(h / 0.5)
		for r in rows:
			var y0 := r * 0.5
			var y1 := minf(h, y0 + 0.5)
			var col := Color(0.25, 0.42, 0.62) if y0 < 1.0 else Color(0.86, 0.72, 0.4)   # barrado azul + reboco amarelo
			col *= rng.randf_range(0.84, 1.0)
			if y0 >= 1.0 and rng.randf() < 0.12:
				col = Color(0.62, 0.32, 0.21) * rng.randf_range(0.85, 1.05)   # reboco caído: tijolo
			if y0 < 0.5:
				col = col.lerp(Color(0.3, 0.3, 0.2), 0.35)   # umidade no pé da parede
			var i0 := p0 + inward * 0.001
			var i1 := p1 + inward * 0.001
			_quad2(st, i0 + Vector3(0, y1, 0), i1 + Vector3(0, y1, 0), i1 + Vector3(0, y0, 0), i0 + Vector3(0, y0, 0), col)
			var o0 := p0 - inward * th
			var o1 := p1 - inward * th
			_quad2(st, o1 + Vector3(0, y1, 0), o0 + Vector3(0, y1, 0), o0 + Vector3(0, y0, 0), o1 + Vector3(0, y0, 0), col * 0.7)
		# topo da parede
		var tc := Color(0.75, 0.7, 0.62) if h < H else Color(0.55, 0.5, 0.45)
		_quad(st, p0 + Vector3(0, h, 0), p1 + Vector3(0, h, 0), p1 - inward * th + Vector3(0, h, 0), p0 - inward * th + Vector3(0, h, 0), tc)
		_collider(name + "_%d" % i, (p0 + p1) * 0.5 - inward * th * 0.5 + Vector3(0, h * 0.5, 0), Vector3(absf((p1 - p0).x) + absf(inward.x) * th, h, absf((p1 - p0).z) + absf(inward.z) * th))
	_add(name, st)


func _column(p: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var col := Color(0.24, 0.34, 0.28)
	var n := 10
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var r := 0.11
		var q0 := p + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var q1 := p + Vector3(cos(a1) * r, 0, sin(a1) * r)
		_quad2(st, q1 + Vector3(0, H, 0), q0 + Vector3(0, H, 0), q0, q1, col * (0.85 + 0.15 * cos(a0)))
	_cube(st, Transform3D(Basis(), p + Vector3(0, 0.15, 0)), Vector3(0.34, 0.3, 0.34), col * 0.85)
	_cube(st, Transform3D(Basis(), p + Vector3(0, H - 0.25, 0)), Vector3(0.3, 0.12, 0.3), col * 0.9)
	_add("Coluna", st)
	_collider("Coluna", p + Vector3(0, H * 0.5, 0), Vector3(0.3, H, 0.3))


## Banca de feira: balcão de madeira com tampo de azulejo, frutas secas (cores) e toldo rasgado.
func _stall(name: String, p: Vector3, yaw: float, broken: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var b := Basis(Vector3.UP, yaw)
	if broken:
		b = b.rotated(Vector3(0, 0, 1), 0.1)
	var xf := Transform3D(b, p)
	_cube(st, xf * Transform3D(Basis(), Vector3(0, 0.45, 0)), Vector3(2.0, 0.9, 0.75), Color(0.45, 0.33, 0.22), true)
	_cube(st, xf * Transform3D(Basis(), Vector3(0, 0.93, 0)), Vector3(2.08, 0.06, 0.82), Color(0.82, 0.8, 0.74), true)
	for k in 7:   # restos de mercadoria
		var c: Color = [Color(0.55, 0.3, 0.15), Color(0.45, 0.48, 0.2), Color(0.6, 0.45, 0.2)][k % 3]
		_cube(st, xf * Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(rng.randf_range(-0.85, 0.85), 1.0, rng.randf_range(-0.25, 0.25))),
			Vector3(0.14, 0.1, 0.14), c, true)
	for sx: float in [-0.95, 0.95]:   # postes do toldo
		_cube(st, xf * Transform3D(Basis(), Vector3(sx, 1.35, -0.32)), Vector3(0.05, 1.0, 0.05), Color(0.35, 0.27, 0.2))
	var tc := Color(0.65, 0.25, 0.2) if not broken else Color(0.3, 0.45, 0.55)
	_cube(st, xf * Transform3D(Basis(Vector3(1, 0, 0), 0.35 if not broken else 0.9), Vector3(0, 1.85, -0.1)), Vector3(2.1, 0.03, 0.9), tc, true)
	_add(name, st)
	_collider(name, p + Vector3(0, 0.45, 0), Vector3(2.0, 0.9, 0.75), yaw)


func _shelf(name: String, p: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var wood := Color(0.4, 0.31, 0.22)
	for y: float in [0.3, 0.9, 1.5, 2.1]:
		_cube(st, Transform3D(Basis(), p + Vector3(0.15, y, 0)), Vector3(0.4, 0.04, 2.4), wood, true)
		for k in 5:
			if rng.randf() < 0.55:
				var c: Color = [Color(0.7, 0.6, 0.4), Color(0.5, 0.2, 0.15), Color(0.3, 0.4, 0.5), Color(0.75, 0.72, 0.65)][rng.randi() % 4]
				_cube(st, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), p + Vector3(0.15, y + 0.12, -1.0 + k * 0.5)), Vector3(0.22, 0.2, 0.2), c, true)
	for z: float in [-1.15, 1.15]:
		_cube(st, Transform3D(Basis(), p + Vector3(0.15, 1.15, z)), Vector3(0.4, 2.3, 0.05), wood * 0.85)
	_add(name, st)
	_collider(name, p + Vector3(0.15, 1.15, 0), Vector3(0.4, 2.3, 2.4))
