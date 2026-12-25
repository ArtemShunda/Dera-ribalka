class_name PlayerBody
extends Node3D
## The player's body: stiff low-poly parts, joined at runtime. Give it a BodyPose and it bends
## the elbows and knees so that hands and feet end up where the pose wants them.

const SHOULDER := Vector3(0.2, 0.45, 0)
const HIP := Vector3(0.095, -0.02, 0)
const NECK := Vector3(0, 0.52, 0)
const UPPER_ARM := 0.32
const FOREARM := 0.36
const THIGH := 0.43
const SHIN := 0.43
const ANKLE := 0.08
## Half the width of a coat at its hem, how far that is below the hips, and half its depth.
const HEM := Vector3(0.235, 0.2, 0.205)

## What this body wears. Change it with wear().
var look: PlayerLook

## Children have larger heads for their size.
var head_size := 1.0

var _parts := {}


func _ready() -> void:
	for part: String in ["torso", "skirt", "head"]:
		_add(part)
	for i in 2:
		for part: String in ["upper_arm", "forearm", "thigh", "shin", "foot"]:
			_add("%s_%d" % [part, i])
	wear(look if look else PlayerLook.mine())
	apply(BodyPose.new())


func wear(new_look: PlayerLook) -> void:
	look = new_look
	var meshes := Wardrobe.new(look).meshes()
	for part: String in _parts:
		_parts[part].mesh = meshes[part.trim_suffix("_0").trim_suffix("_1")]


## Seen through its own eyes: the head only casts a shadow.
func hide_head() -> void:
	_parts.head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func apply(pose: BodyPose) -> void:
	var torso := Transform3D(Basis.from_euler(pose.spine), pose.hips)
	_parts.torso.transform = torso
	# The head stays level when the back bends.
	_parts.head.transform = Transform3D(Basis.from_euler(Vector3(pose.spine.x * 0.25, pose.spine.y, 0) + pose.head).scaled(Vector3.ONE * head_size), torso * NECK)
	for i in 2:
		var side := i * 2.0 - 1.0
		var mirror := Vector3(side, 1, 1)
		_limb("upper_arm_%d" % i, "forearm_%d" % i, torso * (SHOULDER * mirror), pose.hands[i], UPPER_ARM, FOREARM,
				torso.basis * Vector3(side * 0.55, -0.8, 0.45))
		var foot := Basis(Vector3.UP, -side * 0.12) * Basis(Vector3.RIGHT, pose.toes[i])
		var ankle := pose.feet[i] + Vector3(0, ANKLE, 0)
		ankle = _limb("thigh_%d" % i, "shin_%d" % i, pose.hips + HIP * mirror, ankle, THIGH, SHIN, Vector3(side * 0.15, 0.1, -1))
		_parts["foot_%d" % i].transform = Transform3D(foot, ankle)
	_drape(pose)


## The coat hangs from the hips, and gives way to the thighs.
func _drape(pose: BodyPose) -> void:
	var front := HEM.z
	var back := HEM.z
	var side := HEM.x
	for i in 2:
		# Where the thigh passes the hem.
		var knee: Vector3 = _parts["shin_%d" % i].position - pose.hips
		var spot := knee * 0.5
		front = maxf(front, -spot.z + 0.095)
		back = maxf(back, spot.z + 0.095)
		side = maxf(side, absf(spot.x) + 0.1)
	front = minf(front, HEM.z * 1.5)
	var drape := Basis(Vector3(side / HEM.x, 0, 0), Vector3(0, 1, (front - back) * 0.5 / HEM.y), Vector3(0, 0, (front + back) * 0.5 / HEM.z))
	_parts.skirt.transform = Transform3D(Basis.from_euler(pose.spine * Vector3(0.2, 0.3, 0.3)) * drape, pose.hips)


## The middle of a palm, to check that it holds what it should.
func palm(side: int) -> Vector3:
	return _parts["forearm_%d" % side].transform * Vector3(0, -FOREARM, 0)


func head_place() -> Transform3D:
	return _parts.head.transform


## Bends a two-part limb towards "pole" so that it ends at "to", or as near as it can reach.
func _limb(upper: String, lower: String, from: Vector3, to: Vector3, upper_length: float, lower_length: float, pole: Vector3) -> Vector3:
	var way := to - from
	var distance := clampf(way.length(), absf(upper_length - lower_length) + 0.05, upper_length + lower_length - 0.004)
	var straight := way.normalized()
	var bend := (pole - straight * pole.dot(straight)).normalized()
	var along := (upper_length * upper_length - lower_length * lower_length + distance * distance) / (2.0 * distance)
	var joint := from + straight * along + bend * sqrt(maxf(upper_length * upper_length - along * along, 0.0))
	var end := from + straight * distance
	_parts[upper].transform = _hang(from, joint, bend)
	_parts[lower].transform = _hang(joint, end, bend)
	return end


## Limb parts hang down from their joint and face the way the joint bends.
func _hang(from: Vector3, to: Vector3, front: Vector3) -> Transform3D:
	var up := (from - to).normalized()
	var back := -(front - up * front.dot(up)).normalized()
	return Transform3D(Basis(up.cross(back), up, back), from)


func _add(part_name: String) -> void:
	var part := MeshInstance3D.new()
	add_child(part)
	_parts[part_name] = part
