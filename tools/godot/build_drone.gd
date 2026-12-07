extends SceneTree
## MDW — drone de vigilância hostil (original, por script). Saída: res://assets/models/inimigos/drone.glb
## "Corpo" (caixa com câmera vermelha) e "Rotores" (4 hélices; o jogo gira este nó).
## Uso: timeout 120 godot --headless --path . --script res://tools/godot/build_drone.gd

func _init() -> void:
	var top := Node3D.new()
	top.name = "Drone"
	var body := _begin()
	_box(body, Vector3(0, 0, 0), Vector3(0.42, 0.14, 0.42), Color(0.28, 0.3, 0.32))
	_box(body, Vector3(0, -0.1, 0.12), Vector3(0.12, 0.1, 0.12), Color(0.15, 0.15, 0.16))
	_box(body, Vector3(0, -0.11, 0.185), Vector3(0.06, 0.06, 0.02), Color(1.0, 0.18, 0.12))   # olho
	for a: float in [0.785, 2.356, 3.927, 5.498]:
		var d := Vector3(cos(a), 0, sin(a))
		_box(body, d * 0.33, Vector3(0.36, 0.035, 0.05), Color(0.22, 0.23, 0.25), Basis(Vector3.UP, -a))
		_box(body, d * 0.5 + Vector3(0, 0.05, 0), Vector3(0.05, 0.08, 0.05), Color(0.18, 0.18, 0.2))
	_box(body, Vector3(0, 0.09, -0.12), Vector3(0.18, 0.04, 0.1), Color(0.75, 0.6, 0.15))      # faixa de alerta
	_add(top, "Corpo", body)
	var rot := _begin()
	for a: float in [0.785, 2.356, 3.927, 5.498]:
		var c := Vector3(cos(a), 0, sin(a)) * 0.5 + Vector3(0, 0.1, 0)
		_box(rot, c, Vector3(0.3, 0.01, 0.04), Color(0.1, 0.1, 0.1))
		_box(rot, c, Vector3(0.04, 0.01, 0.3), Color(0.1, 0.1, 0.1))
	_add(top, "Rotores", rot)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_scene(top, st)
	if err == OK:
		err = doc.write_to_filesystem(st, ProjectSettings.globalize_path("res://assets/models/inimigos/drone.glb"))
	print("drone.glb: ", error_string(err))
	top.free()
	quit(0 if err == OK else 1)


func _begin() -> SurfaceTool:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)
	return s


func _add(top: Node3D, n: String, s: SurfaceTool) -> void:
	s.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	s.set_material(m)
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = s.commit()
	top.add_child(mi)
	mi.owner = top


func _box(s: SurfaceTool, c: Vector3, size: Vector3, col: Color, rot: Basis = Basis()) -> void:
	var h := size * 0.5
	var p: Array[Vector3] = []
	for i in 8:
		p.append(c + rot * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	for f: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		for tri: Array in [[0, 1, 2], [0, 2, 3], [2, 1, 0], [3, 2, 0]]:
			for k: int in tri:
				s.set_color(col)
				s.add_vertex(p[f[k]])
