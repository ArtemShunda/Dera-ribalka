class_name FolkBody
extends Node3D
## The body of one of the new people: a mesh on a skeleton, and a head with eyes that look and
## blink. Give it a BodyPose, and it bends elbows, wrists, fingers and knees so that everything
## ends up where the pose wants it. The other people still have a PlayerBody.

const SHOULDER := Vector3(0.175, 0.46, -0.01)
const HIP := Vector3(0.1, -0.02, 0)
const NECK := Vector3(0, 0.6, -0.03)
const UPPER_ARM := 0.29
const FOREARM := 0.265
const THIGH := 0.43
const SHIN := 0.405
const ANKLE := 0.09
## From the wrist to the middle of the palm, and from the middle of the hand to its skin.
const PALM := 0.088
const GRIP := 0.03
const KNUCKLES := 0.1
const FINGERS := 0.042
const THUMB := Vector3(0, -0.03, -0.035)
## Half the width of the coat at its hem, how far that is below the hips, and half its depth.
const HEM := Vector3(0.228, 0.145, 0.2)
## How far the irises can move, in metres: sideways and up.
const EYE_REACH := Vector2(0.0075, 0.003)

## The first bones belong to the trunk, then each side has its own set.
enum Bone { HEM, PELVIS, TORSO, SIDES }
enum Limb { SHOULDER, UPPER_ARM, ELBOW, FOREARM, HAND, FINGER_1, FINGER_2, THUMB, THIGH, KNEE, SHIN, FOOT, COUNT }

## Where the eyes look, seen from the head: radians to the left, and up.
var gaze := Vector2.ZERO
## Blinks by itself while this is on.
var can_blink := true

var _skeleton := Skeleton3D.new()
var _head := MeshInstance3D.new()
var _irises: Array[MeshInstance3D] = []
var _lids: Array[MeshInstance3D] = []
var _palms: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _curl: Array[float] = [-1.0, -1.0]
var _until_blink := randf_range(1.0, 4.0)
var _blink := 0.0


static func bone(limb: Limb, side: int) -> int:
	return Bone.SIDES + side * Limb.COUNT + limb


## Where a bone is while the mesh is made: standing straight, with hanging arms.
static func rest(index: int) -> Vector3:
	var hips := Vector3(0, BodyPose.HIP_HEIGHT, 0)
	if index < Bone.SIDES:
		return hips
	var mirror := Vector3((index - Bone.SIDES) / Limb.COUNT * 2 - 1, 1, 1)
	var shoulder := hips + SHOULDER * mirror
	var wrist := shoulder + Vector3.DOWN * (UPPER_ARM + FOREARM)
	var hip := hips + HIP * mirror
	match (index - Bone.SIDES) % Limb.COUNT:
		Limb.SHOULDER, Limb.UPPER_ARM: return shoulder
		Limb.ELBOW, Limb.FOREARM: return shoulder + Vector3.DOWN * UPPER_ARM
		Limb.HAND: return wrist
		Limb.FINGER_1: return wrist + Vector3.DOWN * KNUCKLES
		Limb.FINGER_2: return wrist + Vector3.DOWN * (KNUCKLES + FINGERS)
		Limb.THUMB: return wrist + THUMB * mirror
		Limb.THIGH: return hip
		Limb.KNEE, Limb.SHIN: return hip + Vector3.DOWN * THIGH
	return hip + Vector3.DOWN * (THIGH + SHIN)


## "parts" comes from Folk: the body, the head, and an iris and a lid for each eye.
func _init(parts: Dictionary) -> void:
	for i in Bone.SIDES + Limb.COUNT * 2:
		_skeleton.add_bone("bone_%d" % i)
	for side in 2:
		_skeleton.set_bone_parent(bone(Limb.FINGER_1, side), bone(Limb.HAND, side))
		_skeleton.set_bone_parent(bone(Limb.FINGER_2, side), bone(Limb.FINGER_1, side))
		_skeleton.set_bone_parent(bone(Limb.THUMB, side), bone(Limb.HAND, side))
	add_child(_skeleton)
	var body := MeshInstance3D.new()
	body.mesh = parts.body
	var skin := Skin.new()
	for i in _skeleton.get_bone_count():
		skin.add_bind(i, Transform3D(Basis.IDENTITY, -rest(i)))
	body.skin = skin
	# The mesh is made in one pose and seen in others.
	body.custom_aabb = AABB(Vector3(-1.1, -0.4, -1.2), Vector3(2.2, 2.7, 2.4))
	_skeleton.add_child(body)
	body.skeleton = NodePath("..")
	_head.mesh = parts.head
	add_child(_head)
	for i in 2:
		var eye := Node3D.new()
		eye.transform = Folk.eye_place(i * 2.0 - 1.0)
		_head.add_child(eye)
		for part: Array in [[parts.irises[i], _irises], [parts.lids[i], _lids]]:
			var piece := MeshInstance3D.new()
			piece.mesh = part[0]
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			eye.add_child(piece)
			part[1].append(piece)
		_lids[i].position.y = Folk.LID_TOP
		_lids[i].hide()


