class_name BoatBuilder
extends LowPoly
## Adds hulls and ship's gear to the simple solids of LowPoly.
## Boats point their bow to -Z. The waterline is at y = 0.

const WOOD := Color(0.47, 0.31, 0.19)
const PALE_WOOD := Color(0.6, 0.43, 0.27)
const DARK_WOOD := Color(0.29, 0.19, 0.14)
const IRON := Color(0.21, 0.24, 0.26)
const GLASS := Color(0.13, 0.22, 0.26)
const BRASS := Color(0.74, 0.55, 0.25)
const ROPE := Color(0.7, 0.58, 0.39)
const LAMP := Color(1.0, 0.8, 0.42)
const RUBBER := Color(0.13, 0.13, 0.14)
const RED := Color(0.66, 0.2, 0.13)
const CREAM := Color(0.84, 0.79, 0.67)
const NET := Color(0.24, 0.36, 0.33)
const FLOAT := Color(0.86, 0.45, 0.16)
const FISH := Color(0.55, 0.65, 0.68)
## Every stretch between two frames of a hull is split into this many.
const SMOOTHNESS := 2

## Cross-sections from stern to bow: z, half width at the top, top height, half width at the
## waterline, keel depth.
var _frames: Array[PackedFloat32Array] = []


## Builds a planked hull. Forward of "fore_z" the deck is raised to the rail.
func hull(frames: Array, deck: float, side: Color, stripe: Color, keel: Color, fore_z := -INF) -> void:
	_frames = _smooth(frames)
	var strakes := 5
	for i in _frames.size() - 1:
		var a := _frames[i]
		var b := _frames[i + 1]
		var raised := (a[0] + b[0]) * 0.5 < fore_z
		for s: float in [-1.0, 1.0]:
			var out := Vector3(s, -0.25, 0)
			quad(_spot(a, s * a[3] * 0.45, a[4]), _spot(b, s * b[3] * 0.45, b[4]), _spot(b, 0, b[4]), _spot(a, 0, a[4]), keel, Vector3.DOWN)
			quad(_spot(a, s * a[3] * 0.45, a[4]), _spot(b, s * b[3] * 0.45, b[4]), _side(b, s, 0.1), _side(a, s, 0.1), keel, out)
			for k in strakes:
				var low := float(k) / strakes
				var high := float(k + 1) / strakes
				var color := stripe if k == strakes - 1 else side * (0.93 if k % 2 else 1.03)
				quad(_side(a, s, lerpf(0.1, a[2], low)), _side(b, s, lerpf(0.1, b[2], low)),
						_side(b, s, lerpf(0.1, b[2], high)), _side(a, s, lerpf(0.1, a[2], high)), color, out)
			# A rail on top of the planks.
			var lip := Vector3(s * 0.05, 0, 0)
			var rail := WOOD * 1.1
			var a_top := _side(a, s, a[2])
			var b_top := _side(b, s, b[2])
			var up := Vector3(0, 0.04, 0)
			var a_in := _spot(a, s * maxf(a[1] - 0.09, 0.0), a[2] + 0.04)
			var b_in := _spot(b, s * maxf(b[1] - 0.09, 0.0), b[2] + 0.04)
			quad(a_top + lip - up, b_top + lip - up, b_top + lip + up, a_top + lip + up, rail, Vector3(s, 0, 0))
			quad(a_top + lip - up, b_top + lip - up, b_top - up, a_top - up, rail, Vector3.DOWN)
			quad(a_top + lip + up, b_top + lip + up, b_in, a_in, rail, Vector3.UP)
			# Inner side and deck planks.
			var a_deck := a[2] - 0.05 if raised else deck
			var b_deck := b[2] - 0.05 if raised else deck
			var a_edge := maxf(_width(a, a_deck) - 0.08, 0.0)
			var b_edge := maxf(_width(b, b_deck) - 0.08, 0.0)
			quad(a_in, b_in, _spot(b, s * b_edge, b_deck), _spot(a, s * a_edge, a_deck), side * 0.86, Vector3(-s, 0, 0))
			for p in 4:
				quad(_spot(a, s * a_edge * p / 4.0, a_deck), _spot(b, s * b_edge * p / 4.0, b_deck),
						_spot(b, s * b_edge * (p + 1) / 4.0, b_deck), _spot(a, s * a_edge * (p + 1) / 4.0, a_deck),
						PALE_WOOD * (0.88 if p % 2 else 1.0), Vector3.UP)
			# The step up to the raised deck.
			if raised and (_frames[i - 1][0] + a[0]) * 0.5 >= fore_z:
				var low_edge := maxf(_width(a, deck) - 0.08, 0.0)
				quad(_spot(a, 0, deck), _spot(a, s * low_edge, deck), _spot(a, s * a_edge, a_deck), _spot(a, 0, a_deck), WOOD, Vector3.BACK)
	_transom(_frames[0], strakes, side, stripe, keel, deck)
	# The stem closes the bow.
	var bow := _frames[-1]
	var knee := _frames[-3]
	beam(Vector3(0, knee[4], knee[0] - 0.02), Vector3(0, bow[4] - 0.03, bow[0] - 0.01), 0.07, DARK_WOOD)
	beam(Vector3(0, bow[4] - 0.05, bow[0]), Vector3(0, bow[2] + 0.14, bow[0] - 0.05), 0.075, DARK_WOOD, 0.065)


