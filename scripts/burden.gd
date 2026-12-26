class_name Burden
extends Node3D
## A crate or a single fish off the boat, standing on the ground ashore or in the player's hands.

## How far away one can pick it up.
const REACH := 2.3

var bundle: CargoLoad
var _shown := ""
var _model: Node3D
var _collider := CollisionShape3D.new()


func _init(what: CargoLoad) -> void:
	bundle = what


## Half the size of the box around it, in metres.
func half_size() -> Vector3:
	if bundle.crate == null:
		var size: Vector2 = bundle.things[0].look().get("model", Vector2(0.24, 0.24))
		return Vector3(size.y * 0.5, size.y * 0.28, size.x * 0.42) * Island.DOCK
	return CargoModels.CRATE * 0.5 * Island.DOCK


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var box := BoxShape3D.new()
	box.size = half_size() * 2.0
	_collider.shape = box
	_collider.position.y = half_size().y
	var body := StaticBody3D.new()
	body.add_child(_collider)
	add_child(body)
	show_things()


func set_solid(is_solid: bool) -> void:
	_collider.disabled = not is_solid


## Shows them again once they look different.
func show_things() -> void:
	var key := ""
	for thing in bundle.things:
		key += "%s %d|" % [thing.kind, thing.shade()]
	if key == _shown:
		return
	_shown = key
	if _model:
		_model.queue_free()
	_model = Node3D.new()
	_model.scale = Vector3.ONE * Island.DOCK
	add_child(_model)
	if bundle.crate == null:
		var fish := CargoModels.lying(bundle.things[0])
		fish.position.y = half_size().y / Island.DOCK
		_model.add_child(fish)
	else:
		_model.add_child(CargoModels.filled_crate(bundle.things))


## Holds it in front of a body in this pose. The hands go where it can be held.
func hold_in(pose: BodyPose) -> void:
	var rise := pose.hips.y - BodyPose.HIP_HEIGHT
	# The load makes one lean back.
	pose.spine.x += 0.12
	if bundle.crate == null:
		# Across both forearms, on its belly and with the head a little higher. Small ones lie in the hands.
		var reach := clampf(half_size().z * 0.75, 0.09, 0.27)
		transform = Transform3D(Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, 0.1) * Basis(Vector3.BACK, -PI / 2 + 0.35), Vector3(0.1, 1.14 + rise, -0.37))
		for i in 2:
			pose.hands[i] = Vector3((i * 2 - 1) * reach, 1.0 + rise, -0.37)
			pose.point(i, Vector3(i * 2 - 1, 0.2, -0.3), Vector3((1 - i * 2) * 0.35, 0.15, -1), 0.5)
	else:
		var half := half_size()
		transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.95 + rise, -0.2 - half.z))
		for i in 2:
			pose.hands[i] = Vector3((i * 2 - 1) * (half.x + 0.03), 0.95 + half.y * 0.9 + rise, -0.2 - half.z)
			pose.point(i, Vector3(0, 1, 0.2), Vector3(0, -0.1, -1), 0.7)
