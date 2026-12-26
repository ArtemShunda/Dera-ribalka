class_name LowPoly
extends RefCounted
## Builds flat-shaded, vertex-coloured meshes out of simple solids.

const SOLID := preload("res://assets/materials/low_poly.tres")
const GLOW := preload("res://assets/materials/glow.tres")

## Random brightness difference between faces, for a hand-painted look.
var shade_variation := 0.06
## Whether a flat face has one shade. Otherwise each of its triangles has its own, and a board looks creased.
var has_even_faces := true
## Everything added is placed relative to this.
var base := Transform3D.IDENTITY
## Tells the height of the ground at (x, z), so that loose things can stand on it.
var ground := Callable()
## Triangles that nobody sees, but that can be walked on: slopes over steps.
var slopes := PackedVector3Array()

var _rng := RandomNumberGenerator.new()
var _solid: Array = _new_arrays()
var _glow: Array = _new_arrays()


func _init(random_seed := 1, on_ground := Callable()) -> void:
	_rng.seed = random_seed
	ground = on_ground


## Puts whatever is added next on the ground at a spot. See settle().
func stand_at(x: float, z: float, yaw := 0.0, reach := Vector2(0.5, 0.5), lies := false) -> void:
	base = settle(ground, x, z, yaw, reach, lies) if ground.is_valid() else Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))


## A place on uneven ground for something that covers "reach" metres to each side.
## It stands upright, or lies along the slope, and never has air under it.
static func settle(height: Callable, x: float, z: float, yaw: float, reach: Vector2, lies: bool) -> Transform3D:
	var turn := Basis(Vector3.UP, yaw)
	var heights := {}
	for side: float in [-1.0, 0.0, 1.0]:
		for ahead: float in [-1.0, 0.0, 1.0]:
			var spot := turn * Vector3(side * reach.x, 0, ahead * reach.y)
			heights[Vector2(side, ahead)] = height.call(x + spot.x, z + spot.z)
	if not lies:
		return Transform3D(turn, Vector3(x, heights.values().min(), z))
	var rise := Vector2(heights[Vector2(1, 0)] - heights[Vector2(-1, 0)], heights[Vector2(0, 1)] - heights[Vector2(0, -1)]) * 0.5
	var origin := INF
	for corner: Vector2 in heights:
		origin = minf(origin, heights[corner] - rise.dot(corner))
	var forward := (turn * Vector3(0, rise.y, reach.y)).normalized()
	var up := forward.cross(turn * Vector3(reach.x, rise.x, 0)).normalized()
	return Transform3D(Basis(up.cross(forward), up, forward), Vector3(x, origin, z))


func build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for part: Array in [[_solid, SOLID], [_glow, GLOW]]:
		var arrays: Array = part[0]
		if arrays[0].is_empty():
			continue
		var surface := []
		surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX] = arrays[0]
		surface[Mesh.ARRAY_NORMAL] = arrays[1]
		surface[Mesh.ARRAY_COLOR] = arrays[2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
		mesh.surface_set_material(mesh.get_surface_count() - 1, part[1])
	if not slopes.is_empty():
		mesh.set_meta("slopes", slopes)
	return mesh


## Adds a triangle whose front faces roughly towards "outward".
func triangle(a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3, glow := false) -> void:
	_face(a, b, c, color if glow else _shaded(color), outward, glow)


func _shaded(color: Color) -> Color:
	var shade := 1.0 + _rng.randf_range(-shade_variation, shade_variation)
	return Color(color.r * shade, color.g * shade, color.b * shade)


func _face(a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3, glow: bool) -> void:
	a = base * a
	b = base * b
	c = base * c
	outward = base.basis * outward
	var normal := (b - a).cross(c - a)
	if normal.is_zero_approx():
		return
	# Godot's front faces are clockwise.
	if normal.dot(outward) > 0.0:
		var swap := b
		b = c
		c = swap
	else:
		normal = -normal
	normal = normal.normalized()
	var arrays := _glow if glow else _solid
	for corner: Vector3 in [a, b, c]:
		arrays[0].append(corner)
		arrays[1].append(normal)
		arrays[2].append(color)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, outward: Vector3, glow := false) -> void:
	if glow or not has_even_faces:
		triangle(a, b, c, color, outward, glow)
		triangle(a, c, d, color, outward, glow)
		return
	var shade := _shaded(color)
	# As much luck is used up either way, or all boulders after this would look different.
	_shaded(color)
	_face(a, b, c, shade, outward, false)
	_face(a, c, d, shade, outward, false)


## A flat, convex piece with any outline, as thick as the vector is long.
func slab(outline: PackedVector3Array, thick: Vector3, color: Color) -> void:
	var middle := Vector3.ZERO
	for corner in outline:
		middle += corner / outline.size()
	var front := _shaded(color)
	var back := _shaded(color)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		if i > 0 and i < outline.size() - 1:
			_face(outline[0] + thick, a + thick, b + thick, front, thick, false)
			_face(outline[0], a, b, back, -thick, false)
		quad(a, b, b + thick, a + thick, color, (a + b) * 0.5 - middle)


