class_name Folk
extends RefCounted
## Makes the people: few large planes, bell-shaped clothes, slim legs, big boots, and faces with
## real eyes. The body faces -Z and stands on y = 0; the head starts at the neck.
## The old fisherman has a build of his own. Everybody else is made from a PlayerLook.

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

const STRAW := Color(0.83, 0.69, 0.4)
const DARK := Color(0.15, 0.14, 0.16)
## Heights where the skirt has a ring at the knees and one at its hem.
const SKIRT_KNEES := 0.495
const SKIRT_HEM := 0.3
## Half the width and depth of a skirt at its hem and at the knees.
const SKIRT_WIDTHS: Array[Vector2] = [Vector2(0.285, 0.265), Vector2(0.262, 0.235)]

var made: LowPoly

# The fisherman's colours, until somebody else's take their place.
var _skin_color := SKIN
var _hair := WHITE_HAIR
var _cloth := NAVY
var _trim := NAVY
var _sleeve := NAVY
var _cuff := WOOL
var _trousers := TROUSERS
var _boots := BOOTS
var _hands := GLOVES
var _eye_color := IRIS
var _look: PlayerLook
## How stout they are, how wide the lower face is, and how large the eyes.
var _girth := 1.0
var _jaw := 1.0
var _eye_size := 1.0
var _is_old := true
## The slices of the trunk: height, half width, half depth, colour, bone.
var _trunk := []


## The one who keeps the fish shop.
static func old_fisherman() -> FolkBody:
	return FolkBody.new(fisherman_parts(true))


## Without his cap when he sleeps.
static func fisherman_parts(has_cap: bool) -> Dictionary:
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
	if has_cap:
		folk._cap()
	return folk._parts(body)


## Everybody else, as the look says.
static func of(look: PlayerLook) -> Dictionary:
	var folk := Folk.new()
	folk._take(look)
	var body := BodyMesh.new(11)
	body.shade_variation = 0.02
	folk.made = body
	folk._clothes(body)
	for side in 2:
		if look.style("top") in ["Raincoat", "Jumper", "Dress"]:
			folk._arm(body, side)
		else:
			folk._rolled_arm(body, side)
		folk._leg(body, side)
	folk.made = _start()
	folk.made.base = _face()
	folk._head()
	folk._eyes()
	folk._plain_nose()
	folk._mouth()
	folk._chosen_beard()
	folk._chosen_hair()
	folk._chosen_hat()
	if look.traits.get("is_child", false):
		folk._soften()
	return folk._parts(body)


func _parts(body: BodyMesh) -> Dictionary:
	var parts := { "body": body.build_skinned(), "head": made.build(), "irises": [], "lids": [], "eyes": [] }
	for side: float in [-1.0, 1.0]:
		made = _start()
		_iris(side)
		parts.irises.append(made.build())
		made = _start()
		_closed_lid(side)
		parts.lids.append(made.build())
		parts.eyes.append(eye_place(side).scaled_local(Vector3(_eye_size, _eye_size, 1.0)))
	return parts


func _take(look: PlayerLook) -> void:
	_look = look
	_skin_color = look.color("skin")
	_hair = look.color("hair_color")
	_cloth = look.color("top_color")
	_trim = _shade(_cloth)
	_sleeve = WOOL if look.style("top") in ["Dungarees", "Waistcoat", "Striped shirt"] else _cloth
	_cuff = _trim
	_trousers = _cloth if look.style("top") == "Dungarees" else look.color("trousers")
	_boots = look.color("boots")
	_hands = _skin_color
	_eye_color = look.color("eyes")
	_girth = look.traits.get("girth", 1.0)
	_jaw = look.traits.get("jaw", 1.0)
	_eye_size = look.traits.get("eye_size", 1.0)
	_is_old = look.traits.get("is_old", false)


## A second tone that also shows on very dark cloth.
static func _shade(color: Color) -> Color:
	return color.lightened(0.16) if color.get_luminance() < 0.25 else color * 0.8


static func _start() -> LowPoly:
	var fresh := LowPoly.new(11)
	fresh.shade_variation = 0.012
	fresh.has_even_faces = false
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


## Like _tube, but every ring lies level, as in a hat.
func _stack(slices: Array, sides := 8, turn := 0.5) -> void:
	var rings := []
	for slice: Array in slices:
		var ring := PackedVector3Array()
		for k in sides:
			var spoke := Vector2.from_angle(TAU * (k + turn) / sides)
			ring.append(slice[0] + Vector3(spoke.x * slice[1], 0, spoke.y * slice[2]))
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
		var out := Vector3.ZERO
		for k in sides:
			out += ring[k] - rings[end[1]][k]
		for k in range(1, sides - 1):
			made.triangle(ring[0], ring[k], ring[k + 1], slices[end[2]][3], out)


func _leg(body: BodyMesh, side: int) -> void:
	var s := side * 2.0 - 1.0
	var x := s * FolkBody.HIP.x
	var thigh := FolkBody.bone(FolkBody.Limb.THIGH, side)
	var knee := FolkBody.bone(FolkBody.Limb.KNEE, side)
	var shin := FolkBody.bone(FolkBody.Limb.SHIN, side)
	var foot := FolkBody.bone(FolkBody.Limb.FOOT, side)
	body.tube([[Vector3(x, 0.97, 0), 0.08, 0.09, _trousers, thigh], [Vector3(x, 0.72, 0), 0.08, 0.085, _trousers, thigh], [Vector3(x, 0.495, 0), 0.07, 0.076, _trousers, knee],
			[Vector3(x, 0.42, 0), 0.068, 0.074, _trousers, shin]], 7)
	# Sea boots with the tops turned down.
	body.tube([[Vector3(x, 0.47, 0), 0.082, 0.088, _boots, shin], [Vector3(x, 0.24, 0.005), 0.066, 0.074, _boots, shin], [Vector3(x, 0.12, 0.005), 0.064, 0.072, _boots, shin],
			[Vector3(x, 0.05, 0.005), 0.06, 0.07, _boots, foot]], 7)
	body.tube([[Vector3(x, 0.4, 0), 0.093, 0.099, _boots_top(), shin], [Vector3(x, 0.475, 0), 0.09, 0.096, _boots_top(), shin]], 7)
	body.bone = foot
	made.base = Transform3D(Basis(Vector3.UP, -s * 0.22), Vector3(x, 0, 0))
	var rings := []
	for slice: Array in [[0.075, 0.055, 0.1], [-0.05, 0.066, 0.135], [-0.15, 0.076, 0.085], [-0.215, 0.05, 0.05]]:
		var w: float = slice[1]
		var h: float = slice[2]
		rings.append(PackedVector3Array([Vector3(-w, 0.02, slice[0]), Vector3(w, 0.02, slice[0]), Vector3(w, h * 0.65, slice[0]),
				Vector3(w * 0.5, h, slice[0]), Vector3(-w * 0.5, h, slice[0]), Vector3(-w, h * 0.65, slice[0])]))
	_skin(rings, [[0, 0, 0, _boots], [0, 0, 0, _boots], [0, 0, 0, _boots], [0, 0, 0, _boots]])
	made.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.011, -0.065)), Vector3(0.13, 0.022, 0.27), _boots * 0.6)
	made.base = Transform3D.IDENTITY


