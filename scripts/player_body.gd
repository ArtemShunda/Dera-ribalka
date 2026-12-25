class_name PlayerBody
extends Node3D
## The player's body: stiff low-poly parts, joined at runtime. Give it a BodyPose and it bends
## the elbows and knees so that hands and feet end up where the pose wants them.

const COAT := Color(0.82, 0.58, 0.19)
const COAT_DARK := Color(0.67, 0.44, 0.14)
const TROUSERS := Color(0.2, 0.27, 0.34)
const BOOTS := Color(0.17, 0.2, 0.18)
const BOOT_RIM := Color(0.66, 0.24, 0.15)
const SKIN := Color(0.85, 0.6, 0.45)
const BEARD := Color(0.5, 0.33, 0.21)
const WOOL := Color(0.8, 0.74, 0.62)
const DARK := Color(0.13, 0.12, 0.13)

const SHOULDER := Vector3(0.2, 0.45, 0)
const HIP := Vector3(0.095, -0.02, 0)
const NECK := Vector3(0, 0.52, 0)
const UPPER_ARM := 0.32
const FOREARM := 0.36
const THIGH := 0.43
const SHIN := 0.43
const ANKLE := 0.08

## The part meshes, shared by every body.
static var _meshes := {}

var _parts := {}


func _ready() -> void:
	if _meshes.is_empty():
		_build_meshes()
	for part: String in ["torso", "skirt", "head"]:
		_add(part, part)
	for i in 2:
		for part: String in ["upper_arm", "forearm", "thigh", "shin", "foot"]:
			_add("%s_%d" % [part, i], part)
	apply(BodyPose.new())


## Seen through its own eyes: the head only casts a shadow.
func hide_head() -> void:
	_parts.head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func apply(pose: BodyPose) -> void:
	var torso := Transform3D(Basis.from_euler(pose.spine), pose.hips)
	_parts.torso.transform = torso
	_parts.skirt.transform = Transform3D(Basis.from_euler(pose.spine * Vector3(0.35, 0.3, 0.3)), pose.hips)
	# The head stays level when the back bends.
	_parts.head.transform = Transform3D(Basis.from_euler(Vector3(pose.spine.x * 0.25, pose.spine.y, 0) + pose.head), torso * NECK)
	for i in 2:
		var side := i * 2.0 - 1.0
		var mirror := Vector3(side, 1, 1)
		_limb("upper_arm_%d" % i, "forearm_%d" % i, torso * (SHOULDER * mirror), pose.hands[i], UPPER_ARM, FOREARM,
				torso.basis * Vector3(side * 0.55, -0.8, 0.45))
		var foot := Basis(Vector3.UP, -side * 0.12) * Basis(Vector3.RIGHT, pose.toes[i])
		var ankle := pose.feet[i] + Vector3(0, ANKLE, 0)
		ankle = _limb("thigh_%d" % i, "shin_%d" % i, pose.hips + HIP * mirror, ankle, THIGH, SHIN, Vector3(side * 0.15, 0.1, -1))
		_parts["foot_%d" % i].transform = Transform3D(foot, ankle)


## The middle of a palm, to check that it holds what it should.
func palm(side: int) -> Vector3:
	return _parts["forearm_%d" % side].transform * Vector3(0, -FOREARM, 0)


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


func _add(part_name: String, mesh_name: String) -> void:
	var part := MeshInstance3D.new()
	part.mesh = _meshes[mesh_name]
	add_child(part)
	_parts[part_name] = part


static func _build_meshes() -> void:
	_meshes.torso = _torso()
	_meshes.skirt = _skirt()
	_meshes.head = _head()
	_meshes.upper_arm = _upper_arm()
	_meshes.forearm = _forearm()
	_meshes.thigh = _thigh()
	_meshes.shin = _shin()
	_meshes.foot = _foot()


static func _torso() -> ArrayMesh:
	var made := _start(1)
	_loft(made, [[-0.04, 0.165, 0.125], [0.1, 0.175, 0.13], [0.3, 0.21, 0.14], [0.43, 0.205, 0.125], [0.51, 0.1, 0.085]], COAT)
	# Belt, buttons, a flap over the shoulders and a woollen collar.
	_loft(made, [[-0.02, 0.175, 0.135], [0.04, 0.178, 0.137]], COAT_DARK)
	made.box(_at(0, 0.01, -0.135), Vector3(0.06, 0.065, 0.02), WOOL)
	made.box(_at(0, 0.24, -0.128), Vector3(0.025, 0.36, 0.03), COAT_DARK)
	for y: float in [0.12, 0.22, 0.32]:
		made.box(_at(0.028, y, -0.142), Vector3(0.026, 0.026, 0.02), DARK)
	_loft(made, [[0.36, 0.222, 0.148], [0.44, 0.215, 0.135], [0.52, 0.11, 0.095]], COAT * 1.08)
	_loft(made, [[0.49, 0.095, 0.09], [0.56, 0.078, 0.078]], WOOL)
	return made.build()


## The lower part of the coat, which follows the hips.
static func _skirt() -> ArrayMesh:
	var made := _start(2)
	_loft(made, [[-0.2, 0.235, 0.205], [-0.08, 0.195, 0.16], [0.02, 0.165, 0.125]], COAT)
	_loft(made, [[-0.215, 0.238, 0.208], [-0.19, 0.238, 0.208]], COAT_DARK)
	for x: float in [-0.13, 0.13]:
		made.box(_at(x, -0.09, -0.155), Vector3(0.09, 0.035, 0.03), COAT_DARK)
	return made.build()


