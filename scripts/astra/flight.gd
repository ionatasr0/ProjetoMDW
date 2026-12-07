extends Node3D
## Short playable ferry flight. Runways are the only valid touchdown zones.
const STRIP_Z := {"ilheus":0.0, "maceio":-365.0}
var origin: String
var aircraft: Node3D
var camera := Camera3D.new()
var stick := VirtualJoystick.new()
var speed := 0.0
var powered := false
var altitude := 0.0
var airborne := false
var heading := 0.0
var status := Label.new()
var throttle := Button.new()
var leave := Button.new()


func _ready() -> void:
	origin = str(Game.world.get("region","ilheus"))
	if not STRIP_Z.has(origin):
		origin = "ilheus"
	add_child(preload("res://assets/models/astra/aerodromos.glb").instantiate())
	aircraft = preload("res://assets/models/astra/aviao.glb").instantiate()
	add_child(aircraft)
	add_child(camera)
	camera.current = true
	camera.far = 550
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-48,-23,0)
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	world_env.environment = env
	add_child(world_env)
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(stick)
	var panel := PanelContainer.new()
	panel.position = Vector2(24,20)
	panel.add_theme_stylebox_override("panel",CraftingPanel._sb(Color("#132629"),Color("#ae9f72"),10))
	ui.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",16)
	panel.add_child(row)
	row.add_child(status)
	for b: Button in [throttle,leave]:
		b.custom_minimum_size = Vector2(150,60)
		row.add_child(b)
	throttle.pressed.connect(_toggle_power)
	leave.pressed.connect(_disembark)
	_reset()
	_refresh()


func _reset() -> void:
	altitude = 0.0
	speed = 0.0
	powered = false
	airborne = false
	heading = 0.0 if origin=="ilheus" else PI
	aircraft.position = Vector3(0,.05,float(STRIP_Z[origin]) + (44 if origin=="ilheus" else -44))
	aircraft.rotation = Vector3(0,heading,0)
	_follow(1.0)


func landing_site(at: Vector3) -> String:
	for city: String in STRIP_Z:
		if absf(at.x) < 6.6 and absf(at.z-float(STRIP_Z[city])) < 60:
			return city
	return ""


func _toggle_power() -> void:
	powered = not powered
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("run"):
		_toggle_power()
	elif event.is_action_pressed("interact") and not leave.disabled:
		_disembark()


func _physics_process(delta: float) -> void:
	var control := stick.get_vector()
	if control.length() < .08:
		control = Input.get_vector("move_left","move_right","move_up","move_down")
	advance(control,delta)
	_follow(delta)
	_refresh()


func advance(control: Vector2, delta: float) -> void:
	speed = move_toward(speed,28.0 if powered else (11.0 if airborne else 0.0),delta*(5.5 if powered else 8.0))
	heading -= control.x * delta * (.73 if airborne else .41) * clampf(speed/5,0,1)
	var climb := -control.y * 8.0
	if speed < 13:
		climb = minf(climb,-3)
	if speed >= 13 or airborne:
		altitude = clampf(altitude+climb*delta,0,45)
	aircraft.position += Vector3.FORWARD.rotated(Vector3.UP,heading)*speed*delta
	aircraft.position.y = .05+altitude
	aircraft.rotation = Vector3(-control.y*.12 if airborne else 0,heading,-control.x*.32 if airborne else 0)
	if altitude > .3:
		airborne = true
	elif altitude <= 0:
		airborne = false
		if landing_site(aircraft.position).is_empty():
			_reset()
	if absf(aircraft.position.x)>150 or aircraft.position.z < -510 or aircraft.position.z>145:
		_reset()


func _follow(delta: float) -> void:
	var offset := Vector3(4,5.8,13).rotated(Vector3.UP,heading)
	camera.position = camera.position.lerp(aircraft.position+offset,minf(1,delta*6))
	camera.look_at(aircraft.position + Vector3.UP)


func _refresh() -> void:
	var strip := landing_site(aircraft.position)
	status.text = "%s   •   %d km/h   •   %.0f m\nJoystick ↑ subir  ↓ descer  ↔ virar" % [
		("Ilhéus" if strip=="ilheus" else "Maceió") if strip!="" else "Corredor costeiro",int(speed*3.6),altitude]
	throttle.text = "Reduzir motor" if powered else "Acelerar"
	leave.text = "Desembarcar"
	leave.disabled = airborne or speed>1 or strip.is_empty()


func _disembark() -> void:
	var strip := landing_site(aircraft.position)
	if airborne or speed>1 or strip.is_empty():
		return
	Game.world.astra_interior = false
	Game.world.region = strip
	Game.region_state(strip).position = [10.5,.45,8.6]
	SceneRouter.goto("res://scenes/astra/expedition.tscn")