## The rail at a distance along the boat: half width, height, z.
func rail_at(z: float) -> Vector3:
	for i in _frames.size() - 1:
		var a := _frames[i]
		var b := _frames[i + 1]
		if z <= a[0] and z >= b[0]:
			var t := (a[0] - z) / (a[0] - b[0])
			return Vector3(lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), z)
	return Vector3(_frames[0][1], _frames[0][2], z)


## A metal handrail on both sides, following the hull.
func handrail(from_z: float, to_z: float, height: float, posts: int, color := IRON, closed := false) -> void:
	for s: float in [-1.0, 1.0]:
		var before := Vector3.ZERO
		for i in posts:
			var at := rail_at(lerpf(from_z, to_z, float(i) / (posts - 1)))
			var foot := Vector3(s * maxf(at.x - 0.04, 0.0), at.y, at.z)
			var top := foot + Vector3(0, height, 0)
			beam(foot, top, 0.022, color, -1.0, 4)
			if i > 0:
				beam(before, top, 0.024, color, -1.0, 4)
				beam(before - Vector3(0, height * 0.5, 0), top - Vector3(0, height * 0.5, 0), 0.014, color, -1.0, 4)
			before = top
		if closed:
			beam(before, Vector3(0, before.y, before.z - 0.1), 0.024, color, -1.0, 4)


## Old tyres hanging over the side.
func fenders(spots: Array, radius := 0.19) -> void:
	for z: float in spots:
		var at := rail_at(z)
		for s: float in [-1.0, 1.0]:
			var middle := Vector3(s * (at.x + 0.05), at.y - 0.12 - radius, z)
			ring(Transform3D(Basis(Vector3.UP, PI * 0.5), middle), radius, 0.065, [RUBBER])
			beam(middle + Vector3(0, radius, 0), Vector3(s * (at.x + 0.02), at.y + 0.05, z), 0.018, ROPE, -1.0, 4)


## A ring that faces the transform's Z axis.
func ring(at: Transform3D, radius: float, thickness: float, colors: Array, sides := 8) -> void:
	for i in sides:
		var a := Vector2.from_angle(TAU * i / sides) * radius
		var b := Vector2.from_angle(TAU * (i + 1) / sides) * radius
		beam(at * Vector3(a.x, a.y, 0), at * Vector3(b.x, b.y, 0), thickness, colors[i % colors.size()], -1.0, 5)