static func _head() -> ArrayMesh:
	var made := _start(3)
	made.column(_at(0, -0.03, 0), 0.055, 0.055, 0.12, 7, SKIN * 0.94)
	_loft(made, [[0.04, 0.06, 0.07, -0.015], [0.1, 0.09, 0.105], [0.19, 0.1, 0.115], [0.27, 0.088, 0.105]], SKIN)
	# Beard, moustache, nose, eyes and ears.
	_loft(made, [[-0.025, 0.035, 0.03, -0.075], [0.04, 0.078, 0.07, -0.048], [0.12, 0.099, 0.096, -0.017], [0.145, 0.1, 0.08, 0.0]], BEARD)
	made.box(_at(0, 0.12, -0.118), Vector3(0.09, 0.03, 0.03), BEARD * 1.15)
	made.box(Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, 0.158, -0.128)), Vector3(0.034, 0.06, 0.045), SKIN * 0.96, 0.6)
	for x: float in [-0.042, 0.042]:
		made.box(_at(x, 0.19, -0.11), Vector3(0.022, 0.024, 0.014), DARK)
		made.box(_at(x, 0.217, -0.113), Vector3(0.044, 0.014, 0.016), BEARD * 0.85)
	for x: float in [-0.1, 0.1]:
		made.box(_at(x, 0.165, 0.005), Vector3(0.025, 0.06, 0.04), SKIN * 0.92)
	# A sou'wester: short brim in front, long at the neck.
	_loft(made, [[0.195, 0.175, 0.215, 0.045], [0.235, 0.122, 0.142, 0.006], [0.262, 0.115, 0.13, 0.0], [0.33, 0.095, 0.108], [0.37, 0.045, 0.052]], COAT)
	_loft(made, [[0.232, 0.127, 0.147, 0.006], [0.258, 0.121, 0.136, 0.0]], COAT_DARK)
	return made.build()


static func _upper_arm() -> ArrayMesh:
	var made := _start(4)
	made.boulder(_at(0, -0.005, 0), Vector3(0.078, 0.07, 0.078), COAT * 1.04, 0.03)
	made.beam(Vector3(0, 0.0, 0), Vector3(0, -UPPER_ARM, 0), 0.07, COAT, 0.058, 7)
	made.boulder(_at(0, -UPPER_ARM, 0), Vector3.ONE * 0.058, COAT, 0.02)
	return made.build()


static func _forearm() -> ArrayMesh:
	var made := _start(5)
	made.beam(Vector3.ZERO, Vector3(0, -0.25, 0), 0.057, COAT, 0.062, 7)
	made.beam(Vector3(0, -0.225, 0), Vector3(0, -0.262, 0), 0.068, COAT_DARK, 0.068, 7)
	made.beam(Vector3(0, -0.25, 0), Vector3(0, -0.31, 0), 0.036, SKIN, 0.036, 6)
	# A closed hand around whatever is at the end of the arm.
	made.box(_at(0, -0.355, 0), Vector3(0.075, 0.1, 0.085), SKIN, 0.85)
	made.box(_at(0, -0.34, -0.05), Vector3(0.03, 0.07, 0.03), SKIN * 0.95)
	return made.build()


static func _thigh() -> ArrayMesh:
	var made := _start(6)
	made.beam(Vector3(0, 0.03, 0), Vector3(0, -THIGH, 0), 0.092, TROUSERS, 0.073, 7)
	made.boulder(_at(0, -THIGH, 0), Vector3.ONE * 0.075, TROUSERS * 1.08, 0.02)
	return made.build()


static func _shin() -> ArrayMesh:
	var made := _start(7)
	made.beam(Vector3.ZERO, Vector3(0, -0.14, 0), 0.072, TROUSERS, 0.068, 7)
	made.beam(Vector3(0, -0.1, 0), Vector3(0, -SHIN, 0), 0.085, BOOTS, 0.062, 7)
	made.beam(Vector3(0, -0.095, 0), Vector3(0, -0.125, 0), 0.09, BOOT_RIM, 0.09, 7)
	return made.build()


static func _foot() -> ArrayMesh:
	var made := _start(8)
	made.boulder(_at(0, 0, 0), Vector3(0.062, 0.06, 0.066), BOOTS, 0.02)
	made.box(_at(0, -0.03, -0.055), Vector3(0.105, 0.075, 0.25), BOOTS, 0.82)
	made.box(_at(0, -0.068, -0.055), Vector3(0.115, 0.024, 0.265), DARK)
	return made.build()


## Eight-sided slices from bottom to top: height, half width, half depth, shift backwards.
static func _loft(made: LowPoly, slices: Array, color: Color) -> void:
	var rings := []
	for slice: Array in slices:
		var ring := PackedVector3Array()
		for i in 8:
			var spoke := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
			ring.append(Vector3(spoke.x * slice[1], slice[0], spoke.y * slice[2] + (slice[3] if slice.size() > 3 else 0.0)) * Vector3(1.05, 1, 1.05))
		rings.append(ring)
	for r in rings.size() - 1:
		for i in 8:
			var j := (i + 1) % 8
			var out: Vector3 = rings[r][i] + rings[r][j]
			made.quad(rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i], color, Vector3(out.x, 0, out.z))
	for end: Array in [[rings[0], Vector3.DOWN], [rings[-1], Vector3.UP]]:
		var ring: PackedVector3Array = end[0]
		for i in range(1, 7):
			made.triangle(ring[0], ring[i], ring[i + 1], color, end[1])


static func _start(random_seed: int) -> LowPoly:
	var made := LowPoly.new(random_seed)
	made.shade_variation = 0.03
	return made


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
