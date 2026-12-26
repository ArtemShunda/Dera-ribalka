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
const RUBBER := Color(0.2, 0.2, 0.205)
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
## Parts that are not in the mesh, because they hang, flap or turn. Saved with it for BoatRigging.
var moving: Array[Dictionary] = []
## An opening in the deck, seen from above. Set it before hull().
var deck_opening := Rect2()


func _init(random_seed := 1, on_ground := Callable()) -> void:
	super(random_seed, on_ground)
	has_even_faces = false


func build() -> ArrayMesh:
	var mesh := super()
	if not moving.is_empty():
		mesh.set_meta("moving", moving)
	return mesh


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
				_deck_board([_spot(a, s * a_edge * p / 4.0, a_deck), _spot(b, s * b_edge * p / 4.0, b_deck),
						_spot(b, s * b_edge * (p + 1) / 4.0, b_deck), _spot(a, s * a_edge * (p + 1) / 4.0, a_deck)],
						PALE_WOOD * (0.88 if p % 2 else 1.0))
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


## A piece of the deck, without what lies over the opening.
func _deck_board(corners: PackedVector3Array, color: Color) -> void:
	var flat := PackedVector2Array()
	for corner in corners:
		flat.append(Vector2(corner.x, corner.z))
	var hole := PackedVector2Array([deck_opening.position, Vector2(deck_opening.end.x, deck_opening.position.y), deck_opening.end, Vector2(deck_opening.position.x, deck_opening.end.y)])
	if not deck_opening.has_area() or Geometry2D.intersect_polygons(flat, hole).is_empty():
		quad(corners[0], corners[1], corners[2], corners[3], color, Vector3.UP)
		return
	for piece in Geometry2D.clip_polygons(flat, hole):
		var order := Geometry2D.triangulate_polygon(piece)
		for i in range(0, order.size(), 3):
			var spots := PackedVector3Array()
			for k in 3:
				spots.append(Vector3(piece[order[i + k]].x, corners[0].y, piece[order[i + k]].y))
			triangle(spots[0], spots[1], spots[2], color, Vector3.UP)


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


## Old tyres on ropes over the side. They swing, and bump against the hull.
func fenders(spots: Array, radius := 0.23) -> void:
	var tyre := _part()
	tyre.tyre(_down(radius + 0.01), radius)
	# The rope goes through the tyre and around it.
	for s: float in [-1.0, 1.0]:
		tyre.beam(Vector3(0, 0.02, 0), Vector3(0, -0.02, s * 0.075), 0.014, ROPE, -1.0, 4)
		tyre.beam(Vector3(0, -0.02, s * 0.075), Vector3(0, -radius * 0.5, s * 0.055), 0.014, ROPE, -1.0, 4)
	tyre.beam(Vector3(0, -radius * 0.5, -0.06), Vector3(0, -radius * 0.5, 0.06), 0.014, ROPE, -1.0, 4)
	var mesh := tyre.build()
	for z: float in spots:
		var rail := rail_at(z)
		var ahead := rail_at(z - 0.12)
		var astern := rail_at(z + 0.12)
		var drop := 0.13
		for s: float in [-1.0, 1.0]:
			# Along the side and up it, which gives the plane that it lies against.
			var along := Vector3(s * (ahead.x - astern.x), 0, ahead.z - astern.z).normalized()
			var top := Vector3(s * rail.x, rail.y, z)
			var low := Vector3(s * _half_width_at(z, rail.y * 0.45), rail.y * 0.45, z)
			var out := along.cross(top - low).normalized()
			out *= signf(out.x) * s
			var from := top + Vector3(s * 0.075, 0.03, 0)
			_hang(mesh, from, drop, radius, { wall = Plane(out, top), gap = 0.085, facing = Basis(along.cross(Vector3.UP).normalized(), Vector3.UP, along) * Basis(Vector3.UP, PI * 0.5) })
			# Made fast to a cleat on the rail.
			beam(from + Vector3(0, -0.01, 0), top + Vector3(-s * 0.02, 0.055, 0), 0.016, ROPE, -1.0, 4)
			box(Transform3D(Basis.IDENTITY, top + Vector3(-s * 0.045, 0.055, 0)), Vector3(0.035, 0.035, 0.13), DARK_WOOD)