func _ready() -> void:
	apply(BodyPose.new())


func _process(delta: float) -> void:
	_until_blink -= delta
	if _until_blink <= 0.0 and can_blink:
		_blink = 1.0
		# Now and then twice in a row.
		_until_blink = 0.32 if randf() < 0.15 else randf_range(2.2, 6.0)
	_blink = move_toward(_blink, 0.0, delta / 0.2)
	var shut := sin(_blink * PI)
	for i in 2:
		_lids[i].visible = shut > 0.05
		_lids[i].scale.y = maxf(shut, 0.05)
		# On the face, x runs to the right of the body.
		_irises[i].position = Vector3(clampf(-gaze.x / 0.7, -1.0, 1.0) * EYE_REACH.x, clampf(gaze.y / 0.4, -1.0, 1.0) * EYE_REACH.y, 0)


func apply(pose: BodyPose) -> void:
	var torso := Transform3D(Basis.from_euler(pose.spine), pose.hips)
	var pelvis := Transform3D(Basis.from_euler(pose.pelvis + pose.spine * Vector3(0.3, 0.2, 0.3)), pose.hips)
	_skeleton.set_bone_pose(Bone.TORSO, torso)
	_skeleton.set_bone_pose(Bone.PELVIS, pelvis)
	# The head stays level when the back bends.
	_head.transform = Transform3D(Basis.from_euler(Vector3(pose.spine.x * 0.25, pose.spine.y, pose.spine.z * 0.3) + pose.head), torso * NECK)
	for i in 2:
		_place_arm(i, pose, torso)
	var knees := [_place_leg(0, pose, pelvis), _place_leg(1, pose, pelvis)]
	_drape(pose, pelvis.basis, knees)


## The middle of what a hand holds or touches, seen from the body.
func palm(side: int) -> Vector3:
	return _palms[side]


func head_place() -> Transform3D:
	return _head.transform


func _place_arm(i: int, pose: BodyPose, torso: Transform3D) -> void:
	var side := i * 2.0 - 1.0
	var goal := pose.hands[i]
	var shoulder := torso * (SHOULDER * Vector3(side, 1, 1))
	# Elbows point back and a little out. They come forward when the hand goes up.
	var above := smoothstep(0.0, 0.45, goal.y - shoulder.y)
	var pole := torso.basis * Vector3(side * lerpf(0.45, 1.4, maxf(pose.elbows[i], above * 0.5)), -0.65, lerpf(0.75, -0.25, above))
	# First as if the hand were just the end of the forearm, to see where that points.
	var straight := _bend(shoulder, goal, UPPER_ARM, FOREARM + PALM, pole)
	var ahead := (straight[1] - straight[0]).normalized()
	var turn := _aim(ahead, Vector3(-side * 0.4, maxf(-ahead.z, 0.0) * 1.3, -1))
	var hold := clampf(pose.thumbs[i].length(), 0.0, 1.0)
	if hold > 0.001:
		var fingers := pose.fingers[i] if pose.fingers[i].length() > 0.01 else ahead + Vector3.DOWN * 0.25
		turn = Basis(turn.get_rotation_quaternion().slerp(_grasp(pose.thumbs[i], fingers).get_rotation_quaternion(), hold))
	var to_palm := turn * Vector3(-side * GRIP, -PALM, 0)
	var arm := _bend(shoulder, goal - to_palm, UPPER_ARM, FOREARM, pole)
	var elbow := arm[0]
	var wrist := arm[1]
	var across := -arm[2]
	_palms[i] = wrist + to_palm
	var upper := (elbow - shoulder).normalized()
	var lower := (wrist - elbow).normalized()
	_move_bone(Limb.SHOULDER, i, _hang(upper + torso.basis.x * side * 0.7, across), shoulder)
	_move_bone(Limb.UPPER_ARM, i, _hang(upper, across), shoulder)
	_move_bone(Limb.ELBOW, i, _hang(upper + lower, across), elbow)
	_move_bone(Limb.FOREARM, i, _hang(lower, across), elbow)
	_move_bone(Limb.HAND, i, turn, wrist)
	var curl := pose.curl[i]
	if not is_equal_approx(curl, _curl[i]):
		_curl[i] = curl
		_move_bone(Limb.FINGER_1, i, Basis(Vector3.BACK, -side * curl), Vector3.DOWN * KNUCKLES)
		_move_bone(Limb.FINGER_2, i, Basis(Vector3.BACK, -side * curl * 1.2), Vector3.DOWN * FINGERS)
		_move_bone(Limb.THUMB, i, Basis(Vector3.BACK, -side * (curl * 0.9 - 0.25)), THUMB * Vector3(side, 1, 1))


