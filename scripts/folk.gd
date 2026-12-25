class_name Folk
extends RefCounted
## Makes the new people: few large planes, a bell-shaped coat, slim legs, big boots,
## and faces with real eyes. The body faces -Z and stands on y = 0; the head starts at the neck.

const SKIN := Color(0.8, 0.57, 0.43)
const WHITE_HAIR := Color(0.87, 0.85, 0.79)
const NAVY := Color(0.17, 0.25, 0.35)
const WOOL := Color(0.74, 0.69, 0.58)
const TROUSERS := Color(0.27, 0.22, 0.2)
const BOOTS := Color(0.2, 0.19, 0.2)
const GLOVES := Color(0.42, 0.29, 0.2)
const EYE_WHITE := Color(0.9, 0.87, 0.79)
const IRIS := Color(0.3, 0.5, 0.55)
const LASH := Color(0.27, 0.17, 0.15)
const PUPIL := Color(0.07, 0.08, 0.1)

## The right half of a head from the chin up: height, then seven points from the middle of the
## face round to the back of the head, as x and z.
const HEAD := [
	[0.0, [0, -0.085], [0.024, -0.082], [0.045, -0.066], [0.054, -0.036], [0.05, 0.0], [0.036, 0.03], [0, 0.04]],
	[0.05, [0, -0.108], [0.03, -0.103], [0.064, -0.08], [0.083, -0.04], [0.086, 0.015], [0.062, 0.062], [0, 0.078]],
	[0.095, [0, -0.114], [0.032, -0.109], [0.076, -0.086], [0.097, -0.042], [0.1, 0.018], [0.074, 0.08], [0, 0.1]],
	[0.13, [0, -0.114], [0.028, -0.11], [0.08, -0.09], [0.104, -0.044], [0.107, 0.02], [0.081, 0.092], [0, 0.114]],
	[0.18, [0, -0.108], [0.022, -0.103], [0.08, -0.084], [0.105, -0.042], [0.109, 0.02], [0.084, 0.097], [0, 0.121]],
	[0.2, [0, -0.118], [0.028, -0.117], [0.08, -0.096], [0.105, -0.042], [0.109, 0.02], [0.084, 0.097], [0, 0.121]],
	[0.255, [0, -0.108], [0.034, -0.104], [0.072, -0.082], [0.095, -0.038], [0.099, 0.02], [0.076, 0.086], [0, 0.107]],
	[0.3, [0, -0.055], [0.028, -0.052], [0.045, -0.04], [0.055, -0.018], [0.056, 0.018], [0.043, 0.047], [0, 0.058]],
]

## The cap's cord.
const BRASS := Color(0.76, 0.61, 0.32)
## How far above the middle of the eye its lid begins to close.
const LID_TOP := 0.0125

var made: LowPoly


## The one who keeps the fish shop.
static func old_fisherman() -> FolkBody:
	var body := BodyMesh.new(11)
	body.shade_variation = 0.012
	var folk := Folk.new()
	folk.made = body
	folk._coat(body)
	for side in 2:
		folk._arm(body, side)
		folk._leg(body, side)
	folk.made = _start()
	folk.made.base = _face()
	folk._head()
	folk._eye_whites()
	folk._nose()
	folk._beard()
	folk._cap()
	var parts := { "body": body.build_skinned(), "head": folk.made.build(), "irises": [], "lids": [] }
	for side: float in [-1.0, 1.0]:
		folk.made = _start()
		folk._iris(side)
		parts.irises.append(folk.made.build())
		folk.made = _start()
		folk._closed_lid(side)
		parts.lids.append(folk.made.build())
	return FolkBody.new(parts)


static func _start() -> LowPoly:
	var fresh := LowPoly.new(11)
	fresh.shade_variation = 0.012
	return fresh


## The face is drawn from the chin up; this puts it on the neck.
static func _face() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, 0.04).scaled(Vector3.ONE * 1.03), Vector3(0, -0.015, -0.04))


## The middle of an eye, seen from the neck. -Z points out of it, X to the right of the body.
static func eye_place(s: float) -> Transform3D:
	var turn := Basis(Vector3(cos(0.3), 0, s * sin(0.3)), Vector3.UP, Vector3(-s * sin(0.3), 0, cos(0.3)))
	return _face() * Transform3D(turn, Vector3(s * 0.049, 0.158, -0.1065))