func _boots_top() -> Color:
	return _boots * 1.7 if _look == null else _shade(_boots)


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
	body.tube([[Vector3(s * 0.085, 1.445, -0.02), 0.05, 0.066, _sleeve, FolkBody.Bone.TORSO], [top + Vector3(-s * 0.018, 0.026, 0), 0.058, 0.066, _sleeve, FolkBody.bone(FolkBody.Limb.SHOULDER, side)],
			[top + Vector3(s * 0.002, -0.035, 0), 0.078, 0.08, _sleeve, FolkBody.bone(FolkBody.Limb.SHOULDER, side)],
			[top.lerp(elbow, 0.5), 0.076, 0.078, _sleeve, upper], [elbow, 0.072, 0.075, _sleeve, FolkBody.bone(FolkBody.Limb.ELBOW, side)], [wrist + Vector3(0, 0.03, 0), 0.068, 0.07, _sleeve, fore]], 7)
	body.tube([[wrist + Vector3(0, 0.055, 0), 0.081, 0.083, _cuff, fore], [wrist + Vector3(0, -0.012, 0), 0.077, 0.079, _cuff, fore]], 7)
	_hand(body, side)


## Four fingers that bend together, and a thumb.
func _hand(body: BodyMesh, side: int) -> void:
	var s := side * 2.0 - 1.0
	var wrist := FolkBody.rest(FolkBody.bone(FolkBody.Limb.HAND, side))
	var hand := FolkBody.bone(FolkBody.Limb.HAND, side)
	var first := FolkBody.bone(FolkBody.Limb.FINGER_1, side)
	var second := FolkBody.bone(FolkBody.Limb.FINGER_2, side)
	body.tube([[wrist + Vector3(0, 0.02, 0), 0.032, 0.038, _hands, hand], [wrist + Vector3(0, -0.045, 0), 0.032, 0.054, _hands, hand],
			[wrist + Vector3(0, -FolkBody.KNUCKLES, 0), 0.029, 0.055, _hands * 0.96, first], [wrist + Vector3(0, -FolkBody.KNUCKLES - FolkBody.FINGERS, 0), 0.026, 0.051, _hands, second],
			[wrist + Vector3(0, -FolkBody.KNUCKLES - FolkBody.FINGERS - 0.045, 0), 0.016, 0.037, _hands, second]], 6)
	# Seams between the fingers.
	for z: float in [-0.024, 0.0, 0.024]:
		for part: Array in [[first, FolkBody.KNUCKLES, FolkBody.FINGERS, 0.0285], [second, FolkBody.KNUCKLES + FolkBody.FINGERS, 0.034, 0.024]]:
			body.bone = part[0]
			made.box(Transform3D(Basis.IDENTITY, wrist + Vector3(0, -part[1] - part[2] * 0.5, z)), Vector3(part[3] * 2.0, part[2], 0.004), _hands * (0.6 if _look == null else 0.8))
	var thumb := FolkBody.bone(FolkBody.Limb.THUMB, side)
	var root := wrist + FolkBody.THUMB * Vector3(s, 1, 1)
	body.tube([[root, 0.02, 0.022, _hands, hand], [root + Vector3(-s * 0.006, -0.042, -0.036), 0.021, 0.021, _hands, thumb], [root + Vector3(-s * 0.012, -0.082, -0.042), 0.012, 0.013, _hands, thumb]], 6)


func _head() -> void:
	var rings := []
	var slices := []
	for row: Array in HEAD:
		var ring := PackedVector3Array()
		var half := _outline(row[0])
		ring.append_array(half)
		for k in range(5, 0, -1):
			ring.append(half[k] * Vector3(-1, 1, 1))
		rings.append(ring)
		slices.append([0, 0, 0, _skin_color])
	_skin(rings, slices)
	_tube([[Vector3(0, -0.08, 0.03), 0.055, 0.055, _skin_color * 0.85], [Vector3(0, 0.03, 0.01), 0.055, 0.055, _skin_color * 0.85]], 7)
	for s: float in [-1.0, 1.0]:
		var ear := [Vector3(s * 0.104, 0.115, 0.0), Vector3(s * 0.108, 0.19, -0.006), Vector3(s * 0.132, 0.2, 0.022), Vector3(s * 0.124, 0.13, 0.022)]
		var inside := Vector3(s * 0.1, 0.16, 0.035)
		made.quad(ear[0], ear[1], ear[2], ear[3], _skin_color * 0.93, Vector3(s, 0, -1))
		made.triangle(ear[1], ear[2], inside, _skin_color * 0.9, Vector3.UP)
		made.quad(ear[2], ear[3], ear[0], inside, _skin_color * 0.85, Vector3(s * 0.3, 0, 1))


## Thin layers on the face: the white, the open lid and the bag under the eye. The iris moves
## between them, and the closed lid comes down over all of it.
func _eye_whites(has_bushy_brows := true) -> void:
	for s: float in [-1.0, 1.0]:
		var keep := made.base
		made.base = eye_place(s).scaled_local(Vector3(_eye_size, _eye_size, 1.0))
		# The outer corner hangs a little, as with old people.
		_patch([Vector2(-0.026, -0.001), Vector2(-0.016, 0.012), Vector2(0.004, 0.0145), Vector2(0.02, 0.008), Vector2(0.027, -0.004), Vector2(0.014, -0.0125), Vector2(-0.008, -0.0125)], 0.0, EYE_WHITE, s)
		# The upper lid is a fold of skin with a dark edge.
		_patch([Vector2(-0.031, -0.003), Vector2(-0.018, 0.0045), Vector2(0.004, 0.0056), Vector2(0.021, 0.0), Vector2(0.033, -0.011), Vector2(0.031, -0.001), Vector2(0.02, 0.012), Vector2(0.002, 0.018), Vector2(-0.018, 0.015)], 0.0036, LASH, s)
		_patch([Vector2(-0.032, 0.0), Vector2(-0.018, 0.0068), Vector2(0.004, 0.008), Vector2(0.021, 0.0026), Vector2(0.035, -0.008), Vector2(0.034, 0.008), Vector2(0.018, 0.024), Vector2(-0.01, 0.025), Vector2(-0.03, 0.014)], 0.0052, _skin_color * 0.86, s)
		_patch([Vector2(-0.024, -0.006), Vector2(-0.008, -0.0118), Vector2(0.014, -0.0118), Vector2(0.028, -0.006), Vector2(0.02, -0.02), Vector2(0.0, -0.0235), Vector2(-0.016, -0.018)], 0.0032, _skin_color * 0.78, s)
		made.base = keep
		if not has_bushy_brows:
			continue
		# Bushy brows that stand out from the forehead, higher in the middle: kind, not stern.
		_tube([[Vector3(s * 0.017, 0.2, -0.12), 0.012, 0.01, _hair], [Vector3(s * 0.045, 0.207, -0.122), 0.0145, 0.013, _hair], [Vector3(s * 0.078, 0.197, -0.105), 0.012, 0.012, _hair], [Vector3(s * 0.098, 0.176, -0.085), 0.004, 0.004, _hair]], 5)


