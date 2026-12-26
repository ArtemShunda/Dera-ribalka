class_name Seabed
extends Node3D
## The ground under the sea, wherever the water is shallow enough to see it: around islands, reefs
## and shoals. Further out it sinks into the dark. Things standing or swimming there simply show
## through the water. Sea.get_depth() knows how deep it is.

## Metres between points at sea size. Ashore everything is larger.
const CELL := 4.0
## Nothing is built below this depth: the water hides it anyway.
const DEEPEST := 20.0
## Depth at the foot of reef rocks, and on top of a shoal.
const REEF_DEPTH := 5.0
const SHOAL_DEPTH := 8.5
const SAND := Color(0.6, 0.54, 0.4)
const STONE := Color(0.3, 0.32, 0.33)
const WEED := Color(0.2, 0.3, 0.2)

var _size: float
var _cell: float
## Depth in metres at each point of the grid that has ground.
var _depths := {}
## The colour of the beach or cliff that each point goes on from.
var _shores := {}
## Points under an island, which have no ground here.
var _inland := {}
## The same depths as a picture for the water shader, in metres at sea size, and the area it covers.
var depth_picture: Image
var depth_area := Rect2()
var _patches := FastNoiseLite.new()


func _init(size := 1.0) -> void:
	_size = size
	_cell = CELL * size
	_patches.seed = 5
	_patches.frequency = 0.035 / size


## The slope that goes on where an island's beach ends. Cliffs drop faster than the landing cove.
func add_shore(middle: Vector2, island: Island, across: float) -> void:
	var reach := island.radius * 1.5 * across + 60.0 * _size
	for point in _points_around(middle, reach):
		var out := Vector2(point) * _cell - middle
		var angle := out.angle()
		var off := (out.length() - island.shore_radius(angle) * across) / _size
		if off < -4.0:
			_inland[point] = true
			continue
		off = maxf(off, 0.0) * lerpf(1.0, 1.5, island.wildness(angle))
		if _raise(point, 0.9 + 0.2 * off + 0.0015 * off * off):
			_shores[point] = shore_color(island, angle)


## What an island's shore is made of where it goes under water. The island's own ground uses this
## too, so that nobody can see where one ends and the other begins.
static func shore_color(island: Island, angle: float) -> Color:
	return island.sand_color.lerp(island.rock_color, smoothstep(0.3, 0.6, island.wildness(angle))) * 0.72


## The shore's colour slowly turns into that of the open seabed.
static func paint_at(shore: Color, depth: float) -> Color:
	return shore.lerp(SAND.lerp(STONE, smoothstep(4.0, 14.0, depth) * 0.6), smoothstep(1.5, 7.0, depth))


## A hill under water, "top" metres below the surface.
func add_mound(middle: Vector2, radius: float, top: float) -> void:
	for point in _points_around(middle, radius * _size):
		var part := (Vector2(point) * _cell).distance_to(middle) / (radius * _size)
		_raise(point, lerpf(top, DEEPEST + 3.0, smoothstep(0.15, 1.0, part)))


func build() -> void:
	_draw_depths()
	var faces := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var weeds: Array[Transform3D] = []
	var stones: Array[Transform3D] = []
	for corner: Vector2i in _depths:
		var spots := PackedVector3Array()
		for step: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			if _depths.has(corner + step):
				spots.append(_spot(corner + step))
		if spots.size() < 4 or minf(minf(-spots[0].y, -spots[1].y), minf(-spots[2].y, -spots[3].y)) > DEEPEST * _size:
			continue
		for triangle: Array in ([[0, 1, 2], [0, 2, 3]] if (corner.x + corner.y) % 2 == 0 else [[0, 1, 3], [1, 2, 3]]):
			var a := spots[triangle[0]]
			var b := spots[triangle[1]]
			var c := spots[triangle[2]]
			var normal := (c - a).cross(b - a).normalized()
			var color := _paint((a + b + c) / 3.0, _shores.get(corner, SAND), normal.y, _luck(corner, triangle[1]))
			for vertex: Vector3 in [a, b, c]:
				faces.append(vertex)
				normals.append(normal)
				colors.append(color)
		_grow(corner, spots, weeds, stones)
	if faces.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, LowPoly.SOLID)
	var ground := MeshInstance3D.new()
	ground.mesh = mesh
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	_scatter(_weed_mesh(), weeds)
	_scatter(_stone_mesh(), stones)


func _draw_depths() -> void:
	if _depths.is_empty():
		return
	var area := Rect2i(_depths.keys()[0], Vector2i.ZERO)
	for point: Vector2i in _depths:
		area = area.expand(point)
	# With a border of deep water, which goes on for ever outside the picture.
	area = area.grow(2)
	depth_picture = Image.create_empty(area.size.x, area.size.y, false, Image.FORMAT_RF)
	depth_picture.fill(Color(DEEPEST + 3.0, 0, 0))
	for point: Vector2i in _inland:
		if area.has_point(point):
			depth_picture.set_pixelv(point - area.position, Color(0, 0, 0))
	for point: Vector2i in _depths:
		depth_picture.set_pixelv(point - area.position, Color(_depths[point] / _size, 0, 0))
	depth_area = Rect2((Vector2(area.position) - Vector2(0.5, 0.5)) * _cell, Vector2(area.size) * _cell)


