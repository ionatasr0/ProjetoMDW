extends SceneTree
## Gera assets/models/props/rua.glb: peças de rua da referência do proprietário — barreira de concreto (tipo New
## Jersey) com faixas amarelas/pretas desbotadas, cone de trânsito e placa verde de direção (3 painéis com seta;
## o texto entra em jogo por Label3D). Vertex color, originais.
## Rodar: godot --headless --path . -s res://tools/godot/build_props_rua.gd

const OUT := "res://assets/models/props/rua.glb"
var st: SurfaceTool


func _init() -> void:
	var top := Node3D.new()
	top.name = "PropsRua"
	root.add_child(top)
	_add(top, "Barreira", _barrier())
	_add(top, "Cone", _cone())
	_add(top, "Placa", _sign())
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(top, state)
	if err == OK:
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(OUT))
	print("rua.glb: ", error_string(err))
	quit(0 if err == OK else 1)


func _add(top: Node3D, nm: String, mesh: ArrayMesh) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	top.add_child(mi)
	mi.owner = top


func _begin() -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


func _end() -> ArrayMesh:
	st.index()
	return st.commit()


func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	for v: Vector3 in [a, c, b]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(a, b, c, col)
	_tri(a, c, d, col)


func _box(c: Vector3, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	var p := [c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z)]
	_quad(p[4], p[5], p[6], p[7], col)
	_quad(p[1], p[0], p[3], p[2], col.darkened(0.08))
	_quad(p[5], p[1], p[2], p[6], col.darkened(0.04))
	_quad(p[0], p[4], p[7], p[3], col.darkened(0.12))
	_quad(p[7], p[6], p[2], p[3], col.lightened(0.05))
	_quad(p[0], p[1], p[5], p[4], col.darkened(0.3))


## Barreira de 2 m ao longo de x; perfil New Jersey; faixas diagonais amarelas/pretas na face +z e -z.
func _barrier() -> ArrayMesh:
	_begin()
	var prof := [Vector2(-0.3, 0.0), Vector2(-0.3, 0.08), Vector2(-0.2, 0.3), Vector2(-0.1, 0.8), Vector2(0.1, 0.8),
		Vector2(0.2, 0.3), Vector2(0.3, 0.08), Vector2(0.3, 0.0)]    # (z, y)
	var concrete := Color(0.78, 0.76, 0.7)
	var nseg := 16
	for i in nseg:
		var x0 := -1.0 + 2.0 * i / nseg
		var x1 := -1.0 + 2.0 * (i + 1) / nseg
		for k in prof.size() - 1:
			var a: Vector2 = prof[k]
			var b: Vector2 = prof[k + 1]
			var mid := (a + b) * 0.5
			var col := concrete
			# faixas diagonais na parte alta das faces laterais
			if mid.y > 0.3 and absf(mid.x) > 0.05:
				var band := int(floor((x0 + 1.0 + mid.y * 0.6) / 0.25)) % 2
				col = Color(0.9, 0.72, 0.2) if band == 0 else Color(0.16, 0.15, 0.14)
				col = col.lerp(concrete, 0.25)    # desbotado
			if mid.y < 0.1:
				col = concrete.darkened(0.25)     # sujeira de chão
			# frente: (x, y, z) — o perfil vira em volta do eixo x
			_quad(Vector3(x0, a.y, a.x), Vector3(x0, b.y, b.x), Vector3(x1, b.y, b.x), Vector3(x1, a.y, a.x), col)
	# tampas laterais
	for side: float in [-1.0, 1.0]:
		var cx := side
		for k in range(1, prof.size() - 1):
			var a2: Vector2 = prof[0]
			var b2: Vector2 = prof[k]
			var c2: Vector2 = prof[k + 1]
			if side > 0:
				_tri(Vector3(cx, a2.y, a2.x), Vector3(cx, b2.y, b2.x), Vector3(cx, c2.y, c2.x), concrete.darkened(0.1))
			else:
				_tri(Vector3(cx, a2.y, a2.x), Vector3(cx, c2.y, c2.x), Vector3(cx, b2.y, b2.x), concrete.darkened(0.1))
	# lascas no topo
	_box(Vector3(0.45, 0.79, 0.0), Vector3(0.22, 0.05, 0.16), concrete.darkened(0.35))
	return _end()


func _cone() -> ArrayMesh:
	_begin()
	_box(Vector3(0, 0.02, 0), Vector3(0.42, 0.04, 0.42), Color(0.18, 0.17, 0.16))
	var seg := 12
	var h := 0.7
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		for ring in 4:
			var t0 := ring / 4.0
			var t1 := (ring + 1) / 4.0
			var r0 := lerpf(0.16, 0.03, t0)
			var r1 := lerpf(0.16, 0.03, t1)
			var col := Color(0.95, 0.42, 0.12) if ring != 2 else Color(0.95, 0.94, 0.9)
			var p0 := Vector3(cos(a0) * r0, 0.04 + t0 * h, sin(a0) * r0)
			var p1 := Vector3(cos(a1) * r0, 0.04 + t0 * h, sin(a1) * r0)
			var p2 := Vector3(cos(a1) * r1, 0.04 + t1 * h, sin(a1) * r1)
			var p3 := Vector3(cos(a0) * r1, 0.04 + t1 * h, sin(a0) * r1)
			_quad(p0, p3, p2, p1, col)
	return _end()


## Placa: poste em (0,0,0), braço para +x, três painéis verdes empilhados com seta e borda branca.
func _sign() -> ArrayMesh:
	_begin()
	var grey := Color(0.55, 0.56, 0.55)
	_box(Vector3(0, 1.9, 0), Vector3(0.1, 3.8, 0.1), grey)
	var green := Color(0.13, 0.4, 0.26)
	for i in 3:
		var y := 3.45 - i * 0.42
		_box(Vector3(0.95, y, 0.0), Vector3(1.7, 0.38, 0.05), Color(0.92, 0.92, 0.88))   # borda
		_box(Vector3(0.95, y, 0.012), Vector3(1.62, 0.31, 0.05), green.lightened(i * 0.03))
		# seta para cima à esquerda do painel (lado +z)
		var o := Vector3(0.28, y, 0.04)
		_quad(o + Vector3(-0.025, -0.11, 0), o + Vector3(0.025, -0.11, 0), o + Vector3(0.025, 0.04, 0), o + Vector3(-0.025, 0.04, 0), Color.WHITE)
		_tri(o + Vector3(-0.08, 0.03, 0), o + Vector3(0.08, 0.03, 0), o + Vector3(0, 0.12, 0), Color.WHITE)
	return _end()