func _iris(s: float) -> void:
	_patch(_disc(Vector2(-0.001, 0.0005), 0.0125, 10), 0.0012, _eye_color * 0.6, s)
	_patch(_disc(Vector2(-0.001, 0.0002), 0.0105, 10), 0.0017, _eye_color, s)
	_patch(_disc(Vector2(-0.001, 0.0005), 0.0055, 8), 0.0022, PUPIL, s)
	_patch(_disc(Vector2(-0.0045 * s, 0.003), 0.0021, 6), 0.0027, Color(1, 1, 0.97), s)


## Hangs down from LID_TOP, and is as long as the eye is high.
func _closed_lid(s: float) -> void:
	_patch([Vector2(-0.03, -0.002), Vector2(0.03, -0.002), Vector2(0.031, -0.02), Vector2(0.015, -0.0275), Vector2(-0.009, -0.0275), Vector2(-0.028, -0.017)], 0.0042, _skin_color * 0.86, s)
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
		made.quad(top, hump, wing, root, _skin_color * 0.97, Vector3(s, 0, -0.3))
		made.triangle(hump, tip, wing, _skin_color * Color(1.04, 0.92, 0.88), Vector3(s, 0, -0.3))
		made.triangle(tip, under, wing, _skin_color * Color(0.95, 0.82, 0.78), Vector3(s, -0.8, 0))
		made.quad(bridge, top, hump, Vector3(0, 0.145, -0.144), _skin_color * 1.04, Vector3(0, 0.3, -1))
		made.quad(Vector3(0, 0.145, -0.144), hump, tip, Vector3(0, 0.11, -0.163), _skin_color * Color(1.08, 0.95, 0.9), Vector3(0, 0.3, -1))
		made.quad(Vector3(0, 0.11, -0.163), tip, under, Vector3(0, 0.092, -0.142), _skin_color * Color(1.0, 0.86, 0.82), Vector3(0, -0.5, -1))


## One big shape that follows the jaw and ends in a point on the chest.
func _beard() -> void:
	var rows := [
		[0.19, 0.111, 0.02, -0.018, -0.05], [0.12, 0.114, 0.03, -0.07, -0.105], [0.07, 0.106, 0.03, -0.1, -0.134], [0.0, 0.094, 0.02, -0.1, -0.146],
		[-0.09, 0.066, -0.02, -0.105, -0.15], [-0.17, 0.034, -0.06, -0.11, -0.138], [-0.215, 0.006, -0.1, -0.112, -0.12]]
	for r in rows.size() - 1:
		var a: Array = rows[r]
		var b: Array = rows[r + 1]
		var color := _hair * (1.0 - 0.02 * r)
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
		_tube([[Vector3(s * 0.001, 0.086, -0.142), 0.013, 0.014, _hair * 1.06], [Vector3(s * 0.034, 0.08, -0.137), 0.02, 0.019, _hair * 1.06], [Vector3(s * 0.07, 0.05, -0.115), 0.015, 0.016, _hair * 1.06], [Vector3(s * 0.09, 0.005, -0.103), 0.003, 0.003, _hair * 1.06]], 6)
	# White hair around the back of the head.
	_tube([[Vector3(0, 0.03, 0.052), 0.08, 0.065, _hair], [Vector3(0, 0.09, 0.055), 0.116, 0.09, _hair], [Vector3(0, 0.225, 0.05), 0.117, 0.088, _hair]], 8)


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


## The right half of the head at some height: seven points from the face round to the back.
func _outline(y: float) -> PackedVector3Array:
	var r := 0
	while r < HEAD.size() - 2 and HEAD[r + 1][0] < y:
		r += 1
	var t := clampf(inverse_lerp(HEAD[r][0], HEAD[r + 1][0], y), 0.0, 1.0)
	var points := PackedVector3Array()
	var wide := lerpf(_jaw, 1.0, smoothstep(0.03, 0.15, y))
	for k in range(1, 8):
		points.append(Vector3(lerpf(HEAD[r][k][0], HEAD[r + 1][k][0], t) * wide, y, lerpf(HEAD[r][k][1], HEAD[r + 1][k][1], t)))
	return points


## Hair and beards grow out of the head like a second skin. Each row says which height of the head
## it follows, how high it lies, and how far it stands out at seven points from the face to
## the back. Where that is negative it hides inside the head, and so the hairline is drawn.
func _grow(rows: Array, color: Color, tilt := 0.0) -> void:
	var rings := []
	var slices := []
	for row: Array in rows:
		var half := _outline(row[0])
		var sides := [PackedVector3Array(), PackedVector3Array()]
		for k in 7:
			var out := (half[k] * Vector3(1, 0, 1) - Vector3(0, 0, 0.012)).normalized()
			var spot: Vector3 = half[k] + out * float(row[2][k])
			spot.y = row[1]
			for s in 2:
				var side := s * 2.0 - 1.0
				sides[s].append(Vector3(spot.x * side, spot.y + spot.x * side * tilt, spot.z))
		var ring: PackedVector3Array = sides[1]
		for k in range(5, 0, -1):
			ring.append(sides[0][k])
		rings.append(ring)
		slices.append([0, 0, 0, color])
	_skin(rings, slices)


## What the clothes are drawn on. Slices as height, half width, half depth, colour, bone.
func _wrap(slices: Array, sides := 8) -> void:
	var rings := []
	var colors := []
	for slice: Array in slices:
		var ring := PackedVector3Array()
		for i in sides:
			var spoke := Vector2.from_angle(TAU * (i + 0.5) / sides + PI * 0.5)
			ring.append(Vector3(spoke.x * slice[1], slice[0], spoke.y * slice[2] + _lean(slice[0])))
		rings.append(ring)
		colors.append([0, 0, 0, slice[3]])
	_skin(rings, colors)


## The trunk leans a little forward towards the neck.
static func _lean(y: float) -> float:
	return -0.005 * smoothstep(1.0, 1.3, y) - 0.015 * smoothstep(1.35, 1.47, y) - 0.02 * smoothstep(1.47, 1.54, y)