## A worn car tyre that faces the transform's Z axis.
func tyre(at: Transform3D, radius: float) -> void:
	var hole := radius * 0.54
	var profile: Array[Vector2] = [Vector2(hole, -0.035), Vector2(lerpf(hole, radius, 0.45), -0.066), Vector2(radius * 0.95, -0.056), Vector2(radius, -0.034),
			Vector2(radius, 0.034), Vector2(radius * 0.95, 0.056), Vector2(lerpf(hole, radius, 0.45), 0.066), Vector2(hole, 0.035)]
	var side := RUBBER * 1.25
	var strips: Array[Color] = [side * 0.85, side, RUBBER * 0.9, RUBBER, RUBBER * 0.9, side, side * 0.85, RUBBER * 0.5]
	_torus(at, profile, 16, func(strip: int, i: int) -> Color:
		# Blocks of tread around the outside.
		return strips[strip] * (0.72 if i % 2 and strip in [2, 3, 4] else 1.0))


## A ring with a cross-section of (distance from the middle, along Z) points. "paint" gives the colour of
## a strip of that section and a piece of the round.
func _torus(at: Transform3D, profile: Array[Vector2], sides: int, paint: Callable) -> void:
	var middle := Vector2.ZERO
	for spot in profile:
		middle += spot / profile.size()
	for i in sides:
		var a := Vector2.from_angle(TAU * i / sides + PI * 0.5)
		var b := Vector2.from_angle(TAU * (i + 1) / sides + PI * 0.5)
		var half := (a + b) * 0.5
		for k in profile.size():
			var p := profile[k]
			var q := profile[(k + 1) % profile.size()]
			var out := (p + q) * 0.5 - middle
			quad(at * Vector3(a.x * p.x, a.y * p.x, p.y), at * Vector3(b.x * p.x, b.y * p.x, p.y), at * Vector3(b.x * q.x, b.y * q.x, q.y), at * Vector3(a.x * q.x, a.y * q.x, q.y),
					paint.call(k, i), at.basis * Vector3(half.x * out.x, half.y * out.x, out.y))


## A body of rings around the transform's Y axis: (radius, height) points from the bottom up, and the
## colour of every stretch between them.
func _turned(at: Transform3D, profile: Array[Vector2], sides: int, colors: Array[Color]) -> void:
	for i in sides:
		var a := Vector2.from_angle(TAU * i / sides)
		var b := Vector2.from_angle(TAU * (i + 1) / sides)
		var half := (a + b) * 0.5
		for k in profile.size() - 1:
			var p := profile[k]
			var q := profile[k + 1]
			quad(at * Vector3(a.x * p.x, p.y, a.y * p.x), at * Vector3(b.x * p.x, p.y, b.y * p.x), at * Vector3(b.x * q.x, q.y, b.y * q.x), at * Vector3(a.x * q.x, q.y, a.y * q.x),
					colors[k], at.basis * Vector3(half.x * (q.y - p.y), p.x - q.x, half.y * (q.y - p.y)))


## Buoys for the pots, side by side on a pole between two posts that stand on the port rail.
func buoy_rack(from_z: float, to_z: float, height: float, colors: Array) -> void:
	var ends: Array[Vector3] = []
	for z: float in [from_z, to_z]:
		var rail := rail_at(z)
		var foot := Vector3(-rail.x + 0.05, rail.y, z)
		ends.append(foot + Vector3(0, height, 0))
		beam(foot - Vector3(0, 0.12, 0), foot + Vector3(0, height + 0.06, 0), 0.03, DARK_WOOD, 0.026, 6)
	var over := (ends[1] - ends[0]).normalized() * 0.08
	beam(ends[0] - over, ends[1] + over, 0.024, PALE_WOOD, -1.0, 6)
	for i in colors.size():
		var at := ends[0].lerp(ends[1], (i + 0.5) / colors.size())
		ring(Transform3D(Basis(Vector3.UP, atan2(over.x, over.z)), at), 0.03, 0.01, [ROPE], 6)
		_hang(pot_buoy(colors[i]), at + Vector3(0, -0.03, 0), 0.1 + 0.05 * (i % 2), 0.2, { girth = 0.095 })