## Slices along a line: middle, half width, half depth, colour up to the next slice.
func _tube(slices: Array, sides := 8, turn := 0.5) -> void:
	var rings := []
	for i in slices.size():
		var before: Vector3 = slices[maxi(i - 1, 0)][0]
		var after: Vector3 = slices[mini(i + 1, slices.size() - 1)][0]
		var up := (after - before).normalized()
		var side := up.cross(Vector3.BACK).normalized() if absf(up.z) < 0.9 else Vector3.RIGHT
		var ring := PackedVector3Array()
		for k in sides:
			var spoke := Vector2.from_angle(TAU * (k + turn) / sides)
			ring.append(slices[i][0] + side * spoke.x * slices[i][1] + side.cross(up) * spoke.y * slices[i][2])
		rings.append(ring)
	_skin(rings, slices)


func _skin(rings: Array, slices: Array) -> void:
	var sides: int = rings[0].size()
	for r in rings.size() - 1:
		var middle := Vector3.ZERO
		for k in sides:
			middle += (rings[r][k] + rings[r + 1][k]) / (2.0 * sides)
		for k in sides:
			var j := (k + 1) % sides
			var out: Vector3 = (rings[r][k] + rings[r][j] + rings[r + 1][k] + rings[r + 1][j]) * 0.25 - middle
			made.quad(rings[r][k], rings[r][j], rings[r + 1][j], rings[r + 1][k], slices[r][3], out)
	for end: Array in [[0, 1, 0], [-1, -2, -2]]:
		var ring: PackedVector3Array = rings[end[0]]
		for k in range(1, sides - 1):
			made.triangle(ring[0], ring[k], ring[k + 1], slices[end[2]][3], ring[0] - rings[end[1]][0])


func _leg(body: BodyMesh, side: int) -> void:
	var s := side * 2.0 - 1.0
	var x := s * FolkBody.HIP.x
	var thigh := FolkBody.bone(FolkBody.Limb.THIGH, side)
	var knee := FolkBody.bone(FolkBody.Limb.KNEE, side)
	var shin := FolkBody.bone(FolkBody.Limb.SHIN, side)
	var foot := FolkBody.bone(FolkBody.Limb.FOOT, side)
	body.tube([[Vector3(x, 0.97, 0), 0.08, 0.09, TROUSERS, thigh], [Vector3(x, 0.72, 0), 0.08, 0.085, TROUSERS, thigh], [Vector3(x, 0.495, 0), 0.07, 0.076, TROUSERS, knee],
			[Vector3(x, 0.42, 0), 0.068, 0.074, TROUSERS, shin]], 7)
	# Sea boots with the tops turned down.
	body.tube([[Vector3(x, 0.47, 0), 0.082, 0.088, BOOTS, shin], [Vector3(x, 0.24, 0.005), 0.066, 0.074, BOOTS, shin], [Vector3(x, 0.12, 0.005), 0.064, 0.072, BOOTS, shin],
			[Vector3(x, 0.05, 0.005), 0.06, 0.07, BOOTS, foot]], 7)
	body.tube([[Vector3(x, 0.4, 0), 0.093, 0.099, BOOTS * 1.7, shin], [Vector3(x, 0.475, 0), 0.09, 0.096, BOOTS * 1.7, shin]], 7)
	body.bone = foot
	made.base = Transform3D(Basis(Vector3.UP, -s * 0.22), Vector3(x, 0, 0))
	var rings := []
	for slice: Array in [[0.075, 0.055, 0.1], [-0.05, 0.066, 0.135], [-0.15, 0.076, 0.085], [-0.215, 0.05, 0.05]]:
		var w: float = slice[1]
		var h: float = slice[2]
		rings.append(PackedVector3Array([Vector3(-w, 0.02, slice[0]), Vector3(w, 0.02, slice[0]), Vector3(w, h * 0.65, slice[0]),
				Vector3(w * 0.5, h, slice[0]), Vector3(-w * 0.5, h, slice[0]), Vector3(-w, h * 0.65, slice[0])]))
	_skin(rings, [[0, 0, 0, BOOTS], [0, 0, 0, BOOTS], [0, 0, 0, BOOTS], [0, 0, 0, BOOTS]])
	made.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.011, -0.065)), Vector3(0.13, 0.022, 0.27), BOOTS * 0.6)
	made.base = Transform3D.IDENTITY


