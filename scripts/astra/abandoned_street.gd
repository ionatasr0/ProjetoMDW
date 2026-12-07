class_name AstraAbandonedStreet
extends Node3D
## Service road behind the existing blocks, joined to both cross streets.
const ROAD := Rect2(-25, -20.8, 50, 4.6)
const WEST := -25.0
const EAST := 25.0
const CENTER_Z := -18.5
const BARRIER := Vector3(11.5,0.05,-16.65)
const WRECK := Vector3(-8.0,0.04,-20.1)
const NAMES := {"ilheus":"Travessa das Balanças", "maceio":"Rua da Viação",
	"ilheus_interior":"Caminho da Secagem", "maceio_interior":"Alameda dos Laboratórios"}
var sector: String
var scatter := DebrisScatter.new()


func _ready() -> void:
	var street := MeshKit.Builder.new()
	street.box(Vector3(0,.012,CENTER_Z),Vector3(50,.044,4.6),Color("#545650"))
	# Join the cross streets in the inland sectors, where their original paving ends early.
	for x: float in [WEST,EAST]:
		street.box(Vector3(x,.017,-17.1),Vector3(5.9,.045,7.4),Color("#555751"))
	for x in range(-23,24,3):
		street.box(Vector3(x,.045,-20.46),Vector3(1.65,.012,.085),Color("#b3a472"))
	var sidewalk := Vector3(0,.115,-21.6)
	street.box(sidewalk,Vector3(46,.24,1.6),Color("#ae9f84"))
	_solid(self,sidewalk,Vector3(46,.24,1.6))
	for x in [-20,0,20]:
		street.box(Vector3(x,.244,-21.54),Vector3(.52,.015,.52),Color("#656960"))
	add_child(MeshKit.mesh_instance(street.commit(),MeshKit.world_material()))
	_loading_yards()
	_wreck()
	_barriers()
	_sign(Vector3(WEST+3,.05,-17.0),NAMES[sector])
	_sign(Vector3(EAST-3,.05,-17.0), "←  " + str(NAMES[sector]))
	scatter.seed_value = sector.hash()
	scatter.zones = [
		{"rect":Rect2(-22,-20.7,44,.75),"count":58,"scale":1.2,
			"items":{"Papel":3,"Folhas":3,"Garrafa":1,"Asfalto_Lasca":3}},
		{"rect":Rect2(-22,-16.65,44,.65),"count":7,"piles":5,"radius":.65,
			"items":{"Tijolo_Meio":3,"Reboco_Caido":4,"Tabua":1}},
		{"rect":Rect2(-44,-3.65,88,.55),"count":54,"items":{"Folhas":3,"Lata":1,"Asfalto_Lasca":3}}]
	scatter.exclude = [[WRECK,2.5], [BARRIER,1.2], [Vector3(WEST,0,-6),2]]
	scatter.puddle_rect = Rect2(-4,-20.31,9,1)
	add_child(scatter)


func _wreck() -> void:
	var wreck := StaticBody3D.new()
	wreck.name = "PeruaAbandonada"
	wreck.position = WRECK
	wreck.rotation.y = 1.37
	add_child(wreck)
	var car := preload("res://assets/models/astra/perua.glb").instantiate() as Node3D
	car.rotation.z = -.1
	car.position.y = -.13
	wreck.add_child(car)
	var rust := ShaderMaterial.new()
	rust.shader = preload("res://shaders/astra_wreck.gdshader")
	rust.set_shader_parameter("wear",preload("res://assets/materials/decay_mask.png"))
	for node in car.find_children("*","MeshInstance3D",true,false):
		(node as MeshInstance3D).material_override = rust
	_solid(wreck,Vector3(0,.65,0),Vector3(1.8,1.35,3.9))