## Between which bones a point of the trunk hangs.
func _trunk_weight(point: Vector3) -> Array:
	for i in _trunk.size() - 1:
		if point.y <= _trunk[i + 1][0]:
			return [_trunk[i][4], _trunk[i + 1][4], clampf(inverse_lerp(_trunk[i][0], _trunk[i + 1][0], point.y), 0.0, 1.0)]
	return [FolkBody.Bone.TORSO, FolkBody.Bone.TORSO, 0.0]


## Half the width and depth of the trunk at some height.
func _around(y: float) -> Vector2:
	for i in _trunk.size() - 1:
		if y <= _trunk[i + 1][0]:
			var t := clampf(inverse_lerp(_trunk[i][0], _trunk[i + 1][0], y), 0.0, 1.0)
			return Vector2(lerpf(_trunk[i][1], _trunk[i + 1][1], t), lerpf(_trunk[i][2], _trunk[i + 1][2], t))
	return Vector2(_trunk[-1][1], _trunk[-1][2])


## A point on the front of the clothes (or the back), and a little ahead of it.
func _on_trunk(x: float, y: float, ahead := 0.004, facing := -1.0) -> Vector3:
	var size := _around(y)
	# Eight flat sides: the middle one is level, the next slants back.
	var edge := size.x * sin(PI / 8.0)
	var next := Vector2(size.x * cos(PI / 8.0), size.y * sin(PI / 8.0))
	var depth := size.y * cos(PI / 8.0)
	if absf(x) > edge:
		depth = lerpf(depth, next.y, clampf((absf(x) - edge) / (next.x - edge), 0.0, 1.0))
	return Vector3(x, y, _lean(y) + facing * (depth + ahead))


## A piece of cloth on the front that follows the trunk: half as wide as "low" below and "high" above.
func _panel(from: float, to: float, low: float, high: float, color: Color, ahead := 0.006, facing := -1.0) -> void:
	var heights := [from]
	for slice: Array in _trunk:
		if slice[0] > from + 0.01 and slice[0] < to - 0.01:
			heights.append(slice[0])
	heights.append(to)
	for i in heights.size() - 1:
		var rows := []
		for y: float in [heights[i], heights[i + 1]]:
			var half := lerpf(low, high, inverse_lerp(from, to, y))
			var fold := minf(_around(y).x * sin(PI / 8.0), half)
			var row := []
			for x: float in [-half, -fold, fold, half]:
				row.append(_on_trunk(x, y, ahead, facing))
			rows.append(row)
		for k in 3:
			made.quad(rows[0][k], rows[0][k + 1], rows[1][k + 1], rows[1][k], color, Vector3(k - 1.0, 0, facing * 2.0))
		for k: int in [0, 3]:
			# The edge, so that it does not look like paper.
			var inside := Vector3(0, 0, -facing * (ahead + 0.01))
			made.quad(rows[0][k], rows[1][k], rows[1][k] + inside, rows[0][k] + inside, color * 0.85, Vector3(k - 1.5, 0, 0))
	for y: float in [from, to]:
		var half := low if y == from else high
		var a := _on_trunk(-half, y, ahead, facing)
		var b := _on_trunk(half, y, ahead, facing)
		var inside := Vector3(0, 0, -facing * (ahead + 0.01))
		made.quad(a, b, b + inside, a + inside, color * 0.85, Vector3(0, -1.0 if y == from else 1.0, 0))


## A band around the trunk.
func _band(from: float, to: float, color: Color, out := 0.006) -> void:
	var slices := []
	for y: float in [from, to]:
		var size := _around(y)
		slices.append([y, size.x + out, size.y + out, color])
	_wrap(slices)


func _button(x: float, y: float, color: Color, ahead := 0.012) -> void:
	made.boulder(Transform3D(Basis.IDENTITY, _on_trunk(x, y, ahead)), Vector3(0.013, 0.013, 0.007), color, 0.03)


func _strap(points: Array, color: Color) -> void:
	for i in points.size() - 1:
		made.beam(points[i], points[i + 1], 0.017, color, -1.0, 4)


