class_name AstraFieldCar
extends CharacterBody3D

const MODEL := preload("res://assets/models/astra/perua.glb")
var speed: float = 0.0
var charge: float = 100.0
var condition: float = 100.0
var authorization: Callable
var driver: PlayerController
var cargo := Inventory.new(10, 65.0)


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	add_child(MODEL.instantiate())
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.78, 1.45, 3.85)
	hit.shape = box
	hit.position.y = .76
	add_child(hit)
	add_child(BlobShadow.make(2.8))


func board(actor: PlayerController) -> bool:
	if authorization.is_valid() and not authorization.call():
		return false
	if driver or actor.global_position.distance_to(global_position) > 3.4:
		return false
	driver = actor
	driver.set_physics_process(false)
	driver.visible = false
	driver.collision_layer = 0
	driver.global_position = global_position
	return true


func disembark() -> bool:
	if not driver or absf(speed) > 1.5:
		return false
	var capsule := CapsuleShape3D.new()
	capsule.radius = .32
	capsule.height = 1.75
	for side in [1.0, -1.0]:
		var at := to_global(Vector3(float(side) * 1.55, .17, 0))
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.transform.origin = at + Vector3.UP * .875
		query.collision_mask = 1
		if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			continue
		driver.global_position = at
		driver.velocity = Vector3.ZERO
		driver.collision_layer = 2
		driver.visible = true
		driver.set_physics_process(true)
		driver = null
		speed = 0.0
		return true
	return false


func _physics_process(delta: float) -> void:
	var control := driver.input_vector() if driver else Vector2.ZERO
	var thrust := -control.y if charge > 0 and condition > 0 else 0.0
	speed = move_toward(speed, thrust * (10.0 if thrust > 0 else 4.0), delta * (4.8 if absf(thrust) > .1 else 8.0))
	rotate_y(-control.x * clampf(speed / 3.0, -1.0, 1.0) * delta * 1.6)
	var motion := -global_basis.z * speed
	velocity = Vector3(motion.x, velocity.y - 12.0 * delta, motion.z)
	move_and_slide()
	if is_on_wall() and absf(speed) > 2.0:
		condition = maxf(0.0, condition - absf(speed) * .8)
		speed = 0.0
	charge = maxf(0.0, charge - absf(speed) * delta * .075)
	if driver:
		driver.global_position = global_position


func serialize() -> Dictionary:
	return {"x": position.x, "z": position.z, "yaw": rotation.y, "charge": charge,
		"condition": condition, "cargo": cargo.to_dict()}


func restore(state: Dictionary) -> void:
	position = Vector3(float(state.get("x", -7)), .16, float(state.get("z", 2)))
	rotation.y = float(state.get("yaw", -PI/2))
	charge = float(state.get("charge", 100))
	condition = float(state.get("condition", 100))
	if state.has("cargo"):
		cargo.from_dict(state.cargo)
