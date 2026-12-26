class_name Burden
extends Node3D
## A crate or a single thing in the player's hands. It is only seen: the bodies are gone meanwhile, see CargoAshore.

var bundle: CargoLoad
var _shown := ""
var _model: Node3D


func _init(what: CargoLoad) -> void:
	bundle = what


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	show_things()


## Half the size of the box around it, in metres.
func half_size() -> Vector3:
	if not bundle.is_crate:
		var size: Vector2 = bundle.things[0].look().get("model", Vector2(0.24, 0.24))
		return Vector3(size.y * 0.5, size.y * 0.28, size.x * 0.42) * Island.DOCK
	return CrateBody.SIZE * 0.5


## Shows the things again once they look different.
func show_things() -> void:
	var key := ""
	for thing in bundle.things:
		key += "%s %d|" % [thing.kind, thing.shade()]
	if key == _shown and _model:
		return
	_shown = key
	if _model:
		_model.queue_free()
	_model = Node3D.new()
	add_child(_model)
	if bundle.is_crate:
		_show(CargoModels.crate(), Transform3D.IDENTITY)
		for thing in bundle.things:
			_show(CargoModels.mesh_of(thing), bundle.spots.get(thing, Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0))))
	elif bundle.things:
		var fish := CargoModels.lying(bundle.things[0])
		fish.scale = Vector3.ONE * Island.DOCK
		fish.position.y = half_size().y
		_model.add_child(fish)


func _show(mesh: Mesh, at: Transform3D) -> void:
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	shown.transform = at * Transform3D(Basis.from_scale(Vector3.ONE * Island.DOCK), Vector3.ZERO)
	_model.add_child(shown)


## Holds it in front of a body in this pose. The hands go where it can be held.
func hold_in(pose: BodyPose) -> void:
	var rise := pose.hips.y - BodyPose.HIP_HEIGHT
	# The load makes one lean back.
	pose.spine.x += 0.12 if bundle.is_heavy() else 0.03
	if not bundle.is_crate:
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
