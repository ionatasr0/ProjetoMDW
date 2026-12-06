class_name MeshKit
extends RefCounted
## Kit de geometria procedural low-poly com cor por vértice.
## Combina várias formas em UMA malha (um draw call), essencial para desempenho no Android.
## Arte PROVISÓRIA original — ver ASSET_MANIFEST.md para substituição por modelos GLB.

static var _mat_cache: Dictionary = {}
static var _world_mat: ShaderMaterial
static var _vc_mat: StandardMaterial3D
static var _vc_unshaded: StandardMaterial3D


## Material de cenário: cor por vértice + sujeira procedural (shader leve).
static func world_material() -> ShaderMaterial:
	if _world_mat == null:
		_world_mat = ShaderMaterial.new()
		_world_mat.shader = load("res://shaders/world.gdshader")
	return _world_mat


## Material de personagens/objetos móveis: cor por vértice, iluminação por vértice (visual retrô, barato).
static func vc_material() -> StandardMaterial3D:
	if _vc_mat == null:
		_vc_mat = StandardMaterial3D.new()
		_vc_mat.vertex_color_use_as_albedo = true
		_vc_mat.roughness = 0.85
		_vc_mat.metallic_specular = 0.2
	return _vc_mat


static func vc_unshaded() -> StandardMaterial3D:
	if _vc_unshaded == null:
		_vc_unshaded = StandardMaterial3D.new()
		_vc_unshaded.vertex_color_use_as_albedo = true
		_vc_unshaded.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _vc_unshaded


static func mat(color: Color, emission: float = 0.0, transparent: bool = false) -> StandardMaterial3D:
	var key := "%s_%.2f_%s" % [color.to_html(), emission, transparent]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if transparent or color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cache[key] = m
	return m


static func mesh_instance(mesh: Mesh, material: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material if material != null else vc_material()
	return mi


## Construtor de malhas combinadas.
class Builder:
	var st := SurfaceTool.new()
	var tris := 0
	var xform := Transform3D.IDENTITY

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func _tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
		# Godot considera frente a ordem horária vista de fora: (b-a)x(c-a) deve apontar para dentro.
		if (b - a).cross(c - a).dot(n) > 0.0:
			var t := b
			b = c
			c = t
		for v in [a, b, c]:
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(v)
		tris += 1

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, n: Vector3 = Vector3.ZERO) -> void:
		a = xform * a
		b = xform * b
		c = xform * c
		d = xform * d
		if n == Vector3.ZERO:
			n = (b - a).cross(c - a).normalized()
		else:
			n = (xform.basis * n).normalized()
		_tri(a, b, c, n, col)
		_tri(a, c, d, n, col)

	## Caixa centrada em `center`, com rotação opcional (basis local).
	func box(center: Vector3, size: Vector3, col: Color, basis: Basis = Basis.IDENTITY, shade_top: bool = true) -> void:
		var h := size * 0.5
		var corners: Array[Vector3] = []
		for i in 8:
			var p := Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z)
			corners.append(center + basis * p)
		var top := col.lightened(0.08) if shade_top else col
		var side := col
		var bottom := col.darkened(0.3)
		# +X, -X, +Y, -Y, +Z, -Z
		quad(corners[1], corners[3], corners[7], corners[5], side.darkened(0.05), basis * Vector3.RIGHT)
		quad(corners[0], corners[4], corners[6], corners[2], side.darkened(0.12), basis * Vector3.LEFT)
		quad(corners[2], corners[6], corners[7], corners[3], top, basis * Vector3.UP)
		quad(corners[0], corners[1], corners[5], corners[4], bottom, basis * Vector3.DOWN)
		quad(corners[4], corners[5], corners[7], corners[6], side, basis * Vector3.BACK)
		quad(corners[0], corners[2], corners[3], corners[1], side.darkened(0.08), basis * Vector3.FORWARD)

	## Prisma de n lados (cilindro low-poly) em pé, centrado na base.
	func prism(base_center: Vector3, radius: float, height: float, col: Color, sides: int = 6, top_radius: float = -1.0, basis: Basis = Basis.IDENTITY) -> void:
		if top_radius < 0.0:
			top_radius = radius
		var top_c := base_center + basis * Vector3(0, height, 0)
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var b0 := base_center + basis * Vector3(cos(a0) * radius, 0, sin(a0) * radius)
			var b1 := base_center + basis * Vector3(cos(a1) * radius, 0, sin(a1) * radius)
			var t0 := base_center + basis * Vector3(cos(a0) * top_radius, height, sin(a0) * top_radius)
			var t1 := base_center + basis * Vector3(cos(a1) * top_radius, height, sin(a1) * top_radius)
			var mid := (a0 + a1) * 0.5
			var n := basis * Vector3(cos(mid), (radius - top_radius) / maxf(height, 0.01), sin(mid)).normalized()
			quad(b0, b1, t1, t0, col.darkened(0.06 * float(i % 2)), n)
			if top_radius > 0.001:
				_tri(xform * top_c, xform * t1, xform * t0, (xform.basis * (basis * Vector3.UP)).normalized(), col.lightened(0.06))

	## Esfera low-poly (lat-long).
	func sphere(center: Vector3, radius: Vector3, col: Color, segs: int = 6, rings: int = 4) -> void:
		for r in rings:
			var v0 := PI * r / rings - PI * 0.5
			var v1 := PI * (r + 1) / rings - PI * 0.5
			for s in segs:
				var u0 := TAU * s / segs
				var u1 := TAU * (s + 1) / segs
				var p00 := center + Vector3(cos(v0) * cos(u0) * radius.x, sin(v0) * radius.y, cos(v0) * sin(u0) * radius.z)
				var p01 := center + Vector3(cos(v0) * cos(u1) * radius.x, sin(v0) * radius.y, cos(v0) * sin(u1) * radius.z)
				var p10 := center + Vector3(cos(v1) * cos(u0) * radius.x, sin(v1) * radius.y, cos(v1) * sin(u0) * radius.z)
				var p11 := center + Vector3(cos(v1) * cos(u1) * radius.x, sin(v1) * radius.y, cos(v1) * sin(u1) * radius.z)
				var n := ((p00 + p01 + p10 + p11) * 0.25 - center).normalized()
				var c := col.lightened(0.05) if (r + s) % 2 == 0 else col
				quad(p00, p01, p11, p10, c, n)

	## Telhado de duas águas sobre um retângulo (largura em X, profundidade em Z).
	func gable_roof(center: Vector3, w: float, d: float, h: float, col: Color, overhang: float = 0.35) -> void:
		var hw := w * 0.5 + overhang
		var hd := d * 0.5 + overhang
		var a := center + Vector3(-hw, 0, -hd)
		var b := center + Vector3(hw, 0, -hd)
		var c := center + Vector3(hw, 0, hd)
		var dd := center + Vector3(-hw, 0, hd)
		var r0 := center + Vector3(-hw, h, 0)
		var r1 := center + Vector3(hw, h, 0)
		quad(a, b, r1, r0, col.darkened(0.1), Vector3(0, hd, -h).normalized())
		quad(dd, r0, r1, c, col, Vector3(0, hd, h).normalized())
		_tri(xform * a, xform * r0, xform * dd, (xform.basis * Vector3.LEFT), col.darkened(0.2))
		_tri(xform * b, xform * c, xform * r1, (xform.basis * Vector3.RIGHT), col.darkened(0.2))

	func commit() -> ArrayMesh:
		if tris == 0:
			return null
		return st.commit()
