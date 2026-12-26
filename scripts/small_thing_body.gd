class_name SmallThingBody
extends RigidBody3D
## Something for the satchel that lies on an island. It is frozen until the player lets it fall there.

const SIZES := { "Letter": Vector3(0.22, 0.03, 0.145), "Shell": Vector3(0.18, 0.05, 0.15), "Glass": Vector3(0.12, 0.04, 0.09) }

var thing: SmallThing


func _init(what: SmallThing) -> void:
	thing = what
	collision_layer = LooseThing.LAYER
	collision_mask = 1 | LooseThing.LAYER
	mass = 0.5
	continuous_cd = true
	angular_damp = 3.0
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.9
	var shape := BoxShape3D.new()
	shape.size = SIZES.get(what.kind, Vector3(0.09, 0.03, 0.09))
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
	var model := MeshInstance3D.new()
	model.mesh = SmallThing.mesh_of(what.kind)
	add_child(model)