func _barriers() -> void:
	var kit := preload("res://assets/models/props/rua.glb").instantiate()
	var barrier_model := kit.find_child("Barreira",true,false) as MeshInstance3D
	var cone_model := kit.find_child("Cone",true,false) as MeshInstance3D
	var stop := StaticBody3D.new()
	stop.name = "Barreira"
	stop.position = BARRIER
	stop.rotation.y = -.2
	add_child(stop)
	var barrier := MeshKit.mesh_instance(barrier_model.mesh,barrier_model.mesh.surface_get_material(0))
	stop.add_child(barrier)
	_solid(stop,Vector3(0,.4,0),Vector3(2,.8,.6))
	for offset in [Vector3(-1.65,0,.12),Vector3(1.7,0,-.22)]:
		var cone := MeshKit.mesh_instance(cone_model.mesh,cone_model.mesh.surface_get_material(0))
		cone.position = BARRIER+offset
		add_child(cone)
	kit.free()


func _sign(at: Vector3, value: String) -> void:
	var post := MeshKit.Builder.new()
	post.prism(Vector3.ZERO,.062,2.4,Color("#6f736c"))
	post.box(Vector3(0,2.25,0),Vector3(3.4,.53,.1),Color("#315a57"))
	var model := MeshKit.mesh_instance(post.commit())
	model.position = at
	add_child(model)
	var caption := Label3D.new()
	caption.text = value
	caption.font_size = 48
	caption.pixel_size = .004
	caption.outline_size = 3
	caption.position = Vector3(0,2.25,.061)
	model.add_child(caption)


func _solid(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var body := parent as StaticBody3D
	if not body:
		body = StaticBody3D.new()
		parent.add_child(body)
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	hit.shape = box
	hit.position = center
	body.add_child(hit)

# Back entrances face the service road. Keep all detail south of the circulation lane.
func _loading_yards() -> void:
	var details := MeshKit.Builder.new()
	var metal := Color("#4c645f")
	var trim := Color("#97886d")
	for x: float in [-36,-13,3,36]:
		var z := -15.74
		details.box(Vector3(x,1.38,z),Vector3(3.4,2.72,.12),Color("#313d3d"))
		for i in 14:
			var width := 3.12 if i!=2 else 2.68
			details.box(Vector3(x,.26+i*.17,z-.10),Vector3(width,.125,.095),metal.lightened(.03*(i%3)))
		details.box(Vector3(x,2.88,z-.4),Vector3(4.15,.12,1.05),trim,Basis(Vector3.RIGHT,-.12))
		for dx: float in [-2.7,2.7]:
			details.prism(Vector3(x+dx,.08,z-.07),.071,3.3,Color("#6e695a"),8)
			details.box(Vector3(x+dx,2.09,z-.11),Vector3(.54,.43,.13),Color("#434b48"))
			for i in 3:
				details.box(Vector3(x+dx,1.95+i*.1,z-.2),Vector3(.49,.033,.06),trim)
	# A roofed workbench, rear fence and torn rails distinguish the survey station from the street.
	var station_x := -12.0 if sector.begins_with("ilheus") else 12.0
	for dx: float in [-2.0,2.0]:
		var at := Vector3(station_x+dx,.23,-22.45)
		details.prism(at,.085,2.65,metal,8)
		_solid(self,at+Vector3.UP*1.28,Vector3(.18,2.56,.18))
	details.box(Vector3(station_x,2.95,-21.95),Vector3(4.8,.14,2.35),Color("#926f58"),Basis(Vector3.RIGHT,-.11))
	for i in 15:
		details.box(Vector3(station_x-2.2+i*.31,3.04,-21.95),Vector3(.055,.048,2.35),trim,Basis(Vector3.RIGHT,-.11))
	for x in range(-21,22,3):
		details.box(Vector3(x,.93,-23.5),Vector3(.13,1.85,.13),Color("#665d4b"))
		if x in [-9,12]:
			continue
		for y: float in [.52,1.18]:
			details.box(Vector3(x+1.5,y,-23.5),Vector3(3.04,.17,.09),Color("#877557"))
		_solid(self,Vector3(x+1.5,.69,-23.5),Vector3(3,1.38,.12))
	add_child(MeshKit.mesh_instance(details.commit(),MeshKit.world_material()))