func _clothes(body: BodyMesh) -> void:
	var hem := FolkBody.Bone.HEM
	var pelvis := FolkBody.Bone.PELVIS
	var torso := FolkBody.Bone.TORSO
	var top := _look.style("top")
	var shirt := [[1.35, 0.17, 0.142, _sleeve, torso], [1.47, 0.138, 0.116, _sleeve, torso], [1.54, 0.078, 0.078, _sleeve, torso]]
	match top:
		"Raincoat":
			_trunk = [[0.72, 0.248, 0.22, _trim, hem], [0.755, 0.246, 0.217, _cloth, hem], [1.03, 0.208, 0.182, _cloth, pelvis]]
		"Jumper":
			_trunk = [[0.82, 0.212, 0.186, _trim, hem], [0.875, 0.224, 0.196, _cloth, hem], [1.03, 0.208, 0.184, _cloth, pelvis]]
		"Striped shirt":
			_trunk = [[0.85, 0.208, 0.18, _sleeve, hem], [1.03, 0.186, 0.162, _sleeve, pelvis]]
		"Dungarees":
			_trunk = [[0.82, 0.196, 0.176, _cloth, hem], [0.95, 0.196, 0.174, _cloth, pelvis], [1.09, 0.182, 0.158, _sleeve, pelvis]]
		"Waistcoat":
			_trunk = [[0.83, 0.2, 0.176, _sleeve, hem], [0.89, 0.206, 0.18, _cloth, hem], [1.03, 0.19, 0.166, _cloth, pelvis]]
			shirt[0][3] = _cloth
			shirt[1][3] = _cloth
		"Dress":
			var skirts: Array[Vector2] = SKIRT_WIDTHS
			_trunk = [[SKIRT_HEM, skirts[0].x, skirts[0].y, _trim, FolkBody.Bone.SKIRT_HEM], [SKIRT_HEM + 0.05, skirts[0].x - 0.004, skirts[0].y - 0.004, _cloth, FolkBody.Bone.SKIRT_HEM],
					[SKIRT_KNEES, skirts[1].x, skirts[1].y, _cloth, FolkBody.Bone.SKIRT_KNEES], [0.86, 0.216, 0.188, _cloth, pelvis], [1.07, 0.158, 0.134, _cloth, pelvis]]
			shirt[0][1] = 0.166
	_trunk.append_array(shirt)
	for slice: Array in _trunk:
		# Stout people are so around the belly, not at the shoulders.
		var more := lerpf(1.0, _girth, 1.0 - smoothstep(1.2, 1.5, slice[0]))
		if slice[0] < 1.0:
			more = maxf(more, 1.0)
		slice[1] *= more
		slice[2] *= lerpf(1.0, more, 1.3) if _girth > 1.0 else more
	body.weigh = _trunk_weight
	_wrap(_trunk)
	match top:
		"Raincoat":
			_panel(0.76, 1.44, 0.032, 0.026, _trim)
			for y: float in [1.02, 1.14, 1.26, 1.38]:
				_button(0.0, y, DARK if _trim.get_luminance() > 0.2 else BRASS)
			for x: float in [-0.12, 0.12]:
				var spot := _on_trunk(x * _girth, 0.96, 0.004)
				made.box(Transform3D(Basis(Vector3.UP, -x * 4.0), spot), Vector3(0.1, 0.04, 0.02), _trim)
			_collar(WOOL)
			# The hood lies on the back.
			_tube([[Vector3(0, 1.535, 0.03), 0.128, 0.092, _trim], [Vector3(0, 1.5, 0.062), 0.135, 0.092, _cloth], [Vector3(0, 1.42, 0.092), 0.098, 0.06, _cloth], [Vector3(0, 1.33, 0.108), 0.03, 0.03, _cloth]], 8)
		"Jumper":
			_band(1.2, 1.235, WOOL if _cloth.get_luminance() < 0.5 else _trim)
			_band(1.26, 1.28, _trim)
			_collar(_trim)
		"Striped shirt":
			for i in 7:
				var y := 0.885 + i * 0.077
				_band(y, y + 0.036, _cloth, 0.007)
			_collar(_sleeve * 0.95, 0.02)
		"Dungarees":
			_panel(1.05, 1.33, 0.108, 0.088, _cloth, 0.012)
			_panel(1.17, 1.27, 0.052, 0.052, _trim, 0.019)
			_panel(1.05, 1.2, 0.1, 0.06, _cloth, 0.01, 1.0)
			for s: float in [-1.0, 1.0]:
				_strap([_on_trunk(s * 0.075, 1.31, 0.012), _on_trunk(s * 0.088, 1.43, 0.006), Vector3(s * 0.096, 1.487, -0.03), _on_trunk(s * 0.085, 1.43, 0.012, 1.0), _on_trunk(s * 0.066, 1.33, 0.012, 1.0), _on_trunk(s * 0.045, 1.18, 0.012, 1.0)], _trim)
				_button(s * 0.074, 1.305, BRASS, 0.03)
			_collar(_sleeve * 0.95, 0.02)
		"Waistcoat":
			# The shirt shows in the opening.
			_panel(1.24, 1.47, 0.004, 0.07, _sleeve, 0.006)
			for y: float in [0.97, 1.06, 1.15]:
				_button(0.0, y, BRASS, 0.008)
			for x: float in [-0.1, 0.1]:
				_strap_pocket(x * _girth)
			_collar(_trim, 0.035)
			_tube([[Vector3(0.03, 1.5, -0.135), 0.028, 0.02, _trim], [Vector3(0.042, 1.4, -0.158), 0.034, 0.014, _trim], [Vector3(0.05, 1.33, -0.158), 0.03, 0.01, _trim]], 6)
		"Dress":
			_band(1.05, 1.09, _trim)
			if _look.traits.get("apron", false):
				_panel(0.4, 1.06, 0.15, 0.09, WOOL * 1.08, 0.008)
				_panel(1.09, 1.33, 0.085, 0.075, WOOL * 1.08, 0.008)
				_band(1.05, 1.09, WOOL, 0.011)
			else:
				for y: float in [1.16, 1.25, 1.34]:
					_button(0.0, y, _trim * 1.2, 0.005)
			_collar(WOOL * 1.05 if _look.traits.get("apron", false) or _look.traits.get("is_child", false) else _trim, 0.02)
	body.weigh = Callable()


func _strap_pocket(x: float) -> void:
	made.box(Transform3D(Basis(Vector3.UP, -x * 4.0), _on_trunk(x, 1.0, 0.002)), Vector3(0.075, 0.02, 0.014), _trim)


## What closes the clothes around the neck.
func _collar(color: Color, height := 0.055) -> void:
	_wrap([[1.475, 0.108, 0.106, color], [1.515, 0.112, 0.108, color], [1.52 + height, 0.088, 0.088, color]])


## A shirt sleeve rolled up over the elbow, a bare forearm and a bare hand.
func _rolled_arm(body: BodyMesh, side: int) -> void:
	var s := side * 2.0 - 1.0
	var top := FolkBody.rest(FolkBody.bone(FolkBody.Limb.SHOULDER, side))
	var elbow := FolkBody.rest(FolkBody.bone(FolkBody.Limb.ELBOW, side))
	var wrist := FolkBody.rest(FolkBody.bone(FolkBody.Limb.HAND, side))
	var upper := FolkBody.bone(FolkBody.Limb.UPPER_ARM, side)
	var fore := FolkBody.bone(FolkBody.Limb.FOREARM, side)
	body.tube([[Vector3(s * 0.085, 1.445, -0.02), 0.05, 0.064, _sleeve, FolkBody.Bone.TORSO], [top + Vector3(-s * 0.018, 0.026, 0), 0.054, 0.062, _sleeve, FolkBody.bone(FolkBody.Limb.SHOULDER, side)],
			[top + Vector3(s * 0.002, -0.035, 0), 0.072, 0.074, _sleeve, FolkBody.bone(FolkBody.Limb.SHOULDER, side)],
			[top.lerp(elbow, 0.5), 0.07, 0.072, _sleeve, upper], [elbow, 0.066, 0.069, _sleeve, FolkBody.bone(FolkBody.Limb.ELBOW, side)], [elbow + Vector3(0, -0.07, 0), 0.066, 0.069, _sleeve, fore]], 7)
	body.tube([[elbow + Vector3(0, -0.035, 0), 0.073, 0.076, _sleeve * 0.92, fore], [elbow + Vector3(0, -0.085, 0), 0.071, 0.074, _sleeve * 0.92, fore]], 7)
	body.tube([[elbow + Vector3(0, -0.06, 0), 0.05, 0.054, _hands, fore], [elbow + Vector3(0, -0.12, 0), 0.05, 0.054, _hands, fore], [wrist + Vector3(0, 0.03, 0), 0.034, 0.04, _hands, fore], [wrist, 0.033, 0.039, _hands, hand_bone(side)]], 7)
	if _look.style("top") == "Striped shirt":
		for y: float in [-0.08, -0.15]:
			body.tube([[top + Vector3(0, y, 0), 0.0745, 0.0765, _cloth, upper], [top + Vector3(0, y - 0.034, 0), 0.0745, 0.0765, _cloth, upper]], 7)
	_hand(body, side)


static func hand_bone(side: int) -> int:
	return FolkBody.bone(FolkBody.Limb.HAND, side)


