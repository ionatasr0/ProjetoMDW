class_name Stylize
extends RefCounted
## Converte materiais comuns (BaseMaterial3D) para o sombreamento estilizado do MDW
## (shaders/stylized_lit.gdshader): luz suave, mapa de normais, sombra fria, contorno de luz.

const SHADER := preload("res://shaders/stylized_lit.gdshader")


static func material_from(src: Material, rim: float = 0.35, ground_ao: float = 0.35) -> Material:
	if not (src is BaseMaterial3D):
		return src  # shaders próprios (ex.: tela do Orion) ficam como estão
	var b := src as BaseMaterial3D
	if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return src  # sombra-mancha, luzes "acesas" e afins ficam como estão
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_color", b.albedo_color)
	if b.albedo_texture:
		m.set_shader_parameter("albedo_tex", b.albedo_texture)
	if b.normal_enabled and b.normal_texture:
		m.set_shader_parameter("normal_tex", b.normal_texture)
		m.set_shader_parameter("use_normal", true)
	m.set_shader_parameter("use_vertex_color", b.vertex_color_use_as_albedo)
	m.set_shader_parameter("rim_strength", rim)
	m.set_shader_parameter("ground_ao", ground_ao)
	if b.emission_enabled:
		m.set_shader_parameter("emission_color", Vector3(b.emission.r, b.emission.g, b.emission.b) * b.emission_energy_multiplier)
	return m


## Aplica em todas as malhas abaixo de `root` (menos as listadas em `skip`).
static func apply_tree(root: Node, rim: float = 0.35, ground_ao: float = 0.35, skip: Array[String] = []) -> void:
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or skip.has(String(mi.name)):
			continue
		apply_mesh(mi, rim, ground_ao)


static func apply_mesh(mi: MeshInstance3D, rim: float = 0.35, ground_ao: float = 0.35) -> void:
	for s in mi.mesh.get_surface_count():
		var src: Material = mi.get_surface_override_material(s)
		if src == null:
			src = mi.mesh.surface_get_material(s)
		if src is BaseMaterial3D:
			mi.set_surface_override_material(s, material_from(src, rim, ground_ao))