func life_ring(at: Transform3D) -> void:
	ring(at, 0.2, 0.055, [RED, CREAM, CREAM])


func rope_coil(x: float, y: float, z: float, radius := 0.17) -> void:
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	for i in 3:
		ring(Transform3D(flat, Vector3(x, y + 0.03 + i * 0.045, z)), radius - i * 0.02, 0.03, [ROPE, ROPE * 0.88])


## A window in a frame, facing the transform's Z axis.
func window(at: Transform3D, width: float, height: float, frame: Color, lit := false) -> void:
	box(at, Vector3(width + 0.1, height + 0.1, 0.05), frame)
	box(at.translated_local(Vector3(0, 0, 0.018)), Vector3(width, height, 0.05), LAMP * Color(0.95, 0.85, 0.8) if lit else GLASS, 1.0, lit)
	box(at.translated_local(Vector3(0, -height * 0.5 - 0.06, 0.03)), Vector3(width + 0.16, 0.035, 0.09), frame)


func porthole(at: Transform3D, radius := 0.12) -> void:
	var facing := at * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	column(facing, radius + 0.04, radius + 0.03, 0.035, 8, BRASS)
	column(facing, radius, radius, 0.05, 8, GLASS)


## A deckhouse on the transform's origin: boarded walls, a door at the back (+Z) and a roof.
func deckhouse(at: Transform3D, size: Vector3, wall: Color, trim: Color, roof_color: Color, front_windows := 2, side_windows := 1) -> void:
	var boards := 5
	for i in boards:
		box(at.translated_local(Vector3(0, (i + 0.5) * size.y / boards, 0)), Vector3(size.x, size.y / boards, size.z), wall * (0.95 if i % 2 else 1.03))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			box(at.translated_local(Vector3(x * size.x * 0.5, size.y * 0.5, z * size.z * 0.5)), Vector3(0.09, size.y, 0.09), trim)
	var glass_height := size.y * 0.3
	var glass_y := size.y * 0.68
	var front := at * Transform3D(Basis(Vector3.UP, PI), Vector3(0, glass_y, -size.z * 0.5))
	var pitch := (size.x - 0.12) / front_windows
	for i in front_windows:
		window(front.translated_local(Vector3((i - (front_windows - 1) * 0.5) * pitch, 0, 0)), pitch - 0.16, glass_height, trim)
	for s: float in [-1.0, 1.0]:
		var side := at * Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * size.x * 0.5, glass_y, 0))
		var gap := (size.z - 0.14) / side_windows
		for i in side_windows:
			window(side.translated_local(Vector3((i - (side_windows - 1) * 0.5) * gap, 0, 0)), minf(gap - 0.18, 0.62), glass_height, trim)
	# Door with a small window and a handle.
	var door := at.translated_local(Vector3(0, 0, size.z * 0.5))
	box(door.translated_local(Vector3(0, size.y * 0.44, 0)), Vector3(size.x * 0.48, size.y * 0.88, 0.06), trim)
	box(door.translated_local(Vector3(0, size.y * 0.43, 0.02)), Vector3(size.x * 0.4, size.y * 0.8, 0.06), DARK_WOOD * 1.25)
	box(door.translated_local(Vector3(0, size.y * 0.64, 0.035)), Vector3(size.x * 0.22, size.y * 0.2, 0.06), GLASS)
	box(door.translated_local(Vector3(size.x * 0.14, size.y * 0.4, 0.06)), Vector3(0.05, 0.05, 0.05), BRASS)
	# Roof in two layers.
	box(at.translated_local(Vector3(0, size.y + 0.03, 0)), Vector3(size.x + 0.3, 0.07, size.z + 0.36), trim)
	box(at.translated_local(Vector3(0, size.y + 0.11, 0)), Vector3(size.x + 0.24, 0.1, size.z + 0.3), roof_color, 0.86)