## Eyes for people who are not that old. Only the old have bags under theirs. The lid covers the top
## of the iris, or they stare.
func _eyes() -> void:
	if _is_old:
		_eye_whites(false)
	var is_child: bool = _look.traits.get("is_child", false)
	var is_soft: bool = is_child or _look.traits.get("lashes", false)
	var brow := _hair if _hair.get_luminance() < 0.6 or _is_old else _hair * 0.72
	for s: float in [-1.0, 1.0]:
		if not _is_old:
			var keep := made.base
			made.base = eye_place(s).scaled_local(Vector3(_eye_size, _eye_size, 1.0))
			_patch([Vector2(-0.025, -0.003), Vector2(-0.015, 0.0115), Vector2(0.004, 0.0145), Vector2(0.019, 0.0105), Vector2(0.026, 0.001), Vector2(0.014, -0.0115), Vector2(-0.008, -0.012)], 0.0, EYE_WHITE, s)
			var lash := 0.0035 if _look.traits.get("lashes", false) else 0.0
			_patch([Vector2(-0.029, -0.004), Vector2(-0.016, 0.0043), Vector2(0.004, 0.006), Vector2(0.018, 0.003), Vector2(0.027, -0.0035), Vector2(0.034 + lash, 0.001 + lash), Vector2(0.021, 0.0105 + lash), Vector2(0.004, 0.0155), Vector2(-0.017, 0.0125)], 0.0036, LASH if _skin_color.get_luminance() > 0.35 else LASH * 0.6, s)
			_patch([Vector2(-0.029, -0.001), Vector2(-0.016, 0.0088), Vector2(0.004, 0.0108), Vector2(0.02, 0.0075), Vector2(0.034, 0.0), Vector2(0.03, 0.015), Vector2(0.014, 0.0225), Vector2(-0.01, 0.0225), Vector2(-0.027, 0.013)], 0.0052, _skin_color * 0.88, s)
			made.base = keep
		var thick := 0.6 if is_soft else 0.85
		var inner := 0.004 if is_soft else 0.001
		var y := 0.202
		_tube([[Vector3(s * 0.022, y + inner, -0.1175), 0.0085 * thick, 0.008 * thick, brow], [Vector3(s * 0.05, y + 0.008, -0.113), 0.0105 * thick, 0.009 * thick, brow],
				[Vector3(s * 0.077, y + 0.002, -0.1), 0.0075 * thick, 0.008 * thick, brow], [Vector3(s * 0.09, y - 0.009, -0.09), 0.003, 0.003, brow]], 5)


## An ordinary nose. The big one belongs to the old fisherman.
func _plain_nose() -> void:
	var small := 0.72 if _look.traits.get("is_child", false) else 0.88 if _look.traits.get("lashes", false) else 1.0
	var bridge := Vector3(0, 0.186, -0.113)
	var tip := Vector3(0, 0.114, -0.113 - 0.03 * small)
	var under := Vector3(0, 0.1, -0.113 - 0.012 * small)
	for s: float in [-1.0, 1.0]:
		var top := bridge + Vector3(s * 0.009, 0, 0.002)
		var side_tip := tip + Vector3(s * 0.009 * small, -0.001, 0.003)
		var wing := Vector3(s * 0.021 * small, 0.104, -0.111)
		var root := Vector3(s * 0.017, 0.16, -0.106)
		made.quad(top, side_tip, wing, root, _skin_color * 0.95, Vector3(s, 0, -0.3))
		made.triangle(side_tip, under, wing, _skin_color * 0.82, Vector3(s * 0.3, -1, 0))
		made.triangle(bridge, top, side_tip, _skin_color * 1.04, Vector3(0, 0.3, -1))
		made.triangle(bridge, side_tip, tip, _skin_color * 1.04, Vector3(0, 0.3, -1))
		made.triangle(tip, side_tip, under, _skin_color * 0.88, Vector3(0, -0.6, -1))


## Children have round cheeks, and less face below the eyes.
func _soften() -> void:
	var to_face := made.base.affine_inverse()
	var points: PackedVector3Array = made._solid[0]
	for i in points.size():
		var p := to_face * points[i]
		if p.y < 0.15:
			p.y = 0.15 - (0.15 - p.y) * 0.84
		if absf(p.z) < 0.13:
			p.x *= 1.0 + 0.1 * smoothstep(0.0, 0.05, p.y) * (1.0 - smoothstep(0.08, 0.16, p.y))
		points[i] = made.base * p
	made._solid[0] = points


## A calm, closed mouth, a little up at the corners.
func _mouth() -> void:
	if _look.style("beard") in ["Full", "Long"]:
		return
	var wide := 0.019 if _look.traits.get("is_child", false) else 0.024
	var line := _skin_color * Color(0.55, 0.42, 0.42)
	var lip := _skin_color * Color(0.9, 0.73, 0.72)
	for s: float in [-1.0, 1.0]:
		var middle := Vector3(0, 0.0685, -0.1135)
		var bend := Vector3(s * wide * 0.55, 0.0678, -0.1118)
		var corner := Vector3(s * wide, 0.0702, -0.107)
		var thick := Vector3(0, 0.0032, 0)
		made.quad(middle, bend, bend + thick, middle + thick, line, Vector3.FORWARD)
		made.triangle(bend, corner, bend + thick, line, Vector3.FORWARD)
		var below := Vector3(0, -0.0085, -0.0006)
		made.quad(middle, bend, bend + below, middle + below, lip, Vector3.FORWARD)
		made.triangle(bend, corner, bend + below, lip, Vector3.FORWARD)