## A painted float on a stick, as it marks a crab pot. It hangs from its origin.
func pot_buoy(color: Color) -> ArrayMesh:
	var made := _part()
	made.beam(Vector3(0, -0.46, 0), Vector3(0, -0.03, 0), 0.014, DARK_WOOD, -1.0, 5)
	made.ring(_down(0.02), 0.022, 0.008, [ROPE], 6)
	made._turned(Transform3D.IDENTITY, [Vector2(0.02, -0.4), Vector2(0.066, -0.36), Vector2(0.092, -0.28), Vector2(0.092, -0.21), Vector2(0.078, -0.14), Vector2(0.045, -0.095), Vector2(0.012, -0.085)], 9,
			[color * 0.8, color * 0.9, CREAM * 0.9, color, color, color * 0.9] as Array[Color])
	return made.build()


## A lantern that swings on a short rope, with the boat's lamp in it. Gives the middle of its glass.
func hanging_lamp(from: Vector3, rope: float, size: float) -> Vector3:
	var made := _part()
	var down := 0.1 + size * 1.6
	made.ship_lamp(Vector3(0, -down, 0), size)
	made.ring(_down(0.02), 0.022, 0.007, [IRON], 6)
	var glass := Vector3(0, -down + 0.06 + size * 0.55, 0)
	_hang(made.build(), from, rope, -glass.y, { lamp = glass })
	return from + Vector3(0, -rope, 0) + glass


## A pulley with a hook, on a rope.
func hanging_block(from: Vector3, rope: float) -> void:
	var made := _part()
	for s: float in [-1.0, 1.0]:
		made.box(Transform3D(Basis.IDENTITY, Vector3(s * 0.038, -0.13, 0)), Vector3(0.02, 0.22, 0.13), WOOD * 0.9)
	made.column(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.03, -0.13, 0)), 0.055, 0.055, 0.06, 8, IRON)
	made.box(_down(0.015), Vector3(0.1, 0.03, 0.05), IRON)
	made.beam(Vector3(0, -0.23, 0), Vector3(0, -0.33, 0), 0.014, IRON, -1.0, 4)
	made.beam(Vector3(0, -0.33, 0), Vector3(0, -0.37, 0.05), 0.016, IRON, -1.0, 4)
	made.beam(Vector3(0, -0.37, 0.05), Vector3(0, -0.31, 0.09), 0.016, IRON, 0.006, 4)
	_hang(made.build(), from, rope, 0.18, {})


## A pennant that flies from a mast.
func flag(at: Vector3, color: Color, long := 0.72, high := 0.27) -> void:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var held := PackedInt32Array()
	var columns := 8
	for r in 3:
		held.append(r * columns)
		for c in columns:
			var u := c / (columns - 1.0)
			points.append(at + Vector3(0, (r * 0.5 - 0.5) * high * lerpf(1.0, 0.16, u) - high * 0.5, u * long))
	for r in 2:
		for c in columns - 1:
			colors.append(color * (0.92 if c % 2 else 1.04) if c > 0 else CREAM * 0.85)
	for y: float in [0.0, -high]:
		ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at + Vector3(0, y, -0.01)), 0.03, 0.008, [ROPE], 6)
	moving.append({ kind = "flag", points = points, columns = columns, colors = colors, held = held })