func ship_lamp(at: Vector3, size := 0.2) -> void:
	box(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.03, 0)), Vector3(size * 1.35, 0.06, size * 1.35), IRON)
	box(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.06 + size * 0.55, 0)), Vector3(size, size * 1.1, size), LAMP, 0.85, true)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			beam(at + Vector3(x * size * 1.1, 0.05, z * size * 1.1), at + Vector3(x * size, 0.08 + size * 1.1, z * size), 0.014, IRON, -1.0, 4)
	column(Transform3D(Basis(Vector3.UP, PI * 0.25), at + Vector3(0, 0.06 + size * 1.1, 0)), size * 0.95, 0.03, size * 0.5, 4, IRON)


## Red to port, green to starboard.
func side_lights(x: float, y: float, z: float) -> void:
	for s: float in [-1.0, 1.0]:
		box(Transform3D(Basis.IDENTITY, Vector3(s * x, y, z)), Vector3(0.06, 0.16, 0.2), DARK_WOOD)
		box(Transform3D(Basis.IDENTITY, Vector3(s * (x + 0.05), y, z)), Vector3(0.07, 0.09, 0.09), Color(0.95, 0.25, 0.15) if s < 0.0 else Color(0.3, 0.85, 0.5), 1.0, true)


## A slatted crate, optionally open with a catch of fish inside.
func crate(at: Transform3D, size: Vector3, with_fish := false) -> void:
	var h := size * 0.5
	box(at.translated_local(Vector3(0, h.y * (0.75 if with_fish else 1.0), 0)), Vector3(size.x - 0.04, size.y * (0.75 if with_fish else 1.0), size.z - 0.04), DARK_WOOD * 1.2)
	for level: float in [0.18, 0.5, 0.82]:
		for s: float in [-1.0, 1.0]:
			box(at.translated_local(Vector3(0, size.y * level, s * h.z)), Vector3(size.x, size.y * 0.24, 0.03), PALE_WOOD)
			box(at.translated_local(Vector3(s * h.x, size.y * level, 0)), Vector3(0.03, size.y * 0.24, size.z), PALE_WOOD * 0.94)
	if not with_fish:
		for i in 4:
			box(at.translated_local(Vector3((i - 1.5) * size.x * 0.25, size.y + 0.01, 0)), Vector3(size.x * 0.21, 0.03, size.z), PALE_WOOD)
		return
	for i in 5:
		var lie := at * Transform3D(Basis(Vector3.UP, (i % 3 - 1) * 0.35), Vector3((i - 2) * size.x * 0.17, size.y * 0.8 + 0.03 * (i % 2), 0))
		fish(lie, size.z * 0.8, FISH if i % 2 else Color(0.74, 0.47, 0.35))


func fish(at: Transform3D, length: float, color: Color) -> void:
	box(at, Vector3(length * 0.2, length * 0.16, length * 0.66), color)
	box(at.translated_local(Vector3(0, 0, length * 0.42)), Vector3(length * 0.28, length * 0.05, length * 0.18), color * 0.8)


func barrel(at: Vector3, size := 1.0, color := WOOD) -> void:
	column(Transform3D(Basis.IDENTITY, at), 0.19 * size, 0.23 * size, 0.28 * size, 8, color)
	column(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.28 * size, 0)), 0.23 * size, 0.19 * size, 0.28 * size, 8, color)
	for y: float in [0.1, 0.42]:
		column(Transform3D(Basis.IDENTITY, at + Vector3(0, y * size, 0)), 0.225 * size, 0.225 * size, 0.05 * size, 8, IRON)


func bucket(at: Vector3, color := IRON) -> void:
	column(Transform3D(Basis.IDENTITY, at), 0.1, 0.14, 0.24, 8, color)
	column(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.235, 0)), 0.115, 0.115, 0.012, 8, GLASS)


