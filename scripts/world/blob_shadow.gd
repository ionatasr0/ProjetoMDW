class_name BlobShadow
extends MeshInstance3D
## Sombra-mancha barata para objetos dinâmicos: projeta-se no chão por raycast.
## O cenário estático usa sombras pré-calculadas (lightmap), então não há mapa de sombras.

const SHADER := preload("res://shaders/blob_shadow.gdshader")

var max_drop: float = 6.0
var strength: float = 0.55


static func make(size: float, p_strength: float = 0.55) -> BlobShadow:
	var b := BlobShadow.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.orientation = PlaneMesh.FACE_Y
	b.mesh = q
	b.strength = p_strength
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("strength", p_strength)
	b.material_override = m
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.top_level = true
	return b


func _physics_process(_delta: float) -> void:
	var p := get_parent() as Node3D
	if p == null or not is_inside_tree():
		return
	var from: Vector3 = p.global_position + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * max_drop, 1)
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		visible = false
		return
	visible = true
	var hp: Vector3 = hit["position"]
	global_position = hp + Vector3.UP * 0.03
	var h: float = from.y - 0.5 - hp.y
	var k: float = clampf(1.0 - h / max_drop, 0.25, 1.0)
	(material_override as ShaderMaterial).set_shader_parameter("strength", strength * k)
	scale = Vector3.ONE * lerpf(1.3, 1.0, k)