## One heavy jumper down to the thighs, like a bell, with a knitted collar.
func _coat(body: BodyMesh) -> void:
	var hem := FolkBody.Bone.HEM
	var torso := FolkBody.Bone.TORSO
	body.tube([[Vector3(0, 0.8, 0), 0.198, 0.172, NAVY * 0.8, hem], [Vector3(0, 0.86, 0), 0.228, 0.2, NAVY, hem], [Vector3(0, 1.03, -0.004), 0.212, 0.19, NAVY, FolkBody.Bone.PELVIS],
			[Vector3(0, 1.35, -0.005), 0.176, 0.148, NAVY, torso], [Vector3(0, 1.47, -0.02), 0.14, 0.118, NAVY, torso], [Vector3(0, 1.54, -0.04), 0.08, 0.08, NAVY, torso]], 8)
	body.tube([[Vector3(0, 1.47, -0.03), 0.112, 0.112, NAVY * 1.25, torso], [Vector3(0, 1.525, -0.045), 0.118, 0.114, NAVY * 1.25, torso], [Vector3(0, 1.575, -0.055), 0.09, 0.092, NAVY * 1.25, torso]], 8)
	body.bone = torso
	for i in 16:
		var spoke := Vector2.from_angle(TAU * (i + 0.5) / 16.0)
		var low := Vector3(spoke.x * 0.112, 1.476, -0.03 + spoke.y * 0.112)
		var middle := Vector3(spoke.x * 0.118, 1.525, -0.045 + spoke.y * 0.114)
		var top := Vector3(spoke.x * 0.092, 1.572, -0.055 + spoke.y * 0.094)
		made.beam(low, middle, 0.0055, NAVY * 1.75, -1.0, 4)
		made.beam(middle, top, 0.0055, NAVY * 1.75, -1.0, 4)


## Hanging straight down. The hand is a glove whose fingers bend together.
func _arm(body: BodyMesh, side: int) -> void:
	var s := side * 2.0 - 1.0
	var top := FolkBody.rest(FolkBody.bone(FolkBody.Limb.SHOULDER, side))
	var elbow := FolkBody.rest(FolkBody.bone(FolkBody.Limb.ELBOW, side))
	var wrist := FolkBody.rest(FolkBody.bone(FolkBody.Limb.HAND, side))
	var upper := FolkBody.bone(FolkBody.Limb.UPPER_ARM, side)
	var fore := FolkBody.bone(FolkBody.Limb.FOREARM, side)
	var hand := FolkBody.bone(FolkBody.Limb.HAND, side)
	body.tube([[Vector3(s * 0.085, 1.44, -0.02), 0.05, 0.07, NAVY, FolkBody.Bone.TORSO], [top, 0.078, 0.08, NAVY, FolkBody.bone(FolkBody.Limb.SHOULDER, side)],
			[top.lerp(elbow, 0.5), 0.076, 0.078, NAVY, upper], [elbow, 0.072, 0.075, NAVY, FolkBody.bone(FolkBody.Limb.ELBOW, side)], [wrist + Vector3(0, 0.03, 0), 0.068, 0.07, NAVY, fore]], 7)
	body.tube([[wrist + Vector3(0, 0.055, 0), 0.081, 0.083, WOOL, fore], [wrist + Vector3(0, -0.012, 0), 0.077, 0.079, WOOL, fore]], 7)
	var first := FolkBody.bone(FolkBody.Limb.FINGER_1, side)
	var second := FolkBody.bone(FolkBody.Limb.FINGER_2, side)
	body.tube([[wrist + Vector3(0, 0.02, 0), 0.032, 0.038, GLOVES, hand], [wrist + Vector3(0, -0.045, 0), 0.032, 0.054, GLOVES, hand],
			[wrist + Vector3(0, -FolkBody.KNUCKLES, 0), 0.029, 0.055, GLOVES * 0.96, first], [wrist + Vector3(0, -FolkBody.KNUCKLES - FolkBody.FINGERS, 0), 0.026, 0.051, GLOVES, second],
			[wrist + Vector3(0, -FolkBody.KNUCKLES - FolkBody.FINGERS - 0.045, 0), 0.016, 0.037, GLOVES, second]], 6)
	# Seams between the fingers.
	for z: float in [-0.024, 0.0, 0.024]:
		for part: Array in [[first, FolkBody.KNUCKLES, FolkBody.FINGERS, 0.0285], [second, FolkBody.KNUCKLES + FolkBody.FINGERS, 0.034, 0.024]]:
			body.bone = part[0]
			made.box(Transform3D(Basis.IDENTITY, wrist + Vector3(0, -part[1] - part[2] * 0.5, z)), Vector3(part[3] * 2.0, part[2], 0.004), GLOVES * 0.6)
	var thumb := FolkBody.bone(FolkBody.Limb.THUMB, side)
	var root := wrist + FolkBody.THUMB * Vector3(s, 1, 1)
	body.tube([[root, 0.02, 0.022, GLOVES, hand], [root + Vector3(-s * 0.006, -0.042, -0.036), 0.021, 0.021, GLOVES, thumb], [root + Vector3(-s * 0.012, -0.082, -0.042), 0.012, 0.013, GLOVES, thumb]], 6)


