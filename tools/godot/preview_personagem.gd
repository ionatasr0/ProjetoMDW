extends SceneTree
## Captura do personagem de perto (frente e costas), para revisar o modelo.
## xvfb-run -a godot --path . --resolution 900x600 --script res://tools/godot/preview_personagem.gd -- --out=/tmp/p.png [--anim=Walk] [--t=0.3]
func _init() -> void:
	var out := "/tmp/personagem.png"
	var anim := "Idle"
	var t := 0.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--anim="): anim = a.substr(7)
		elif a.begins_with("--t="): t = float(a.substr(4))
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.45, 0.42, 0.38)
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.85, 0.7)
	sun.light_energy = 1.3
	w.add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, Vector3(-0.5, -0.8, -0.6), Vector3.UP)
	for k in 2:
		var c: Node3D = (load("res://assets/models/personagens/caio.glb") as PackedScene).instantiate()
		CharAnims.apply(c)
		w.add_child(c)
		c.position = Vector3(-0.45 + k * 0.9, 0, 0)
		c.rotation.y = 0.0 if k == 0 else PI
		Stylize.apply_tree(c, 0.4, 0.25)
		var ap: AnimationPlayer = c.find_child("AnimationPlayer", true, false)
		ap.play(anim)
		ap.seek(t, true)
		ap.pause()
	var cam := Camera3D.new()
	cam.fov = 30
	w.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.35, 3.6), Vector3(0, 1.0, 0), Vector3.UP)
	for i in 8:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out)
	quit()
