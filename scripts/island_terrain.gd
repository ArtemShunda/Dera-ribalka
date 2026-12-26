class_name IslandTerrain
extends RefCounted
## Turns an Island into a flat-shaded ground mesh, at sea size or at walking size.

enum Surface { GRASS, ROCK, SAND, PATH, LAKE_BED, STREAM_BED }

## The ground drops away below this depth (at sea size), and so goes under the seabed, which takes
## over from there. Deeper than anyone can wade.
const DIVE_DEPTH := 0.8

var island: Island
## Made when it is first asked for, because the rest may be computed in a thread.
var mesh: ArrayMesh:
	get:
		if mesh == null:
			mesh = ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)
			mesh.surface_set_material(0, LowPoly.SOLID)
			_arrays.clear()
		return mesh
## The mesh's triangles, for collision.
var faces := PackedVector3Array()

## Islands at sea size are kept, because the player returns to sea again and again.
static var _at_sea := {}

var _arrays := []
var _across := 1.0
var _up := 1.0
var _cell := 1.3
var _bumps: FastNoiseLite
var _points := PackedVector3Array()
## What each triangle is painted as, two per grid cell.
var _surfaces := PackedByteArray()
var _count := 0
var _half := 0.0


static func at_sea(from: Island) -> IslandTerrain:
	var key := [from.shape_seed, from.radius, from.dock_angle]
	if not _at_sea.has(key):
		_at_sea[key] = IslandTerrain.new(from, false)
	return _at_sea[key]


func _init(from: Island, ashore: bool) -> void:
	island = from
	if ashore:
		_across = Island.ACROSS
		_up = Island.UP
		_cell = 1.9
		_bumps = FastNoiseLite.new()
		_bumps.seed = island.shape_seed + 5
		_bumps.frequency = 0.05
		_bumps.fractal_octaves = 2
	_build()


## Ground height (x) and how trodden the ground is (y). Heights are measured from still water.
func sample(x: float, z: float) -> Vector2:
	var spot := island.sample(Vector2(x, z) / _across)
	var ground := spot.x * _up
	if _bumps and ground > 0.0:
		# Small lumps that would be invisible from the boat. Trails, clearings and the shore stay smooth.
		var bumps := _bumps.get_noise_2d(x, z) * 0.8 * maxf(1.0 - spot.y / Island.CLEARING, 0.0) * smoothstep(1.0, 6.0, ground)
		if island.has_lake():
			# A dip in the bank of a lake would let the water hang in the air.
			bumps *= smoothstep(Island.LAKE_BANK_WIDTH, Island.LAKE_BANK_WIDTH * 2.0, island.lake_shore_distance(Vector2(x, z) / _across))
		if island.has_stream():
			bumps *= smoothstep(Island.STREAM_HALF + 0.4, Island.STREAM_HALF + Island.STREAM_BANK, island.stream_distance(Vector2(x, z) / _across))
		ground += bumps
	var dive := ground + DIVE_DEPTH * _up
	if dive < 0.0:
		ground += dive * 2.0
	return Vector2(ground, spot.y)


## Height of the drawn ground, which lies between the points that sample() was asked for.
## Things that touch the ground need this one.
func surface_height(x: float, z: float) -> float:
	return _touch(x, z).x


## Nearly surface_height(), but many times faster. -INF outside of the island.
func rough_height(x: float, z: float) -> float:
	var spot := Vector2(x + _half, z + _half) / _cell
	var column := floori(spot.x)
	var row := floori(spot.y)
	if column < 0 or row < 0 or column >= _count - 1 or row >= _count - 1:
		return -INF
	var i := row * _count + column
	var part := spot - Vector2(column, row)
	return lerpf(lerpf(_points[i].y, _points[i + 1].y, part.x), lerpf(_points[i + _count].y, _points[i + _count + 1].y, part.x), part.y)


## What the drawn ground is made of at a point.
func surface_at(x: float, z: float) -> Surface:
	return int(_touch(x, z).y) as Surface


## Height (x) and Surface (y) of the triangle at a point.
func _touch(x: float, z: float) -> Vector2:
	var column := floori((x + _half) / _cell)
	var row := floori((z + _half) / _cell)
	for nearby: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var at := Vector2i(column, row) + nearby
		if at.x < 0 or at.y < 0 or at.x >= _count - 1 or at.y >= _count - 1:
			continue
		var triangles := _cell_triangles(at.y, at.x)
		for t in 2:
			var a := _points[triangles[t * 3]]
			var b := _points[triangles[t * 3 + 1]]
			var c := _points[triangles[t * 3 + 2]]
			var area := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
			if is_zero_approx(area):
				continue
			var u := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / area
			var v := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / area
			if u >= -0.0001 and v >= -0.0001 and u + v <= 1.0001:
				return Vector2(u * a.y + v * b.y + (1.0 - u - v) * c.y, _surfaces[(at.y * _count + at.x) * 2 + t])
	return Vector2(sample(x, z).x, Surface.ROCK)


## The two triangles of a grid cell, as six indices of points.
func _cell_triangles(row: int, column: int) -> PackedInt32Array:
	var i := row * _count + column
	if (row + column) % 2 == 0:
		return [i, i + 1, i + _count + 1, i, i + _count + 1, i + _count]
	return [i, i + 1, i + _count, i + 1, i + _count + 1, i + _count]