func _head() -> void:
	var rings := []
	var slices := []
	for row: Array in HEAD:
		var ring := PackedVector3Array()
		for k in range(1, 8):
			ring.append(Vector3(row[k][0], row[0], row[k][1]))
		for k in range(6, 1, -1):
			ring.append(Vector3(-row[k][0], row[0], row[k][1]))
		rings.append(ring)
		slices.append([0, 0, 0, SKIN])
	_skin(rings, slices)
	_tube([[Vector3(0, -0.08, 0.03), 0.055, 0.055, SKIN * 0.85], [Vector3(0, 0.03, 0.01), 0.055, 0.055, SKIN * 0.85]], 7)
	for s: float in [-1.0, 1.0]:
		var ear := [Vector3(s * 0.104, 0.115, 0.0), Vector3(s * 0.108, 0.19, -0.006), Vector3(s * 0.132, 0.2, 0.022), Vector3(s * 0.124, 0.13, 0.022)]
		var inside := Vector3(s * 0.1, 0.16, 0.035)
		made.quad(ear[0], ear[1], ear[2], ear[3], SKIN * 0.93, Vector3(s, 0, -1))
		made.triangle(ear[1], ear[2], inside, SKIN * 0.9, Vector3.UP)
		made.quad(ear[2], ear[3], ear[0], inside, SKIN * 0.85, Vector3(s * 0.3, 0, 1))


## Thin layers on the face: the white, the open lid and the bag under the eye. The iris moves
## between them, and the closed lid comes down over all of it.
func _eye_whites() -> void:
	for s: float in [-1.0, 1.0]:
		var keep := made.base
		made.base = eye_place(s)
		# The outer corner hangs a little, as with old people.
		_patch([Vector2(-0.026, -0.001), Vector2(-0.016, 0.012), Vector2(0.004, 0.0145), Vector2(0.02, 0.008), Vector2(0.027, -0.004), Vector2(0.014, -0.0125), Vector2(-0.008, -0.0125)], 0.0, EYE_WHITE, s)
		# The upper lid is a fold of skin with a dark edge.
		_patch([Vector2(-0.031, -0.003), Vector2(-0.018, 0.0045), Vector2(0.004, 0.0056), Vector2(0.021, 0.0), Vector2(0.033, -0.011), Vector2(0.031, -0.001), Vector2(0.02, 0.012), Vector2(0.002, 0.018), Vector2(-0.018, 0.015)], 0.0036, LASH, s)
		_patch([Vector2(-0.032, 0.0), Vector2(-0.018, 0.0068), Vector2(0.004, 0.008), Vector2(0.021, 0.0026), Vector2(0.035, -0.008), Vector2(0.034, 0.008), Vector2(0.018, 0.024), Vector2(-0.01, 0.025), Vector2(-0.03, 0.014)], 0.0052, SKIN * 0.86, s)
		_patch([Vector2(-0.024, -0.006), Vector2(-0.008, -0.0118), Vector2(0.014, -0.0118), Vector2(0.028, -0.006), Vector2(0.02, -0.02), Vector2(0.0, -0.0235), Vector2(-0.016, -0.018)], 0.0032, SKIN * 0.78, s)
		made.base = keep
		# Bushy brows that stand out from the forehead, higher in the middle: kind, not stern.
		_tube([[Vector3(s * 0.017, 0.2, -0.12), 0.012, 0.01, WHITE_HAIR], [Vector3(s * 0.045, 0.207, -0.122), 0.0145, 0.013, WHITE_HAIR], [Vector3(s * 0.078, 0.197, -0.105), 0.012, 0.012, WHITE_HAIR], [Vector3(s * 0.098, 0.176, -0.085), 0.004, 0.004, WHITE_HAIR]], 5)


