class_name Folk
extends RefCounted
## Draft of the new people: few large planes, a bell-shaped coat, slim legs, big boots,
## and faces with real eyes. The body faces -Z and stands on y = 0.

const SKIN := Color(0.8, 0.57, 0.43)
const WHITE_HAIR := Color(0.87, 0.85, 0.79)
const NAVY := Color(0.17, 0.25, 0.35)
const WOOL := Color(0.74, 0.69, 0.58)
const TROUSERS := Color(0.27, 0.22, 0.2)
const BOOTS := Color(0.2, 0.19, 0.2)
const GLOVES := Color(0.42, 0.29, 0.2)
const EYE_WHITE := Color(0.9, 0.87, 0.79)
const IRIS := Color(0.3, 0.5, 0.55)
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

var made := LowPoly.new(11)


## The one who keeps the fish shop.
static func old_fisherman() -> ArrayMesh:
	var folk := Folk.new()
	folk.made.shade_variation = 0.012
	folk._legs()
	folk._coat()
	for side: float in [-1.0, 1.0]:
		folk._arm(side)
	folk.made.base = Transform3D(Basis(Vector3.RIGHT, 0.04).scaled(Vector3.ONE * 1.03), Vector3(0, 1.53, -0.07))
	folk._head()
	folk._eyes()
	folk._nose()
	folk._beard()
	folk._cap()
	return folk.made.build()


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


func _legs() -> void:
	for s: float in [-1.0, 1.0]:
		var x := s * 0.1
		_tube([[Vector3(x, 0.4, 0), 0.062, 0.068, TROUSERS], [Vector3(x * 0.95, 0.98, 0), 0.085, 0.09, TROUSERS]], 7)
		# Sea boots with the tops turned down.
		_tube([[Vector3(x, 0.09, 0.005), 0.064, 0.072, BOOTS], [Vector3(x, 0.24, 0.005), 0.066, 0.074, BOOTS], [Vector3(x, 0.48, 0), 0.084, 0.09, BOOTS]], 7)
		_tube([[Vector3(x, 0.415, 0), 0.093, 0.099, BOOTS * 1.7], [Vector3(x, 0.49, 0), 0.09, 0.096, BOOTS * 1.7]], 7)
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


## One heavy jumper down to the thighs, like a bell. The back is a little bent.
func _coat() -> void:
	_tube([[Vector3(0, 0.8, 0.0), 0.198, 0.172, NAVY * 0.8], [Vector3(0, 0.86, 0.0), 0.228, 0.2, NAVY], [Vector3(0, 1.03, -0.004), 0.212, 0.19, NAVY],
			[Vector3(0, 1.35, -0.005), 0.176, 0.148, NAVY], [Vector3(0, 1.47, -0.02), 0.14, 0.118, NAVY], [Vector3(0, 1.54, -0.04), 0.08, 0.08, NAVY]], 8)
	# A thick rolled collar.
	_tube([[Vector3(0, 1.47, -0.03), 0.112, 0.112, NAVY * 1.25], [Vector3(0, 1.525, -0.045), 0.118, 0.114, NAVY * 1.25], [Vector3(0, 1.575, -0.055), 0.09, 0.092, NAVY * 1.25]], 8)