## Upward part of the ground's normal: 1 is flat, 0 is a wall.
func flatness(x: float, z: float) -> float:
	var here := sample(x, z).x
	var reach := _cell * 0.6
	var slope := Vector2(sample(x + reach, z).x - here, sample(x, z + reach).x - here) / reach
	return 1.0 / sqrt(1.0 + slope.length_squared())


func _build() -> void:
	var half := island.radius * 1.5 * _across
	var count := ceili(half * 2.0 / _cell) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = island.shape_seed
	var trodden := PackedFloat32Array()
	_count = count
	_half = half
	_surfaces.resize(count * count * 2)
	# Uneven spacing keeps the grid from showing.
	var shifts := PackedVector2Array()
	shifts.resize(count * count)
	for i in count * count:
		shifts[i] = Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * _cell
	# Asking for heights takes nearly all the time, so every row is a task of its own.
	island.paths()
	var rows := []
	rows.resize(count)
	var measure := func(row: int) -> void:
		var heights := PackedVector2Array()
		heights.resize(count)
		for column in count:
			var shift := shifts[row * count + column]
			heights[column] = sample(column * _cell - half + shift.x, row * _cell - half + shift.y)
		rows[row] = heights
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(measure, count, -1, true))
	_points.resize(count * count)
	trodden.resize(count * count)
	for row in count:
		var heights: PackedVector2Array = rows[row]
		for column in count:
			var i := row * count + column
			_points[i] = Vector3(column * _cell - half + shifts[i].x, heights[column].x, row * _cell - half + shifts[i].y)
			trodden[i] = heights[column].y

	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	# Well below the seabed, or its edge would show.
	var sunk := -4.0 * _up
	for row in count - 1:
		for column in count - 1:
			var i := row * count + column
			if maxf(maxf(_points[i].y, _points[i + 1].y), maxf(_points[i + count].y, _points[i + count + 1].y)) < sunk:
				continue
			var triangles := _cell_triangles(row, column)
			for t in 2:
				var a := triangles[t * 3]
				var b := triangles[t * 3 + 1]
				var c := triangles[t * 3 + 2]
				var normal := (_points[c] - _points[a]).cross(_points[b] - _points[a]).normalized()
				var middle := (_points[a] + _points[b] + _points[c]) / 3.0
				# The sea size is steeper, so compare slopes as if both had the same proportions.
				var steepness := sqrt(1.0 / maxf(normal.y * normal.y, 0.01) - 1.0) * _across / _up
				var surface := _surface_of(middle, steepness, (trodden[a] + trodden[b] + trodden[c]) / 3.0)
				_surfaces[i * 2 + t] = surface
				var color := _paint(middle, surface, steepness, rng.randf_range(-1.0, 1.0))
				for corner: int in [a, b, c]:
					faces.append(_points[corner])
					normals.append(normal)
					colors.append(color)
	_arrays.resize(Mesh.ARRAY_MAX)
	_arrays[Mesh.ARRAY_VERTEX] = faces
	_arrays[Mesh.ARRAY_NORMAL] = normals
	_arrays[Mesh.ARRAY_COLOR] = colors


func _surface_of(point: Vector3, steepness: float, path: float) -> Surface:
	var height := point.y / _up
	if island.has_lake() and height < island.lake_place().y + 0.12 and island.lake_shore_distance(Vector2(point.x, point.z) / _across) < 1.0:
		return Surface.LAKE_BED
	if island.has_stream() and island.stream_distance(Vector2(point.x, point.z) / _across) < Island.STREAM_HALF + 0.25:
		return Surface.STREAM_BED
	if path > 0.45:
		return Surface.PATH
	if height < Island.BEACH_HEIGHT * 1.05 and island.wildness(Vector2(point.x, point.z).angle()) < 0.45:
		return Surface.SAND
	if steepness > 1.0 or height < 1.0:
		return Surface.ROCK
	return Surface.GRASS


func _paint(point: Vector3, surface: Surface, steepness: float, luck: float) -> Color:
	var height := point.y / _up
	var color := island.grass_color
	match surface:
		Surface.PATH:
			color = island.path_color
		Surface.SAND:
			color = island.sand_color
		Surface.LAKE_BED:
			# Damp earth at the edge, then mud with darker weedy patches.
			var depth := clampf((island.lake_place().y - height) / Island.LAKE_DEPTH, 0.0, 1.0)
			color = island.path_color.lerp(island.sand_color, 0.35).lerp(Color(0.25, 0.3, 0.2), smoothstep(0.1, 0.9, depth)) * lerpf(0.85, 1.0, depth)
		Surface.STREAM_BED:
			# Wet pebbles.
			color = island.rock_color.lerp(island.path_color, 0.4) * (0.72 + 0.12 * luck)
		Surface.ROCK:
			if steepness > 1.25 or height < 1.0:
				# Layers of darker and lighter stone.
				var layer := posmod(floori(height / 0.95 + luck * 0.25), 3)
				color = island.rock_color * [0.8, 1.0, 1.16][layer]
			else:
				color = island.grass_color.lerp(island.rock_color, 0.45)
		Surface.GRASS:
			color = island.grass_color.lerp(island.sand_color, 0.12 + 0.12 * sin(point.x / _across * 0.35) * cos(point.z / _across * 0.3))
	if height < 0.0:
		color = Seabed.paint_at(Seabed.shore_color(island, Vector2(point.x, point.z).angle()), -height)
	elif height < 0.22 and surface != Surface.PATH:
		color = color * 0.72  # Wet from the waves.
	color = color * (1.0 + luck * 0.045)
	color.a = 1.0
	return color