func _chosen_beard() -> void:
	var beard := _look.style("beard")
	var light := _hair * 1.08
	if beard in ["Moustache", "Full", "Long"]:
		for s: float in [-1.0, 1.0]:
			_tube([[Vector3(s * 0.001, 0.087, -0.122), 0.01, 0.01, light], [Vector3(s * 0.026, 0.081, -0.119), 0.0145, 0.013, light], [Vector3(s * 0.05, 0.062, -0.105), 0.01, 0.011, light],
					[Vector3(s * 0.06, 0.04, -0.094), 0.003, 0.003, light]], 6)
	match beard:
		"Goatee":
			_grow([[0.0, -0.03, [0.012, 0.006, -0.012, -0.03, -0.03, -0.03, -0.03]], [0.012, 0.0, [0.02, 0.014, -0.002, -0.03, -0.03, -0.03, -0.03]],
					[0.045, 0.045, [0.009, 0.003, -0.012, -0.03, -0.03, -0.03, -0.03]], [0.055, 0.055, [-0.01, -0.01, -0.02, -0.03, -0.03, -0.03, -0.03]]], _hair)
		"Full":
			_grow([[0.0, -0.045, [0.006, 0.004, -0.004, -0.012, -0.02, -0.03, -0.03]], [0.01, -0.012, [0.024, 0.022, 0.018, 0.012, 0.002, -0.02, -0.03]],
					[0.05, 0.045, [0.018, 0.017, 0.015, 0.011, 0.005, -0.02, -0.03]], [0.09, 0.088, [0.004, 0.004, 0.003, 0.008, 0.003, -0.02, -0.03]],
					[0.13, 0.13, [-0.012, -0.012, -0.012, 0.004, 0.002, -0.02, -0.03]], [0.18, 0.18, [-0.012, -0.012, -0.012, -0.001, 0.002, -0.02, -0.03]]], _hair)
		"Long":
			_grow([[0.0, -0.19, [-0.03, -0.034, -0.046, -0.05, -0.05, -0.05, -0.03]], [0.0, -0.12, [0.032, 0.026, 0.0, -0.018, -0.03, -0.04, -0.03]], [0.01, -0.03, [0.034, 0.03, 0.02, 0.012, 0.0, -0.02, -0.03]],
					[0.05, 0.045, [0.022, 0.02, 0.016, 0.012, 0.005, -0.02, -0.03]], [0.09, 0.088, [0.004, 0.004, 0.003, 0.009, 0.004, -0.02, -0.03]],
					[0.13, 0.13, [-0.012, -0.012, -0.012, 0.005, 0.003, -0.02, -0.03]], [0.18, 0.18, [-0.012, -0.012, -0.012, -0.001, 0.002, -0.02, -0.03]]], _hair)


func _chosen_hair() -> void:
	var hair := _look.style("hair")
	var hat := _look.style("hat")
	if hair == "Bald" or hat == "Headscarf":
		return
	var top := [[0.235, 0.236, [-0.012, -0.012, -0.004, 0.01, 0.015, 0.018, 0.018]], [0.262, 0.264, [0.012, 0.014, 0.016, 0.017, 0.019, 0.021, 0.021]],
			[0.3, 0.318, [0.026, 0.026, 0.026, 0.026, 0.026, 0.026, 0.026]], [0.3, 0.336, [-0.015, -0.015, -0.012, -0.012, -0.012, -0.012, -0.012]]]
	var rows := [[0.05, 0.045, [-0.03, -0.03, -0.03, -0.03, -0.02, 0.004, 0.008]], [0.13, 0.125, [-0.02, -0.02, -0.02, -0.02, -0.012, 0.012, 0.015]],
			[0.185, 0.185, [-0.02, -0.02, -0.02, 0.002, 0.007, 0.015, 0.017]]]
	match hair:
		"Swept":
			top[1][2] = [0.02, 0.022, 0.02, 0.017, 0.018, 0.02, 0.02]
			top[2] = [0.3, 0.33, [0.052, 0.05, 0.04, 0.028, 0.026, 0.026, 0.026]]
			top[3] = [0.3, 0.352, [0.01, 0.008, 0.0, -0.01, -0.012, -0.012, -0.012]]
		"Curly":
			for row: Array in top.slice(0, 3):
				for k in range(0 if row[0] > 0.24 else 3, 7):
					row[2][k] += 0.014
			top[2][1] = 0.33
			top[3][1] = 0.35
		"Bob":
			rows = [[0.13, 0.0, [-0.05, -0.05, -0.05, -0.012, 0.012, 0.012, 0.01]], [0.13, 0.03, [-0.05, -0.05, -0.04, 0.012, 0.026, 0.028, 0.025]],
					[0.15, 0.125, [-0.03, -0.03, -0.028, 0.012, 0.028, 0.026, 0.024]], [0.2, 0.2, [-0.02, -0.02, -0.012, 0.012, 0.022, 0.022, 0.022]]]
		"Long":
			rows = [[0.13, -0.21, [-0.09, -0.09, -0.09, -0.08, -0.05, 0.004, 0.02]], [0.13, -0.12, [-0.09, -0.09, -0.09, -0.05, -0.012, 0.022, 0.04]], [0.13, -0.01, [-0.05, -0.05, -0.05, -0.012, 0.016, 0.028, 0.03]],
					[0.15, 0.1, [-0.03, -0.03, -0.028, 0.008, 0.026, 0.026, 0.024]], [0.2, 0.2, [-0.02, -0.02, -0.012, 0.012, 0.022, 0.022, 0.022]]]
		"Bun", "Ponytail":
			# Combed back over the top of the ears.
			rows[1][2] = [-0.02, -0.02, -0.02, -0.02, -0.004, 0.014, 0.014]
			rows[2][2] = [-0.02, -0.02, -0.02, 0.008, 0.026, 0.02, 0.016]
			top[0][2] = [-0.012, -0.012, 0.004, 0.018, 0.026, 0.024, 0.02]
			top[1][2] = [0.016, 0.018, 0.022, 0.025, 0.026, 0.025, 0.022]
			top[2][1] = 0.326
			top[3][1] = 0.344
	if hat == "None":
		rows.append_array(top)
	else:
		# Only what sticks out from under the hat, pressed flat by its brim.
		for k in 7:
			rows[-1][2][k] = minf(rows[-1][2][k], 0.01)
		rows.append([0.235, 0.238, [-0.02, -0.02, -0.012, 0.002, 0.006, 0.008, 0.008]])
	_grow(rows, _hair, 0.05 if hair == "Swept" and hat == "None" else 0.0)
	var light := _hair * 1.08
	match hair:
		"Curly":
			if hat == "None":
				for spot: Vector3 in [Vector3(0, 0.318, -0.04), Vector3(-0.065, 0.3, -0.055), Vector3(0.065, 0.3, -0.055), Vector3(-0.1, 0.262, 0.0), Vector3(0.1, 0.262, 0.0),
						Vector3(-0.05, 0.325, 0.045), Vector3(0.05, 0.325, 0.045), Vector3(0, 0.27, 0.11), Vector3(-0.085, 0.21, 0.085), Vector3(0.085, 0.21, 0.085)]:
					made.boulder(Transform3D(Basis.IDENTITY, spot), Vector3.ONE * 0.047, light if spot.y > 0.29 else _hair, 0.12)
		"Bob", "Long":
			if hat == "None":
				# A fringe over the forehead.
				_grow([[0.225, 0.222, [0.004, 0.004, 0.003, -0.012, -0.03, -0.03, -0.03]], [0.255, 0.262, [0.017, 0.018, 0.018, 0.012, -0.03, -0.03, -0.03]], [0.29, 0.3, [0.01, 0.01, 0.01, 0.0, -0.03, -0.03, -0.03]]], light)
		"Bun":
			made.boulder(Transform3D(Basis.IDENTITY, Vector3(0, 0.335, 0.085) if hat == "None" else Vector3(0, 0.12, 0.145)), Vector3(0.062, 0.058, 0.058), light, 0.05)
		"Ponytail":
			var lift := 0.27 if hat == "None" else 0.19
			_tube([[Vector3(0, lift - 0.27, 0.19), 0.008, 0.008, _hair], [Vector3(0, lift - 0.14, 0.222), 0.042, 0.034, _hair], [Vector3(0, lift - 0.02, 0.2), 0.044, 0.038, light], [Vector3(0, lift + 0.014, 0.16), 0.026, 0.026, light], [Vector3(0, lift, 0.09), 0.024, 0.024, light]], 7)
			made.boulder(Transform3D(Basis.IDENTITY, Vector3(0, lift + 0.006, 0.135)), Vector3(0.034, 0.034, 0.016), _trim, 0.04)


