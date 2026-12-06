extends SceneTree
## MDW — gera os modelos de entulho (originais, por script) e exporta para GLB.
## Uso: timeout 120 godot --headless --path . --script res://tools/godot/build_entulho.gd
## Saída: res://assets/models/props/entulho.glb (uma malha por tipo, cores por vértice, facetado).

const OUT := "res://assets/models/props/entulho.glb"

var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 1931
	var root := Node3D.new()
	root.name = "Entulho"
	var defs := {
		"Pedra_A": _rock(Vector3(0.28, 0.16, 0.22), Color(0.58, 0.55, 0.5)),
		"Pedra_B": _rock(Vector3(0.18, 0.12, 0.15), Color(0.66, 0.6, 0.52)),
		"Concreto_Quebrado": _rock(Vector3(0.42, 0.13, 0.3), Color(0.62, 0.6, 0.56)),
		"Asfalto_Lasca": _rock(Vector3(0.3, 0.05, 0.22), Color(0.2, 0.2, 0.21)),
		"Tijolo": _box(Vector3(0.24, 0.07, 0.115), Color(0.62, 0.3, 0.19), 0.06),
		"Tijolo_Meio": _box(Vector3(0.12, 0.07, 0.115), Color(0.56, 0.27, 0.17), 0.06),
		"Reboco_Caido": _slab(0.32, 0.035, Color(0.64, 0.62, 0.56), Color(0.5, 0.3, 0.22)),
		"Tabua": _box(Vector3(0.95, 0.025, 0.12), Color(0.48, 0.4, 0.31), 0.1),
		"Papel": _paper(Color(0.86, 0.83, 0.74)),
		"Jornal": _paper(Color(0.74, 0.72, 0.66)),
		"Saco_Lixo": _bag(Color(0.15, 0.16, 0.19)),
		"Lata": _cylinder(0.034, 0.12, 8, Color(0.62, 0.22, 0.18), true),
		"Garrafa": _bottle(Color(0.24, 0.45, 0.28)),
		"Folhas": _leaves(),
		"Galho": _branch(),
		"Pneu": _torus(0.3, 0.1, Color(0.12, 0.12, 0.12)),
		"Lixeira_Tombada": _cylinder(0.24, 0.62, 10, Color(0.3, 0.42, 0.36), true),
	}
	for k: String in defs:
		var mi := MeshInstance3D.new()
		mi.name = k
		mi.mesh = defs[k]
		root.add_child(mi)
		mi.owner = root
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(root, state)
	if err == OK:
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(OUT))
	print("entulho.glb: ", error_string(err), " (", defs.size(), " malhas)")
	root.free()
	quit(0 if err == OK else 1)


func _mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.resource_name = "entulho"
	return m


func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # facetado (pintado, low-poly caprichado)
	return st


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	# variação leve de tom por face: cara de pintura à mão
	var v := rng.randf_range(0.9, 1.08)
	var cc := Color(col.r * v, col.g * v, col.b * v)
	for p: Vector3 in [a, b, c]:
		st.set_color(cc)
		st.add_vertex(p)


func _done(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	st.set_material(_mat())
	return st.commit()


func _ico() -> Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	return [v, f]


func _rock(size: Vector3, col: Color) -> ArrayMesh:
	var ico := _ico()
	var verts: Array = []
	for p: Vector3 in ico[0]:
		var q := p.normalized() * rng.randf_range(0.7, 1.15)
		q.y = maxf(q.y, -0.35)  # base achatada, apoia no chão
		verts.append(Vector3(q.x * size.x, (q.y + 0.35) * size.y * 0.75, q.z * size.z))
	var st := _st()
	for f: Array in ico[1]:
		_tri(st, verts[f[0]], verts[f[2]], verts[f[1]], col)
	return _done(st)


func _box_faces(st: SurfaceTool, s: Vector3, col: Color, chip: float) -> void:
	var h := s * 0.5
	var c := []
	for i in 8:
		var p := Vector3(h.x if i & 1 else -h.x, s.y if i & 2 else 0.0, h.z if i & 4 else -h.z)
		p += Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)) * chip * s.length() * 0.15
		c.append(p)
	var quads := [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
	for q: Array in quads:
		_tri(st, c[q[0]], c[q[1]], c[q[2]], col)
		_tri(st, c[q[0]], c[q[2]], c[q[3]], col)


func _box(s: Vector3, col: Color, chip: float) -> ArrayMesh:
	var st := _st()
	_box_faces(st, s, col, chip)
	return _done(st)


func _slab(r: float, th: float, top: Color, under: Color) -> ArrayMesh:
	var st := _st()
	var n := 7
	var ring: Array = []
	for i in n:
		var ang := TAU * i / n
		ring.append(Vector3(cos(ang), 0, sin(ang)) * r * rng.randf_range(0.55, 1.0))
	var ct := Vector3(0, th, 0)
	for i in n:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % n]
		_tri(st, ct, b + Vector3(0, th, 0), a + Vector3(0, th, 0), top)
		_tri(st, a, b + Vector3(0, th, 0), b, under)
		_tri(st, a, a + Vector3(0, th, 0), b + Vector3(0, th, 0), under)
	return _done(st)


func _paper(col: Color) -> ArrayMesh:
	var st := _st()
	var w := 0.11
	var l := 0.15
	var bend := 0.02
	var p := [Vector3(-w, 0.004, -l), Vector3(w, 0.004 + bend, -l), Vector3(-w, 0.004, l), Vector3(w, 0.004 + bend * 0.5, l), Vector3(0, 0.004, 0)]
	_tri(st, p[0], p[4], p[1], col)
	_tri(st, p[1], p[4], p[3], col)
	_tri(st, p[3], p[4], p[2], col)
	_tri(st, p[2], p[4], p[0], col)
	return _done(st)


