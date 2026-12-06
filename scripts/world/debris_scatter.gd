class_name DebrisScatter
extends Node3D
## Espalha entulho de abandono (assets/models/props/entulho.glb) com MultiMesh (1 draw call por tipo).
## Determinístico (semente fixa): o mesmo mapa sempre fica igual, inclusive no save.
## Cada zona: {rect: Rect2 (x, z), count, items: {nome_da_malha: peso}, tilt, scale}.
## Com "piles": N montes de `count` peças num raio `radius` (escombros caídos das fachadas).
## Visual apenas: sem colisão (o jogador passa por cima de papéis e folhas).

const GLB := "res://assets/models/props/entulho.glb"
const PUDDLE := preload("res://shaders/puddle.gdshader")
const DECAY_MASK := preload("res://assets/materials/decay_mask.png")

var seed_value: int = 1931
var zones: Array = []
var exclude: Array = []          ## [[Vector3 centro, raio], ...]
var puddle_rect: Rect2 = Rect2()
var placed: Dictionary = {}       ## nome -> quantidade (diagnóstico/testes)
var _meshes: Dictionary = {}


func _ready() -> void:
	_load_meshes()
	await get_tree().physics_frame
	_scatter()
	if puddle_rect.size != Vector2.ZERO:
		_puddles()


func _load_meshes() -> void:
	var scene: Node = (load(GLB) as PackedScene).instantiate()
	for n: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var mesh: Mesh = mi.mesh.duplicate()
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, Stylize.material_from(mesh.surface_get_material(s), 0.15, 0.25))
		_meshes[String(mi.name)] = mesh
	scene.free()


func _ground_y(x: float, z: float) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 6.0, z), Vector3(x, -3.0, z))
	q.collision_mask = 1
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.6:
		return NAN  # caiu em parede/objeto alto: não coloca
	return float((hit["position"] as Vector3).y)


func _blocked(p: Vector3) -> bool:
	for e: Array in exclude:
		var c: Vector3 = e[0]
		if Vector2(p.x - c.x, p.z - c.z).length() < float(e[1]):
			return true
	return false


func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var buckets: Dictionary = {}
	for z: Dictionary in zones:
		var r: Rect2 = z["rect"]
		var items: Dictionary = z["items"]
		var total := 0.0
		for k: String in items:
			total += float(items[k])
		var tilt: float = float(z.get("tilt", 0.15))
		var sc: float = float(z.get("scale", 1.0))
		var centers: Array = []
		for pi in int(z.get("piles", 0)):
			centers.append(Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y)))
		var n_items: int = int(z["count"]) * maxi(1, centers.size())
		for i in n_items:
			var pick := rng.randf() * total
			var name := ""
			for k: String in items:
				pick -= float(items[k])
				if pick <= 0.0:
					name = k
					break
			if name == "" or not _meshes.has(name):
				continue
			var p := Vector3(rng.randf_range(r.position.x, r.end.x), 0.0, rng.randf_range(r.position.y, r.end.y))
			if not centers.is_empty():
				var c: Vector2 = centers[i % centers.size()]
				var ang := rng.randf() * TAU
				var rad: float = float(z.get("radius", 0.6)) * sqrt(rng.randf())
				p = Vector3(c.x + cos(ang) * rad, 0.0, c.y + sin(ang) * rad)
			if _blocked(p):
				continue
			var y := _ground_y(p.x, p.z)
			if is_nan(y):
				continue
			p.y = y
			var basis := Basis(Vector3.UP, rng.randf() * TAU)
			basis = basis.rotated(Vector3(1, 0, 0), rng.randf_range(-tilt, tilt))
			basis = basis.scaled(Vector3.ONE * rng.randf_range(0.8, 1.2) * sc)
			if not buckets.has(name):
				buckets[name] = []
			(buckets[name] as Array).append(Transform3D(basis, p))
	for name: String in buckets:
		var list: Array = buckets[name]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[name]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Entulho_" + name
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		placed[name] = list.size()


func _puddles() -> void:
	var cy := _ground_y(puddle_rect.get_center().x, puddle_rect.get_center().y)
	var pm := PlaneMesh.new()
	pm.size = puddle_rect.size
	var mi := MeshInstance3D.new()
	mi.name = "Pocas"
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = PUDDLE
	m.set_shader_parameter("decay_mask", DECAY_MASK)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(puddle_rect.get_center().x, (0.0 if is_nan(cy) else cy) + 0.015, puddle_rect.get_center().y)


func total_placed() -> int:
	var t := 0
	for k: String in placed:
		t += int(placed[k])
	return t