func _chosen_hat() -> void:
	var color := _look.color("hat_color")
	var band := _shade(color)
	match _look.style("hat"):
		"Rain hat":
			# A sou'wester: the brim is long behind and turned up in front.
			_stack([[Vector3(0, 0.222, 0.006), 0.126, 0.146, band], [Vector3(0, 0.258, 0.007), 0.123, 0.143, color], [Vector3(0, 0.325, 0.01), 0.104, 0.12, color], [Vector3(0, 0.362, 0.014), 0.046, 0.054, color]], 8)
			for s: float in [-1.0, 1.0]:
				# From the forehead round to the back: where the brim begins and where it ends.
				var inside: Array[Vector3] = [Vector3(0, 0.238, -0.13), Vector3(s * 0.05, 0.236, -0.126), Vector3(s * 0.112, 0.232, -0.05), Vector3(s * 0.112, 0.228, 0.06), Vector3(s * 0.05, 0.226, 0.138), Vector3(0, 0.226, 0.14)]
				var outside: Array[Vector3] = [Vector3(0, 0.25, -0.188), Vector3(s * 0.076, 0.246, -0.178), Vector3(s * 0.176, 0.218, -0.07), Vector3(s * 0.182, 0.17, 0.09), Vector3(s * 0.088, 0.118, 0.232), Vector3(0, 0.112, 0.244)]
				for i in 5:
					made.quad(inside[i], inside[i + 1], outside[i + 1], outside[i], color, Vector3.UP)
					made.quad(inside[i], inside[i + 1], outside[i + 1], outside[i], band * 0.85, Vector3.DOWN)
		"Beanie":
			_stack([[Vector3(0, 0.212, 0.006), 0.126, 0.143, band], [Vector3(0, 0.268, 0.008), 0.127, 0.144, band]], 9, 0.25)
			_stack([[Vector3(0, 0.255, 0.008), 0.12, 0.136, color], [Vector3(0, 0.315, 0.014), 0.11, 0.124, color], [Vector3(0, 0.36, 0.024), 0.066, 0.074, color], [Vector3(0, 0.374, 0.028), 0.026, 0.028, color]], 9, 0.25)
		"Flat cap":
			_stack([[Vector3(0, 0.218, 0.006), 0.121, 0.14, band], [Vector3(0, 0.246, 0.005), 0.124, 0.144, color], [Vector3(0, 0.284, 0.002), 0.143, 0.162, color], [Vector3(0, 0.322, 0.004), 0.118, 0.132, color], [Vector3(0, 0.34, 0.005), 0.05, 0.056, color]], 9, 0.25)
			_peak(band, 0.166)
		"Captain":
			_stack([[Vector3(0, 0.216, 0.006), 0.122, 0.142, DARK], [Vector3(0, 0.266, 0.006), 0.124, 0.144, color], [Vector3(0, 0.312, 0.004), 0.152, 0.172, color], [Vector3(0, 0.342, 0.012), 0.128, 0.142, color], [Vector3(0, 0.35, 0.013), 0.05, 0.055, color]], 9, 0.25)
			_peak(DARK * 1.3, 0.178)
			made.boulder(Transform3D(Basis.IDENTITY, Vector3(0, 0.246, -0.138)), Vector3(0.02, 0.022, 0.01), BRASS, 0.03)
		"Straw hat":
			_stack([[Vector3(0, 0.222, 0.006), 0.236, 0.25, STRAW * 0.9], [Vector3(0, 0.242, 0.006), 0.13, 0.15, STRAW]], 10)
			_stack([[Vector3(0, 0.23, 0.006), 0.127, 0.146, color], [Vector3(0, 0.27, 0.006), 0.122, 0.14, STRAW * 1.04], [Vector3(0, 0.33, 0.008), 0.104, 0.118, STRAW * 1.04], [Vector3(0, 0.344, 0.008), 0.06, 0.07, STRAW * 1.04]], 9, 0.25)
		"Headscarf":
			_grow([[0.0, -0.035, [-0.02, -0.014, 0.0, 0.008, 0.012, 0.02, 0.022]], [0.02, 0.005, [-0.02, -0.012, 0.008, 0.016, 0.022, 0.034, 0.036]], [0.09, 0.09, [-0.03, -0.03, -0.012, 0.016, 0.026, 0.028, 0.028]],
					[0.18, 0.18, [-0.02, -0.02, -0.008, 0.018, 0.032, 0.03, 0.026]], [0.236, 0.238, [-0.004, -0.004, 0.008, 0.018, 0.024, 0.026, 0.026]], [0.262, 0.266, [0.018, 0.019, 0.02, 0.022, 0.024, 0.026, 0.026]],
					[0.3, 0.325, [0.024, 0.024, 0.024, 0.024, 0.026, 0.028, 0.028]], [0.3, 0.342, [-0.015, -0.015, -0.012, -0.012, -0.012, -0.012, -0.012]]], color)
			# The knot under the chin.
			made.boulder(Transform3D(Basis.IDENTITY, Vector3(0, -0.022, -0.088)), Vector3(0.022, 0.018, 0.016), band, 0.05)
			for s: float in [-1.0, 1.0]:
				_tube([[Vector3(s * 0.008, -0.025, -0.092), 0.012, 0.008, band], [Vector3(s * 0.03, -0.085, -0.112), 0.024, 0.008, band], [Vector3(s * 0.036, -0.11, -0.115), 0.012, 0.005, band]], 5)


func _peak(color: Color, reach: float) -> void:
	var inner: Array[Vector3] = [Vector3(-0.09, 0.226, -0.085), Vector3(-0.04, 0.232, -0.119), Vector3(0.04, 0.232, -0.119), Vector3(0.09, 0.226, -0.085)]
	var outer: Array[Vector3] = [Vector3(-0.086, 0.212, -0.12), Vector3(-0.045, 0.212, -reach), Vector3(0.045, 0.212, -reach), Vector3(0.086, 0.212, -0.12)]
	for i in 3:
		made.quad(inner[i], inner[i + 1], outer[i + 1], outer[i], color, Vector3.UP)
		made.quad(inner[i], inner[i + 1], outer[i + 1], outer[i], color * 0.7, Vector3.DOWN)
