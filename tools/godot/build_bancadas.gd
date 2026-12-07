extends SceneTree
## MDW — bancadas de trabalho (originais, por script). Saída: res://assets/models/props/bancadas.glb
## Mesa_Quebrada (antes de montar), Oficina (bancada de madeira, morsa, serrote, ferramentas no painel)
## e Bancada_Eletronica (osciloscópio velho, ferro de solda, carretel de fio, placa).
## Frente de uso para +z (o jogador fica em +z). Uso:
## timeout 120 godot --headless --path . --script res://tools/godot/build_bancadas.gd

const OUT := "res://assets/models/props/bancadas.glb"
const WOOD := Color(0.5, 0.36, 0.22)
const WOOD_D := Color(0.36, 0.26, 0.17)
const METAL := Color(0.42, 0.44, 0.45)
const RED := Color(0.62, 0.2, 0.16)

var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 5
	var top := Node3D.new()
	top.name = "Bancadas"
	for e: Array in [["Mesa_Quebrada", _broken()], ["Oficina", _workshop()], ["Bancada_Eletronica", _electronics()]]:
		var mi := MeshInstance3D.new()
		mi.name = e[0]
		mi.mesh = e[1]
		top.add_child(mi)
		mi.owner = top
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_scene(top, st)
	if err == OK:
		err = doc.write_to_filesystem(st, ProjectSettings.globalize_path(OUT))
	print("bancadas.glb: ", error_string(err))
	top.free()
	quit(0 if err == OK else 1)


func _begin() -> SurfaceTool:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)
	return s


func _end(s: SurfaceTool) -> ArrayMesh:
	s.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.resource_name = "bancada"
	s.set_material(m)
	return s.commit()


## Caixa com as 6 faces visíveis dos dois lados (independe da ordem dos vértices).
func box(s: SurfaceTool, c: Vector3, size: Vector3, col: Color, rot: Basis = Basis()) -> void:
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for i in 8:
		corners.append(c + rot * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	var faces := [[0, 1, 3, 2, 0.7], [4, 6, 7, 5, 0.95], [0, 4, 5, 1, 0.8], [2, 3, 7, 6, 1.0], [0, 2, 6, 4, 0.85], [1, 5, 7, 3, 0.9]]
	for f: Array in faces:
		var cc: Color = col * float(f[4]) * rng.randf_range(0.93, 1.05)
		cc.a = 1.0
		var q := [corners[f[0]], corners[f[1]], corners[f[2]], corners[f[3]]]
		for tri: Array in [[0, 1, 2], [0, 2, 3], [2, 1, 0], [3, 2, 0]]:
			for k: int in tri:
				s.set_color(cc)
				s.add_vertex(q[k])


func _table(s: SurfaceTool, w: float, d: float, h: float, col: Color) -> void:
	box(s, Vector3(0, h - 0.03, 0), Vector3(w, 0.06, d), col)
	for x: float in [-w * 0.45, w * 0.45]:
		for z: float in [-d * 0.4, d * 0.4]:
			box(s, Vector3(x, (h - 0.06) * 0.5, z), Vector3(0.07, h - 0.06, 0.07), col * 0.85)
	box(s, Vector3(0, 0.18, 0), Vector3(w * 0.9, 0.03, d * 0.8), col * 0.8)   # prateleira de baixo


func _broken() -> ArrayMesh:
	var s := _begin()
	box(s, Vector3(0.1, 0.42, 0), Vector3(1.4, 0.05, 0.7), WOOD_D, Basis(Vector3(0, 0, 1), 0.28))
	box(s, Vector3(-0.6, 0.35, -0.25), Vector3(0.07, 0.7, 0.07), WOOD_D)
	box(s, Vector3(-0.6, 0.35, 0.25), Vector3(0.07, 0.7, 0.07), WOOD_D)
	box(s, Vector3(0.75, 0.04, 0.2), Vector3(0.7, 0.06, 0.07), WOOD_D, Basis(Vector3.UP, 0.6))
	return _end(s)


func _workshop() -> ArrayMesh:
	var s := _begin()
	_table(s, 1.8, 0.75, 0.9, WOOD)
	box(s, Vector3(0, 1.45, -0.36), Vector3(1.8, 1.0, 0.04), WOOD_D)              # painel de ferramentas
	for i in 6:
		var x := -0.7 + i * 0.28
		box(s, Vector3(x, 1.5 + rng.randf_range(-0.15, 0.15), -0.32), Vector3(0.05, 0.3, 0.03), METAL if i % 2 == 0 else RED)
	box(s, Vector3(0.65, 0.99, 0.1), Vector3(0.16, 0.12, 0.2), METAL)              # morsa
	box(s, Vector3(0.65, 1.07, 0.1), Vector3(0.22, 0.05, 0.08), METAL * 0.8)
	box(s, Vector3(-0.35, 0.94, 0.05), Vector3(0.6, 0.015, 0.14), METAL * 1.2, Basis(Vector3.UP, 0.2))   # serrote
	box(s, Vector3(-0.1, 0.95, 0.2), Vector3(0.28, 0.04, 0.05), WOOD_D)             # cabo do martelo
	box(s, Vector3(0.02, 0.97, 0.2), Vector3(0.05, 0.07, 0.1), METAL)
	for k in 4:                                                                     # tábuas encostadas
		box(s, Vector3(-1.05, 0.6, -0.2 + k * 0.06), Vector3(0.12, 1.2, 0.03), WOOD * rng.randf_range(0.8, 1.0), Basis(Vector3(0, 0, 1), 0.12))
	return _end(s)


func _electronics() -> ArrayMesh:
	var s := _begin()
	_table(s, 1.6, 0.7, 0.88, Color(0.42, 0.42, 0.4))
	box(s, Vector3(-0.45, 1.06, -0.12), Vector3(0.42, 0.3, 0.32), Color(0.66, 0.62, 0.52))   # osciloscópio
	box(s, Vector3(-0.5, 1.08, 0.045), Vector3(0.22, 0.16, 0.01), Color(0.2, 0.45, 0.3))      # tela verde
	for i in 3:
		box(s, Vector3(-0.3, 1.0 + i * 0.07, 0.045), Vector3(0.04, 0.04, 0.02), Color(0.15, 0.15, 0.15))
	box(s, Vector3(0.2, 0.92, 0.12), Vector3(0.3, 0.012, 0.2), Color(0.18, 0.45, 0.25))       # placa de circuito
	box(s, Vector3(0.5, 0.95, -0.05), Vector3(0.16, 0.08, 0.12), Color(0.2, 0.2, 0.22))       # ferro de solda (base)
	box(s, Vector3(0.5, 1.02, 0.06), Vector3(0.025, 0.025, 0.22), Color(0.7, 0.45, 0.2), Basis(Vector3(1, 0, 0), 0.4))
	box(s, Vector3(0.62, 0.98, 0.2), Vector3(0.12, 0.12, 0.12), Color(0.75, 0.42, 0.18))      # carretel de fio de cobre
	box(s, Vector3(0, 1.5, -0.33), Vector3(1.6, 0.06, 0.06), Color(0.3, 0.3, 0.3))            # luminária
	box(s, Vector3(0, 1.45, -0.2), Vector3(0.3, 0.06, 0.2), Color(0.8, 0.75, 0.5))
	return _end(s)
