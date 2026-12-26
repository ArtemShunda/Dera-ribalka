class_name LooseThing
extends RigidBody3D
## A fish or another thing from the hold, ashore: it falls, slides and can be picked up.

## Physics layer of these things. The player walks through them, but they lie on everything.
const LAYER := 4

var thing: Cargo
## Whether the player had it in their hands. What was never touched does not get lost.
var was_handled := false
var _shown := -1
var _model := MeshInstance3D.new()


func _init(what: Cargo) -> void:
	thing = what
	collision_layer = LAYER
	collision_mask = 1 | LAYER
	mass = maxf(what.weight(), 1.0)
	linear_damp = 0.3
	angular_damp = 2.5
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.15 if what.kind == "Ice" else 0.75
	var shape := BoxShape3D.new()
	shape.size = size_of(what)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
	_model.scale = Vector3.ONE * Island.DOCK
	add_child(_model)
	refresh()


## Width, height and length ashore, a little less than what is seen, as fish are soft.
static func size_of(what: Cargo) -> Vector3:
	if what.kind == "Ice":
		return Vector3(0.17, 0.12, 0.14) * Island.DOCK
	if what.kind == "Rope":
		return Vector3(0.22, 0.08, 0.22) * Island.DOCK
	var long: Vector2 = what.look().model
	return Vector3(long.y * 0.5, long.y * 0.85, long.x * 0.8) * Island.DOCK


## Looks as fresh as it is.
func refresh() -> void:
	if thing.shade() != _shown:
		_shown = thing.shade()
		_model.mesh = CargoModels.mesh_of(thing)
