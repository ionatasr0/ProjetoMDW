extends Node3D
## Foto dos inimigos lado a lado (frente), com os olhos e o estilo do jogo. Revisão de arte.
## xvfb-run -a godot --path . --resolution 1280x720 res://tools/godot/preview_inimigos.tscn -- --out=/tmp/inimigos.png
var out := "/tmp/inimigos.png"
var n := 0
func _ready() -> void:
	EnemySpawner.enabled = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	var w := Node3D.new()
	add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.3, 0.36, 0.42)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.66, 0.8)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_hdr_threshold = 0.95
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 0.8
	w.add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, Vector3(-0.4, -0.7, -0.6), Vector3.UP)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.35, 0.33, 0.3)
	floor_mi.material_override = fm
	w.add_child(floor_mi)
	var types := ["corredor", "silente", "brutamontes", "saqueador", "drone"]
	for i in types.size():
		var en := Enemy.create(types[i], Vector3(-3.2 + i * 1.6, 0, 0))
		w.add_child(en)
		en.set_physics_process(false)
		en.set_process(false)
		en.rotation.y = 0.0
	var cam := Camera3D.new()
	cam.fov = 40
	w.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.9, 6.8), Vector3(0, 1.0, 0), Vector3.UP)
	cam.current = true
func _process(_d: float) -> void:
	n += 1
	if n == 40:
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