func _bag(col: Color) -> ArrayMesh:
	var ico := _ico()
	var verts: Array = []
	for p: Vector3 in ico[0]:
		var q := p.normalized() * rng.randf_range(0.85, 1.05)
		verts.append(Vector3(q.x * 0.26, maxf(q.y, -0.6) * 0.2 + 0.12, q.z * 0.22))
	var st := _st()
	for f: Array in ico[1]:
		_tri(st, verts[f[0]], verts[f[2]], verts[f[1]], col)
	# nó do saco
	var k := Vector3(0, 0.33, 0)
	_tri(st, k, Vector3(0.04, 0.29, 0), Vector3(-0.03, 0.29, 0.03), col.lightened(0.1))
	_tri(st, k, Vector3(-0.03, 0.29, 0.03), Vector3(-0.02, 0.29, -0.04), col.lightened(0.1))
	_tri(st, k, Vector3(-0.02, 0.29, -0.04), Vector3(0.04, 0.29, 0), col.lightened(0.1))
	return _done(st)


## Cilindro deitado (lata, lixeira tombada). open = sem tampa de um lado.
func _cylinder(r: float, h: float, seg: int, col: Color, open: bool) -> ArrayMesh:
	var st := _st()
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := Vector3(-h * 0.5, r + sin(a0) * r, cos(a0) * r)
		var p1 := Vector3(-h * 0.5, r + sin(a1) * r, cos(a1) * r)
		var q0 := p0 + Vector3(h, 0, 0)
		var q1 := p1 + Vector3(h, 0, 0)
		_tri(st, p0, q0, q1, col)
		_tri(st, p0, q1, p1, col)
		var c0 := Vector3(-h * 0.5, r, 0)
		_tri(st, c0, p1, p0, col.darkened(0.15))
		if not open:
			var c1 := Vector3(h * 0.5, r, 0)
			_tri(st, c1, q0, q1, col.darkened(0.15))
		else:
			_tri(st, Vector3(h * 0.5, r, 0), q1, q0, col.darkened(0.55))  # interior escuro
	return _done(st)


func _bottle(col: Color) -> ArrayMesh:
	var st := _st()
	var seg := 8
	var prof := [[0.0, 0.035], [0.17, 0.035], [0.21, 0.013], [0.27, 0.013]]
	for s in prof.size() - 1:
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var x0: float = prof[s][0]
			var x1: float = prof[s + 1][0]
			var r0: float = prof[s][1]
			var r1: float = prof[s + 1][1]
			var p0 := Vector3(x0, 0.035 + sin(a0) * r0, cos(a0) * r0)
			var p1 := Vector3(x0, 0.035 + sin(a1) * r0, cos(a1) * r0)
			var q0 := Vector3(x1, 0.035 + sin(a0) * r1, cos(a0) * r1)
			var q1 := Vector3(x1, 0.035 + sin(a1) * r1, cos(a1) * r1)
			_tri(st, p0, q0, q1, col)
			_tri(st, p0, q1, p1, col)
	return _done(st)


func _leaves() -> ArrayMesh:
	var st := _st()
	var cols := [Color(0.55, 0.4, 0.2), Color(0.66, 0.46, 0.2), Color(0.45, 0.38, 0.2), Color(0.5, 0.5, 0.25)]
	for i in 9:
		var c := Vector3(rng.randf_range(-0.3, 0.3), 0.006 + i * 0.001, rng.randf_range(-0.3, 0.3))
		var ang := rng.randf() * TAU
		var d := Vector3(cos(ang), 0, sin(ang)) * 0.07
		var s := Vector3(-d.z, 0, d.x) * 0.45
		var col: Color = cols[rng.randi() % cols.size()]
		_tri(st, c - d, c + s, c + d + Vector3(0, 0.01, 0), col)
		_tri(st, c - d, c + d + Vector3(0, 0.01, 0), c - s, col)
	return _done(st)


func _branch() -> ArrayMesh:
	var st := _st()
	var col := Color(0.36, 0.27, 0.18)
	var segs := [[Vector3(-0.4, 0.02, 0), Vector3(0.4, 0.03, 0.05), 0.022], [Vector3(0.0, 0.025, 0.02), Vector3(0.22, 0.03, 0.22), 0.012],
		[Vector3(-0.2, 0.02, 0.0), Vector3(-0.35, 0.02, -0.18), 0.01]]
	for sg: Array in segs:
		var a: Vector3 = sg[0]
		var b: Vector3 = sg[1]
		var r: float = sg[2]
		var dir := (b - a).normalized()
		var side := dir.cross(Vector3.UP).normalized() * r
		var up := Vector3(0, r, 0)
		var ring_a := [a + side, a + up, a - side]
		var ring_b := [b + side, b + up, b - side]
		for i in 2:
			_tri(st, ring_a[i], ring_b[i], ring_b[i + 1], col)
			_tri(st, ring_a[i], ring_b[i + 1], ring_a[i + 1], col)
	return _done(st)


func _torus(R: float, r: float, col: Color) -> ArrayMesh:
	var st := _st()
	var n := 14
	var m := 6
	for i in n:
		for j in m:
			var pts: Array = []
			for di in 2:
				for dj in 2:
					var u := TAU * (i + di) / n
					var v := TAU * (j + dj) / m
					var rr := R + cos(v) * r
					pts.append(Vector3(cos(u) * rr, r + sin(v) * r * 0.9, sin(u) * rr))
			var c := col if (i + j) % 2 == 0 else col.lightened(0.05)
			_tri(st, pts[0], pts[1], pts[3], c)
			_tri(st, pts[0], pts[3], pts[2], c)
	return _done(st)