## Metres of water above the ground at a point, when the sea is flat.
func depth_at(point: Vector3) -> float:
	var place := Vector2(point.x, point.z) / _cell
	var low := Vector2i(place.floor())
	var part := place - Vector2(low)
	var near := lerpf(_depth_of(low), _depth_of(low + Vector2i(1, 0)), part.x)
	var far := lerpf(_depth_of(low + Vector2i(0, 1)), _depth_of(low + Vector2i(1, 1)), part.x)
	return lerpf(near, far, part.y)


func _depth_of(point: Vector2i) -> float:
	return _depths.get(point, INF if _depths.is_empty() else (DEEPEST + 3.0) * _size)


func _points_around(middle: Vector2, reach: float) -> Array[Vector2i]:
	var points: Array[Vector2i] = []
	var from := Vector2i(((middle - Vector2.ONE * reach) / _cell).floor())
	var to := Vector2i(((middle + Vector2.ONE * reach) / _cell).ceil())
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			if (Vector2(x, y) * _cell).distance_to(middle) <= reach:
				points.append(Vector2i(x, y))
	return points


## False if the ground there is higher already.
func _raise(point: Vector2i, depth: float) -> bool:
	# Uneven, but never so much that a boat could touch it.
	depth *= 1.0 + 0.18 * _patches.get_noise_2dv(Vector2(point) * _cell * 2.0)
	if _depths.get(point, INF) <= depth * _size:
		return false
	_depths[point] = depth * _size
	return true


## Uneven spacing keeps the grid from showing.
func _spot(point: Vector2i) -> Vector3:
	return Vector3((point.x + _luck(point, 1) * 0.28) * _cell, -_depths[point], (point.y + _luck(point, 2) * 0.28) * _cell)


## A fixed random number from -1 to 1 for each point.
func _luck(point: Vector2i, salt: int) -> float:
	return (hash(Vector3i(point.x, point.y, salt)) % 2001) / 1000.0 - 1.0


func _paint(middle: Vector3, shore: Color, flat: float, luck: float) -> Color:
	var depth := -middle.y / _size
	# Weed and bare stone keep away from the beach.
	var wild := smoothstep(2.0, 5.0, depth)
	var color := paint_at(shore, depth).lerp(STONE, smoothstep(0.96, 0.8, flat) * wild)
	if _patches.get_noise_2d(middle.x, middle.z) > 0.18:
		color = color.lerp(WEED, 0.6 * wild)
	color *= 1.0 + luck * 0.06
	color.a = 1.0
	return color


## Seaweed in the darker patches, and loose stones here and there.
func _grow(corner: Vector2i, spots: PackedVector3Array, weeds: Array[Transform3D], stones: Array[Transform3D]) -> void:
	var depth := -spots[0].y / _size
	if depth < 2.0 or depth > 13.0:
		return
	var is_weedy := _patches.get_noise_2d(spots[0].x, spots[0].z) > 0.18
	for i in (3 if is_weedy else 1):
		var along := absf(_luck(corner, 10 + i))
		var place := spots[0].lerp(spots[1], along).lerp(spots[3].lerp(spots[2], along), absf(_luck(corner, 20 + i)))
		var turn := Basis(Vector3.UP, _luck(corner, 30 + i) * PI)
		var luck := absf(_luck(corner, 40 + i))
		if is_weedy:
			weeds.append(Transform3D(turn.scaled(Vector3(1.0, minf(depth * 0.4, 1.4 + 1.8 * luck), 1.0) * _size), place))
		elif luck > 0.72:
			stones.append(Transform3D(turn.scaled(Vector3.ONE * (luck - 0.35) * 2.0 * _size), place))


func _scatter(mesh: Mesh, places: Array[Transform3D]) -> void:
	if places.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## A tuft of seaweed, one metre high.
func _weed_mesh() -> Mesh:
	var made := LowPoly.new(3)
	for i in 5:
		var out := Vector2.from_angle(TAU * i / 5.0)
		var foot := Vector3(out.x, 0.0, out.y) * 0.3
		var bend := foot * 1.6 + Vector3(0, 0.55, 0)
		made.beam(foot - Vector3(0, 0.1, 0), bend, 0.09, WEED * 0.8, 0.11, 3)
		made.beam(bend, foot * 1.3 + Vector3(0.12, 0.8 + 0.05 * i, 0), 0.11, WEED * 1.15, 0.01, 3)
	return made.build()


func _stone_mesh() -> Mesh:
	var made := LowPoly.new(4)
	made.boulder(Transform3D.IDENTITY, Vector3(1.0, 0.75, 0.85), STONE, 0.2)
	return made.build()