## A heap of net with floats on it.
func net_heap(at: Vector3, size: Vector3) -> void:
	boulder(Transform3D(Basis.IDENTITY, at + Vector3(0, size.y * 0.4, 0)), size, NET, 0.2)
	boulder(Transform3D(Basis(Vector3.UP, 1.0), at + Vector3(size.x * 0.5, size.y * 0.3, size.z * 0.3)), size * 0.65, NET * 1.18, 0.2)
	for i in 6:
		var around := Vector2.from_angle(i * 1.1)
		boulder(Transform3D(Basis.IDENTITY, at + Vector3(around.x * size.x * 0.75, size.y * (0.55 + 0.2 * (i % 2)), around.y * size.z * 0.75)), Vector3.ONE * 0.065, FLOAT, 0.05)


func buoy(at: Vector3, color := FLOAT, size := 1.0) -> void:
	column(Transform3D(Basis.IDENTITY, at), 0.05 * size, 0.13 * size, 0.12 * size, 7, color)
	column(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.12 * size, 0)), 0.13 * size, 0.13 * size, 0.08 * size, 7, CREAM)
	column(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.2 * size, 0)), 0.13 * size, 0.04 * size, 0.12 * size, 7, color)


## A wire trap for crabs and lobsters.
func crab_pot(at: Transform3D) -> void:
	box(at.translated_local(Vector3(0, 0.02, 0)), Vector3(0.62, 0.05, 0.44), DARK_WOOD)
	box(at.translated_local(Vector3(0, 0.17, 0)), Vector3(0.52, 0.26, 0.34), NET * 0.8, 0.86)
	for x: float in [-0.29, 0.0, 0.29]:
		beam(at * Vector3(x, 0.03, -0.2), at * Vector3(x, 0.27, -0.15), 0.022, PALE_WOOD, -1.0, 4)
		beam(at * Vector3(x, 0.03, 0.2), at * Vector3(x, 0.27, 0.15), 0.022, PALE_WOOD, -1.0, 4)
		beam(at * Vector3(x, 0.32, -0.15), at * Vector3(x, 0.32, 0.15), 0.024, PALE_WOOD, -1.0, 4)
		beam(at * Vector3(x, 0.27, -0.16), at * Vector3(x, 0.32, -0.13), 0.022, PALE_WOOD, -1.0, 4)
		beam(at * Vector3(x, 0.27, 0.16), at * Vector3(x, 0.32, 0.13), 0.022, PALE_WOOD, -1.0, 4)
	for z: float in [-0.15, 0.15]:
		beam(at * Vector3(-0.3, 0.31, z), at * Vector3(0.3, 0.31, z), 0.02, ROPE, -1.0, 4)


func anchor(at: Transform3D, size := 1.0) -> void:
	beam(at * Vector3(0, 0, 0), at * Vector3(0, 0.5, 0) , 0.03 * size, IRON, -1.0, 4)
	beam(at * Vector3(-0.15, 0.4, 0), at * Vector3(0.15, 0.4, 0), 0.025 * size, DARK_WOOD, -1.0, 4)
	for s: float in [-1.0, 1.0]:
		beam(at * Vector3(0, 0, 0), at * Vector3(s * 0.17, 0.1, 0), 0.032 * size, IRON, -1.0, 4)
		beam(at * Vector3(s * 0.17, 0.1, 0), at * Vector3(s * 0.2, 0.22, 0), 0.045 * size, IRON, 0.01, 4)
	ring(at.translated_local(Vector3(0, 0.55, 0)), 0.05, 0.014, [IRON], 6)