func _arm(s: float) -> void:
	var elbow := Vector3(s * 0.262, 1.13, 0.035)
	var wrist := Vector3(s * 0.288, 0.885, -0.045)
	_tube([[Vector3(s * 0.09, 1.455, -0.015), 0.06, 0.07, NAVY], [Vector3(s * 0.175, 1.405, -0.01), 0.076, 0.08, NAVY], [elbow, 0.073, 0.076, NAVY],
			[wrist, 0.07, 0.072, NAVY]], 7)
	var down := (wrist - elbow).normalized()
	_tube([[wrist - down * 0.045, 0.084, 0.086, WOOL], [wrist + down * 0.025, 0.08, 0.082, WOOL]], 7)
	# A mitten that is half closed: palm, bent fingers, thumb.
	made.base = Transform3D(Basis(Vector3.UP, s * 0.35) * Basis(Vector3.RIGHT, -0.3), wrist + down * 0.02)
	_tube([[Vector3(0, 0, 0), 0.032, 0.038, GLOVES], [Vector3(s * 0.004, -0.05, 0), 0.034, 0.055, GLOVES], [Vector3(0, -0.1, -0.004), 0.031, 0.056, GLOVES],
			[Vector3(-s * 0.022, -0.148, -0.006), 0.026, 0.048, GLOVES], [Vector3(-s * 0.05, -0.165, -0.006), 0.015, 0.036, GLOVES]], 6)
	_tube([[Vector3(0, -0.03, -0.035), 0.02, 0.022, GLOVES], [Vector3(-s * 0.012, -0.075, -0.074), 0.021, 0.021, GLOVES], [Vector3(-s * 0.026, -0.115, -0.078), 0.012, 0.013, GLOVES]], 6)
	made.base = Transform3D.IDENTITY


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


## Thin layers on the face: the white, the iris, the pupil, a glint, and heavy lids.
func _eyes() -> void:
	for s: float in [-1.0, 1.0]:
		var turn := Basis(Vector3(cos(0.3), 0, s * sin(0.3)), Vector3.UP, Vector3(-s * sin(0.3), 0, cos(0.3)))
		var keep := made.base
		made.base = keep * Transform3D(turn, Vector3(s * 0.049, 0.158, -0.1065))
		# The outer corner hangs a little, as with old people.
		var white: Array[Vector2] = [Vector2(-0.026, -0.001), Vector2(-0.016, 0.012), Vector2(0.004, 0.0145), Vector2(0.02, 0.008), Vector2(0.027, -0.004), Vector2(0.014, -0.0125), Vector2(-0.008, -0.0125)]
		_patch(white, 0.0, EYE_WHITE, s)
		_patch(_disc(Vector2(-0.001, 0.0005), 0.0125, 10), 0.0012, IRIS * 0.6, s)
		_patch(_disc(Vector2(-0.001, 0.0002), 0.0105, 10), 0.0018, IRIS, s)
		_patch(_disc(Vector2(-0.001, 0.0005), 0.0055, 8), 0.0024, PUPIL, s)
		_patch(_disc(Vector2(-0.0045 * s, 0.003), 0.0021, 6), 0.003, Color(1, 1, 0.97), s)
		# The upper lid is a fold of skin with a dark edge.
		_patch([Vector2(-0.031, -0.003), Vector2(-0.018, 0.0045), Vector2(0.004, 0.0056), Vector2(0.021, 0.0), Vector2(0.033, -0.011), Vector2(0.031, -0.001), Vector2(0.02, 0.012), Vector2(0.002, 0.018), Vector2(-0.018, 0.015)], 0.0036, Color(0.27, 0.17, 0.15), s)
		_patch([Vector2(-0.032, 0.0), Vector2(-0.018, 0.0068), Vector2(0.004, 0.008), Vector2(0.021, 0.0026), Vector2(0.035, -0.008), Vector2(0.034, 0.008), Vector2(0.018, 0.024), Vector2(-0.01, 0.025), Vector2(-0.03, 0.014)], 0.0046, SKIN * 0.86, s)
		_patch([Vector2(-0.024, -0.006), Vector2(-0.008, -0.0125), Vector2(0.014, -0.0125), Vector2(0.028, -0.006), Vector2(0.02, -0.02), Vector2(0.0, -0.0235), Vector2(-0.016, -0.018)], 0.0016, SKIN * 0.78, s)
		made.base = keep
		# Bushy brows that stand out from the forehead.
		_tube([[Vector3(s * 0.017, 0.193, -0.12), 0.012, 0.01, WHITE_HAIR], [Vector3(s * 0.045, 0.207, -0.122), 0.0145, 0.013, WHITE_HAIR], [Vector3(s * 0.078, 0.2, -0.105), 0.012, 0.012, WHITE_HAIR], [Vector3(s * 0.098, 0.18, -0.085), 0.004, 0.004, WHITE_HAIR]], 5)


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