func _iris(s: float) -> void:
	_patch(_disc(Vector2(-0.001, 0.0005), 0.0125, 10), 0.0012, IRIS * 0.6, s)
	_patch(_disc(Vector2(-0.001, 0.0002), 0.0105, 10), 0.0017, IRIS, s)
	_patch(_disc(Vector2(-0.001, 0.0005), 0.0055, 8), 0.0022, PUPIL, s)
	_patch(_disc(Vector2(-0.0045 * s, 0.003), 0.0021, 6), 0.0027, Color(1, 1, 0.97), s)


## Hangs down from LID_TOP, and is as long as the eye is high.
func _closed_lid(s: float) -> void:
	_patch([Vector2(-0.03, -0.002), Vector2(0.03, -0.002), Vector2(0.031, -0.02), Vector2(0.015, -0.0275), Vector2(-0.009, -0.0275), Vector2(-0.028, -0.017)], 0.0042, SKIN * 0.86, s)
	_patch([Vector2(-0.028, -0.0165), Vector2(-0.009, -0.0265), Vector2(0.015, -0.0265), Vector2(0.031, -0.0195), Vector2(0.032, -0.0215), Vector2(0.015, -0.03), Vector2(-0.009, -0.03), Vector2(-0.029, -0.0185)], 0.0046, LASH, s)


## A flat piece in front of the eye, "x" towards the ear.
func _patch(points: Array[Vector2], ahead: float, color: Color, s: float) -> void:
	var middle := Vector2.ZERO
	for point in points:
		middle += point / points.size()
	var indices := Geometry2D.triangulate_polygon(PackedVector2Array(points))
	for i in range(0, indices.size(), 3):
		var corners := []
		for k in 3:
			var p: Vector2 = points[indices[i + k]]
			corners.append(Vector3(p.x * s, p.y, -ahead))
		made.triangle(corners[0], corners[1], corners[2], color, Vector3.FORWARD)


func _disc(middle: Vector2, radius: float, sides: int) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for i in sides:
		points.append(middle + Vector2.from_angle(TAU * i / sides) * radius)
	return points


func _nose() -> void:
	var bridge := Vector3(0, 0.188, -0.112)
	for s: float in [-1.0, 1.0]:
		var top := bridge + Vector3(s * 0.011, 0, 0)
		var hump := Vector3(s * 0.013, 0.145, -0.14)
		var tip := Vector3(s * 0.014, 0.112, -0.158)
		var under := Vector3(s * 0.01, 0.094, -0.14)
		var wing := Vector3(s * 0.031, 0.1, -0.112)
		var root := Vector3(s * 0.02, 0.16, -0.106)
		made.quad(top, hump, wing, root, SKIN * 0.97, Vector3(s, 0, -0.3))
		made.triangle(hump, tip, wing, SKIN * Color(1.04, 0.92, 0.88), Vector3(s, 0, -0.3))
		made.triangle(tip, under, wing, SKIN * Color(0.95, 0.82, 0.78), Vector3(s, -0.8, 0))
		made.quad(bridge, top, hump, Vector3(0, 0.145, -0.144), SKIN * 1.04, Vector3(0, 0.3, -1))
		made.quad(Vector3(0, 0.145, -0.144), hump, tip, Vector3(0, 0.11, -0.163), SKIN * Color(1.08, 0.95, 0.9), Vector3(0, 0.3, -1))
		made.quad(Vector3(0, 0.11, -0.163), tip, under, Vector3(0, 0.092, -0.142), SKIN * Color(1.0, 0.86, 0.82), Vector3(0, -0.5, -1))


