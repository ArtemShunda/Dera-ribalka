class_name CrateBody
extends RigidBody3D
## An open crate ashore. What lies in it are bodies of their own, see LooseThing.

const BOARD := 0.05
## Width, height and length ashore.
const SIZE := CargoModels.CRATE * Island.DOCK


func _init() -> void:
	collision_layer = 1
	collision_mask = 1 | LooseThing.LAYER
	mass = 12.0
	angular_damp = 1.5
	linear_damp = 0.2
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.9
	var model := MeshInstance3D.new()
	model.mesh = CargoModels.crate()
	model.scale = Vector3.ONE * Island.DOCK
	add_child(model)
	_board(Vector3(0, BOARD * 0.5, 0), Vector3(SIZE.x, BOARD, SIZE.z))
	for s: float in [-1.0, 1.0]:
		_board(Vector3(0, SIZE.y * 0.5, s * (SIZE.z - BOARD) * 0.5), Vector3(SIZE.x, SIZE.y, BOARD))
		_board(Vector3(s * (SIZE.x - BOARD) * 0.5, SIZE.y * 0.5, 0), Vector3(BOARD, SIZE.y, SIZE.z))
	# It stands firmly.
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, SIZE.y * 0.25, 0)


func _board(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	add_child(collider)


## Whether something with its middle at this point lies in it, also on top of the heap.
func holds(point: Vector3) -> bool:
	var spot := global_transform.affine_inverse() * point
	return absf(spot.x) < SIZE.x * 0.52 and absf(spot.z) < SIZE.z * 0.52 and spot.y > -0.05 and spot.y < SIZE.y + 0.22


## Whether a point on its boards is on the outside or the rim, not on the inside.
func is_outside(point: Vector3, normal: Vector3) -> bool:
	var spot := global_transform.affine_inverse() * point
	var way := global_basis.inverse() * normal
	return spot.y > SIZE.y - 0.03 or spot.x * way.x + spot.z * way.z > 0.05