## A board from one point to another. Its broad side faces "outward".
func plank(from: Vector3, to: Vector3, wide: float, thick: float, outward: Vector3, color: Color) -> void:
	var along := (to - from).normalized()
	var side := along.cross(outward).normalized()
	box(Transform3D(Basis(side, side.cross(-along), along), (from + to) * 0.5), Vector3(wide, thick, from.distance_to(to)), color)


## A box centred on the transform. "taper" scales its top.
func box(at: Transform3D, size: Vector3, color: Color, taper := 1.0, glow := false) -> void:
	var h := size * 0.5
	var ring := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for corner: Vector2 in ring:
		low.append(at * Vector3(corner.x * h.x, -h.y, corner.y * h.z))
		high.append(at * Vector3(corner.x * h.x * taper, h.y, corner.y * h.z * taper))
	_shell(at.origin, low, high, color, color, glow)


## A round-ish column standing on the transform's origin. A top radius of 0 makes a cone.
func column(at: Transform3D, bottom: float, top: float, height: float, sides: int, color: Color, glow := false, cap := color) -> void:
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for i in sides:
		var spoke := Vector2.from_angle(TAU * i / sides)
		low.append(at * Vector3(spoke.x * bottom, 0.0, spoke.y * bottom))
		high.append(at * Vector3(spoke.x * top, height, spoke.y * top))
	_shell(at * Vector3(0.0, height * 0.5, 0.0), low, high, color, cap, glow)


## A pitched roof: a triangular prism whose ridge runs along the transform's Z axis.
func roof(at: Transform3D, size: Vector3, color: Color, gable: Color) -> void:
	var w := size.x * 0.5
	var d := size.z * 0.5
	var ends := []
	for z: float in [-d, d]:
		ends.append([at * Vector3(-w, 0, z), at * Vector3(w, 0, z), at * Vector3(0, size.y, z)])
	var back: Array = ends[0]
	var front: Array = ends[1]
	triangle(back[0], back[1], back[2], gable, -at.basis.z)
	triangle(front[0], front[1], front[2], gable, at.basis.z)
	quad(back[0], front[0], front[2], back[2], color, at.basis * Vector3(-size.y, w, 0))
	quad(back[1], front[1], front[2], back[2], color, at.basis * Vector3(size.y, w, 0))
	quad(back[0], back[1], front[1], front[0], gable, -at.basis.y)


## A beam between two points. The cut ends can have a colour of their own.
func beam(from: Vector3, to: Vector3, thickness: float, color: Color, end_thickness := -1.0, sides := 5, cut := color) -> void:
	var up := (to - from).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var basis := Basis(side, up, side.cross(up))
	var end := thickness if end_thickness < 0.0 else end_thickness
	column(Transform3D(basis, from), thickness, end, from.distance_to(to), sides, color, false, cut)


## An uneven boulder around the transform's origin.
func boulder(at: Transform3D, size: Vector3, color: Color, roughness := 0.25) -> void:
	var rings := []
	for level: Vector2 in [Vector2(-0.55, 0.8), Vector2(0.1, 1.0), Vector2(0.7, 0.62)]:
		var ring := PackedVector3Array()
		for i in 7:
			var spoke := Vector2.from_angle(TAU * (i + _rng.randf_range(-0.25, 0.25)) / 7.0) * level.y
			var bump := 1.0 + _rng.randf_range(-roughness, roughness)
			ring.append(at * (Vector3(spoke.x * bump, level.x * (1.0 + _rng.randf_range(-0.2, 0.2)), spoke.y * bump) * size))
		rings.append(ring)
	var top := at * (Vector3(_rng.randf_range(-0.2, 0.2), 0.95, _rng.randf_range(-0.2, 0.2)) * size)
	for r in 2:
		_shell(at.origin, rings[r], rings[r + 1], color, color, false, false)
	for i in 7:
		var a: Vector3 = rings[2][i]
		var b: Vector3 = rings[2][(i + 1) % 7]
		triangle(a, b, top, color, (a + b + top) / 3.0 - at.origin)


func _shell(center: Vector3, low: PackedVector3Array, high: PackedVector3Array, color: Color, cap: Color, glow: bool, capped := true) -> void:
	var count := low.size()
	var low_center := Vector3.ZERO
	var high_center := Vector3.ZERO
	for i in count:
		low_center += low[i] / count
		high_center += high[i] / count
	var is_even := has_even_faces and not glow
	var low_cap := cap * (1.0 - shade_variation * 0.5)
	var high_cap := cap * (1.0 + shade_variation * 0.5)
	for i in count:
		var j := (i + 1) % count
		quad(low[i], low[j], high[j], high[i], color, (low[i] + low[j] + high[i] + high[j]) / 4.0 - center, glow)
		if capped and is_even:
			_shaded(cap)
			_shaded(cap)
			_face(low[i], low[j], low_center, low_cap, low_center - high_center, false)
			_face(high[i], high[j], high_center, high_cap, high_center - low_center, false)
		elif capped:
			triangle(low[i], low[j], low_center, cap, low_center - high_center, glow)
			triangle(high[i], high[j], high_center, cap, high_center - low_center, glow)


func _new_arrays() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