func _place_leg(i: int, pose: BodyPose, pelvis: Transform3D) -> Vector3:
	var side := i * 2.0 - 1.0
	var hip := pelvis * (HIP * Vector3(side, 1, 1))
	var leg := _bend(hip, pose.feet[i] + Vector3(0, ANKLE, 0), THIGH, SHIN, Vector3(side * 0.16, 0.1, -1))
	var upper := (leg[0] - hip).normalized()
	var lower := (leg[1] - leg[0]).normalized()
	_move_bone(Limb.THIGH, i, _hang(upper, leg[2]), hip)
	_move_bone(Limb.KNEE, i, _hang(upper + lower, leg[2]), leg[0])
	_move_bone(Limb.SHIN, i, _hang(lower, leg[2]), leg[0])
	_move_bone(Limb.FOOT, i, Basis(Vector3.RIGHT, pose.toes[i]), leg[1])
	return leg[0]


## The coat hangs from the hips, and gives way to the thighs.
func _drape(pose: BodyPose, turn: Basis, knees: Array) -> void:
	var front := HEM.z
	var back := HEM.z
	var side := HEM.x
	for knee: Vector3 in knees:
		# Where the thigh passes the hem.
		var spot := (knee - pose.hips) * 0.4
		front = maxf(front, -spot.z + 0.12)
		back = maxf(back, spot.z + 0.12)
		side = maxf(side, absf(spot.x) + 0.12)
	var drape := Basis(Vector3(side / HEM.x, 0, 0), Vector3(0, 1, (front - back) * 0.5 / HEM.y), Vector3(0, 0, (front + back) * 0.5 / HEM.z))
	_skeleton.set_bone_pose(Bone.HEM, Transform3D(turn * drape, pose.hips))


func _move_bone(limb: Limb, side: int, turn: Basis, place: Vector3) -> void:
	_skeleton.set_bone_pose(bone(limb, side), Transform3D(turn, place))


## Bends a two-part limb towards "pole" so that it ends at "to", or as near as it can reach.
## Gives the joint, the end, and the axis the joint turns around.
static func _bend(from: Vector3, to: Vector3, upper: float, lower: float, pole: Vector3) -> Array[Vector3]:
	var way := to - from
	var distance := clampf(way.length(), absf(upper - lower) + 0.05, upper + lower - 0.002)
	var straight := way.normalized()
	var out := (pole - straight * pole.dot(straight)).normalized()
	var along := (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	return [from + straight * along + out * sqrt(maxf(upper * upper - along * along, 0.0)), from + straight * distance, straight.cross(out)]


## Limbs hang along their own -Y. Their X is the axis of the joint.
static func _hang(along: Vector3, across: Vector3) -> Basis:
	var up := -along.normalized()
	var x := (across - up * across.dot(up)).normalized()
	return Basis(x, up, x.cross(up))


## Points -Y along something, and -Z as near to "front" as that allows.
static func _aim(along: Vector3, front: Vector3) -> Basis:
	var up := -along.normalized()
	var back := (up * front.dot(up) - front).normalized()
	return Basis(up.cross(back), up, back)


## A hand around something that runs towards the thumb.
static func _grasp(thumb: Vector3, fingers: Vector3) -> Basis:
	var back := -thumb.normalized()
	var up := (back * fingers.dot(back) - fingers).normalized()
	return Basis(up.cross(back), up, back)