## A part of its own that turns around a point: "spin" goes round and round, "rod" bends in the wind,
## "rudder" follows the helm. "made" is drawn around that point.
func add_moving(kind: String, at: Vector3, made: BoatBuilder) -> void:
	moving.append({ kind = kind, at = at, mesh = made.build() })


## See Cord. "reach" is from the end of the rope to the middle of what hangs there.
func _hang(mesh: ArrayMesh, from: Vector3, rope: float, reach: float, more: Dictionary) -> void:
	moving.append({ kind = "hang", mesh = mesh, from = from, rope = rope, reach = reach, thickness = 0.014, facing = Basis.IDENTITY, girth = 0.0 }.merged(more, true))


## Draws something that is saved apart from the hull.
static func _part() -> BoatBuilder:
	var made := BoatBuilder.new(11)
	made.shade_variation = 0.03
	return made


static func _down(depth: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, -depth, 0))


## Half the width of the hull at a distance along it and a height.
func _half_width_at(z: float, height: float) -> float:
	for i in _frames.size() - 1:
		var a := _frames[i]
		var b := _frames[i + 1]
		if z <= a[0] and z >= b[0]:
			return lerpf(_width(a, height), _width(b, height), (a[0] - z) / (a[0] - b[0]))
	return _width(_frames[0], height)


## A ring that faces the transform's Z axis.
func ring(at: Transform3D, radius: float, thickness: float, colors: Array, sides := 8) -> void:
	for i in sides:
		var a := Vector2.from_angle(TAU * i / sides) * radius
		var b := Vector2.from_angle(TAU * (i + 1) / sides) * radius
		beam(at * Vector3(a.x, a.y, 0), at * Vector3(b.x, b.y, 0), thickness, colors[i % colors.size()], -1.0, 5)


## Hangs on a peg on a wall and faces the transform's Z axis, which points away from that wall.
func life_ring(at: Transform3D) -> void:
	var made := _part()
	var profile: Array[Vector2] = []
	for i in 7:
		profile.append(Vector2(0.2, 0) + Vector2(cos(TAU * i / 7.0) * 0.056, sin(TAU * i / 7.0) * 0.045))
	made._torus(_down(0.2), profile, 16, func(_strip: int, i: int) -> Color: return RED if i % 4 == 0 else CREAM)
	# A line to hold on to runs around it.
	for i in 4:
		var a := Vector2.from_angle(TAU * i / 4.0 + PI * 0.375) * 0.262
		var b := Vector2.from_angle(TAU * (i + 1) / 4.0 + PI * 0.375) * 0.262
		var out := (a + b) * 0.5 * 1.42
		made.beam(Vector3(a.x, a.y - 0.2, 0), Vector3(out.x, out.y - 0.2, 0), 0.008, ROPE, -1.0, 4)
		made.beam(Vector3(out.x, out.y - 0.2, 0), Vector3(b.x, b.y - 0.2, 0), 0.008, ROPE, -1.0, 4)
	var peg := at * Vector3(0, 0.15, 0)
	var out := at.basis.z.normalized()
	beam(peg - out * 0.1, peg + out * 0.07, 0.016, DARK_WOOD, -1.0, 5)
	_hang(made.build(), peg + Vector3(0, 0.012, 0), 0.0, 0.2, { wall = Plane(out, peg), gap = 0.001, facing = at.basis })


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


## The points of a sail between four corners, row by row from the lowest.
static func sail_points(low_front: Vector3, high_front: Vector3, high_back: Vector3, low_back: Vector3, columns: int, rows: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	for r in rows:
		for c in columns:
			var u := c / (columns - 1.0)
			points.append(low_front.lerp(low_back, u).lerp(high_front.lerp(high_back, u), r / (rows - 1.0)))
	return points


## Sewn from strips.
static func sail_colors(color: Color, columns: int, rows: int) -> PackedColorArray:
	var colors := PackedColorArray()
	for r in rows - 1:
		for c in columns - 1:
			colors.append(color * (0.93 if r % 2 else 1.02) * (0.98 if c % 2 else 1.0))
	return colors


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
