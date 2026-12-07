extends Node

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	Game.new_game("sobrevivente")
	Game.world.region = "maceio" if args.has("--maceio") else "ilheus"
	Game.world["astra_interior"] = args.has("--inland")
	var district = preload("res://scenes/astra/expedition.tscn").instantiate()
	add_child(district)
	if args.has("--pier"):
		district.player.position = Vector3(11,.5,7)
		district.camera.yaw_deg = 140
	if args.has("--inland"):
		district.player.position = Vector3(-22,.3,11)
		district.camera.yaw_deg = 120
	if args.has("--rua"):
		district.player.position = Vector3(-12,.28,-18.75)
		district.camera.snap()
	if args.has("--deposito"):
		district.player.position=AstraQuayDepot.STREET_DOOR
		district.interact()
		district.player.position=MissaoMercado.INTERIOR+Vector3(.8,.12,1)
		district.camera.snap()
	if args.has("--flight"):
		district.queue_free()
		await get_tree().process_frame
		var flight = preload("res://scenes/astra/flight.tscn").instantiate()
		add_child(flight)
		flight.powered = true
		for i in 400:
			flight.advance(Vector2.UP if flight.altitude < 15 else Vector2.ZERO,.016)
	if args.has("--interior"):
		district.player.position = Vector3(-13,.3,-10)
	var samples: Array[float] = []
	for i in 90:
		var before := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		if i >= 30:
			samples.append((Time.get_ticks_usec()-before)/1000.0)
	samples.sort()
	print("Mesa | ", RenderingServer.get_video_adapter_name(), " | 60 frames p50/p95 ms: ",samples[30]," / ",samples[56])
	var out := "/tmp/astra-"+str(Game.world.region)+("-interior" if args.has("--interior") else "-interland" if args.has("--inland") else "-voo" if args.has("--flight") else "")+".png"
	for arg: String in args:
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	get_tree().quit(get_viewport().get_texture().get_image().save_png(out))