## One big shape that follows the jaw and ends in a point on the chest.
func _beard() -> void:
	var rows := [
		[0.19, 0.111, 0.02, -0.018, -0.05], [0.12, 0.114, 0.03, -0.07, -0.105], [0.07, 0.106, 0.03, -0.1, -0.134], [0.0, 0.094, 0.02, -0.1, -0.146],
		[-0.09, 0.066, -0.02, -0.105, -0.15], [-0.17, 0.034, -0.06, -0.11, -0.138], [-0.215, 0.006, -0.1, -0.112, -0.12]]
	for r in rows.size() - 1:
		var a: Array = rows[r]
		var b: Array = rows[r + 1]
		var color := WHITE_HAIR * (1.0 - 0.02 * r)
		for s: float in [-1.0, 1.0]:
			# From the ear to the corner of the mouth, and from there to the middle.
			var pa := [Vector3(s * a[1], a[0], a[2]), Vector3(s * a[1] * 0.87, a[0], a[3]), Vector3(0, a[0] - 0.012, a[4])]
			var pb := [Vector3(s * b[1], b[0], b[2]), Vector3(s * b[1] * 0.87, b[0], b[3]), Vector3(0, b[0] - 0.012, b[4])]
			made.quad(pa[0], pa[1], pb[1], pb[0], color * 0.96, Vector3(s, 0, -0.5))
			if r > 1:
				made.quad(pa[1], pa[2], pb[2], pb[1], color, Vector3(s * 0.4, 0, -1))
			if r > 1:
				made.quad(pa[0], Vector3(0, a[0], a[2] + 0.02), Vector3(0, b[0], b[2] + 0.02), pb[0], color * 0.8, Vector3(s * 0.2, 0, 1))
	# The moustache hangs over it.
	for s: float in [-1.0, 1.0]:
		_tube([[Vector3(s * 0.001, 0.086, -0.142), 0.013, 0.014, WHITE_HAIR * 1.06], [Vector3(s * 0.034, 0.08, -0.137), 0.02, 0.019, WHITE_HAIR * 1.06], [Vector3(s * 0.07, 0.05, -0.115), 0.015, 0.016, WHITE_HAIR * 1.06], [Vector3(s * 0.09, 0.005, -0.103), 0.003, 0.003, WHITE_HAIR * 1.06]], 6)
	# White hair around the back of the head.
	_tube([[Vector3(0, 0.03, 0.052), 0.08, 0.065, WHITE_HAIR], [Vector3(0, 0.09, 0.055), 0.116, 0.09, WHITE_HAIR], [Vector3(0, 0.225, 0.05), 0.117, 0.088, WHITE_HAIR]], 8)


## A soft fisherman's cap with a short peak, slumped to one side.
func _cap() -> void:
	var cloth := NAVY * 0.85
	_tube([[Vector3(0, 0.218, 0.006), 0.122, 0.142, cloth * 0.7], [Vector3(0, 0.258, 0.006), 0.123, 0.143, cloth * 1.15], [Vector3(0.002, 0.3, 0.008), 0.143, 0.157, cloth * 1.15],
			[Vector3(0.004, 0.33, 0.01), 0.112, 0.125, cloth * 1.15], [Vector3(0.005, 0.342, 0.011), 0.05, 0.055, cloth * 1.15]], 9, 0.25)
	var peak := cloth * 0.55
	var inner: Array[Vector3] = [Vector3(-0.09, 0.224, -0.085), Vector3(-0.04, 0.23, -0.119), Vector3(0.04, 0.23, -0.119), Vector3(0.09, 0.224, -0.085)]
	var outer: Array[Vector3] = [Vector3(-0.086, 0.208, -0.12), Vector3(-0.045, 0.208, -0.18), Vector3(0.045, 0.208, -0.18), Vector3(0.086, 0.208, -0.12)]
	for i in 3:
		made.quad(inner[i], inner[i + 1], outer[i + 1], outer[i], peak * 1.5, Vector3.UP)
		made.quad(inner[i], inner[i + 1], outer[i + 1], outer[i], peak, Vector3.DOWN)
	# The cord above it, held by a button on each side.
	var spots := PackedVector3Array()
	for i in 7:
		var angle := lerpf(-0.95, 0.95, i / 6.0)
		spots.append(Vector3(sin(angle) * 0.126, 0.234, 0.006 - cos(angle) * 0.147))
	for i in 6:
		made.beam(spots[i], spots[i + 1], 0.0042, BRASS, -1.0, 5)
	for spot: Vector3 in [spots[0], spots[6]]:
		made.boulder(Transform3D(Basis.IDENTITY, spot), Vector3.ONE * 0.0095, BRASS * 1.1, 0.03)
