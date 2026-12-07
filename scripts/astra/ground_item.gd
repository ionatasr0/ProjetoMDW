class_name AstraGroundItem
extends RigidBody3D

const MODELS := {
	"bateria": preload("res://assets/models/astra/bateria.glb"),
	"agua_garrafa": preload("res://assets/models/astra/agua.glb"),
	"sucata": preload("res://assets/models/astra/sucata.glb")
}
var item_id: String
var amount: int
var durability: float
var record: Dictionary


func configure(entry: Dictionary) -> void:
	record = entry
	item_id = str(entry.id)
	amount = int(entry.qty)
	durability = float(entry.get("dur", -2))
	position = Vector3(entry.x, entry.y, entry.z)
	freeze = bool(entry.get("settled", false))


func _ready() -> void:
	collision_layer = 32
	collision_mask = 1
	lock_rotation = true
	var model: PackedScene = MODELS.get(item_id, preload("res://assets/models/props/caixa_item.glb"))
	var mesh := model.instantiate() as Node3D
	if not MODELS.has(item_id):
		mesh.scale = Vector3.ONE * .55
	add_child(mesh)
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.44,.43,.35)
	hit.shape = box
	add_child(hit)
	add_child(Scannable.make("item", item_id, Vector3.UP * .2))
	sleeping_state_changed.connect(_settle)


func _settle() -> void:
	if sleeping:
		set_deferred("freeze", true)
		sync()


func sync() -> void:
	record.merge({"x": position.x, "y": position.y, "z": position.z, "qty": amount,
		"settled": freeze or sleeping}, true)


func collect() -> int:
	var before := amount
	amount = Game.inventory.add(item_id, amount, durability)
	sync()
	return before - amount