## An engine on the transom, with its foot in the water.
func outboard(at: Vector3, color: Color) -> void:
	box(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.1, -0.12)), Vector3(0.24, 0.26, 0.14), IRON)
	box(Transform3D(Basis.IDENTITY, at + Vector3(0, -0.35, 0.05)), Vector3(0.12, 0.9, 0.18), IRON)
	box(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.2, 0.06)), Vector3(0.34, 0.16, 0.44), IRON * 0.85)
	box(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.41, 0.06)), Vector3(0.34, 0.3, 0.44), color, 0.8)
	box(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.33, 0.06)), Vector3(0.35, 0.05, 0.45), CREAM)
	beam(at + Vector3(0, 0.24, -0.15), at + Vector3(0.05, 0.36, -0.62), 0.028, IRON, 0.022, 4)
	beam(at + Vector3(0.036, 0.327, -0.48), at + Vector3(0.05, 0.36, -0.64), 0.036, RUBBER, -1.0, 5)


## A sail between four corners, sewn from strips and visible from both sides.
func sail(low_front: Vector3, high_front: Vector3, high_back: Vector3, low_back: Vector3, color: Color, belly: Vector3, strips := 6) -> void:
	for i in strips:
		var a := float(i) / strips
		var b := float(i + 1) / strips
		for k in 4:
			var u := k / 4.0
			var v := (k + 1) / 4.0
			var corners: Array[Vector3] = []
			for spot: Vector2 in [Vector2(u, a), Vector2(v, a), Vector2(v, b), Vector2(u, b)]:
				var flat := low_front.lerp(low_back, spot.x).lerp(high_front.lerp(high_back, spot.x), spot.y)
				corners.append(flat + belly * sin(PI * spot.x) * sin(PI * clampf(spot.y * 0.8 + 0.12, 0.0, 1.0)))
			var strip := color * (0.94 if i % 2 else 1.04)
			quad(corners[0], corners[1], corners[2], corners[3], strip, belly)
			quad(corners[0], corners[1], corners[2], corners[3], strip * 0.86, -belly)


func _transom(frame: PackedFloat32Array, strakes: int, side: Color, stripe: Color, keel: Color, deck: float) -> void:
	quad(_spot(frame, -frame[3] * 0.45, frame[4]), _spot(frame, frame[3] * 0.45, frame[4]), _side(frame, 1, 0.1), _side(frame, -1, 0.1), keel, Vector3.BACK)
	for k in strakes:
		var low := lerpf(0.1, frame[2], float(k) / strakes)
		var high := lerpf(0.1, frame[2], float(k + 1) / strakes)
		quad(_side(frame, -1, low), _side(frame, 1, low), _side(frame, 1, high), _side(frame, -1, high),
				stripe if k == strakes - 1 else side * (0.93 if k % 2 else 1.03), Vector3.BACK)
	var middle := Transform3D(Basis.IDENTITY, Vector3(0, (deck + frame[2]) * 0.5 + 0.01, frame[0] - 0.05))
	box(middle, Vector3(frame[1] * 2.0 - 0.1, frame[2] - deck + 0.06, 0.09), WOOD)


## Half width of the hull at a height. The sides open up a little towards the rail.
func _width(frame: PackedFloat32Array, height: float) -> float:
	return lerpf(frame[3], frame[1], pow(clampf(height / frame[2], 0.0, 1.0), 0.75))


func _side(frame: PackedFloat32Array, side: float, height: float) -> Vector3:
	return Vector3(side * _width(frame, height), height, frame[0])


func _spot(frame: PackedFloat32Array, x: float, y: float) -> Vector3:
	return Vector3(x, y, frame[0])


func _smooth(frames: Array) -> Array[PackedFloat32Array]:
	var result: Array[PackedFloat32Array] = []
	for i in frames.size() - 1:
		for step in SMOOTHNESS:
			var frame := PackedFloat32Array()
			for k in 5:
				frame.append(cubic_interpolate(frames[i][k], frames[i + 1][k], frames[maxi(i - 1, 0)][k],
						frames[mini(i + 2, frames.size() - 1)][k], float(step) / SMOOTHNESS))
			result.append(frame)
	result.append(PackedFloat32Array(frames[-1]))
	return result
