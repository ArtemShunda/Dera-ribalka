class_name IslandTerrain
extends RefCounted
## Turns an Island into a flat-shaded ground mesh, at sea size or at walking size.

var island: Island
var mesh: ArrayMesh
## The mesh's triangles, for collision.
var faces := PackedVector3Array()

var _across := 1.0
var _up := 1.0
var _cell := 1.3
var _bumps: FastNoiseLite


func _init(from: Island, ashore: bool) -> void:
	island = from
	if ashore:
		_across = Island.ACROSS
		_up = Island.UP
		_cell = 2.6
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
		# Small lumps that would be invisible from the boat. Trails and the shore stay smooth.
		ground += _bumps.get_noise_2d(x, z) * 1.3 * (1.0 - spot.y) * smoothstep(1.0, 6.0, ground)
	return Vector2(ground, spot.y)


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
	var points := PackedVector3Array()
	var trodden := PackedFloat32Array()
	points.resize(count * count)
	trodden.resize(count * count)
	for row in count:
		for column in count:
			# Uneven spacing keeps the grid from showing.
			var x := column * _cell - half + rng.randf_range(-0.3, 0.3) * _cell
			var z := row * _cell - half + rng.randf_range(-0.3, 0.3) * _cell
			var spot := sample(x, z)
			points[row * count + column] = Vector3(x, spot.x, z)
			trodden[row * count + column] = spot.y

	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var sunk := -1.6 * _up
	for row in count - 1:
		for column in count - 1:
			var i := row * count + column
			var corners := [i, i + 1, i + count + 1, i + count]
			if maxf(maxf(points[corners[0]].y, points[corners[1]].y), maxf(points[corners[2]].y, points[corners[3]].y)) < sunk:
				continue
			var order := [0, 1, 2, 0, 2, 3] if (row + column) % 2 == 0 else [0, 1, 3, 1, 2, 3]
			for t in 2:
				var a: int = corners[order[t * 3]]
				var b: int = corners[order[t * 3 + 1]]
				var c: int = corners[order[t * 3 + 2]]
				var normal := (points[c] - points[a]).cross(points[b] - points[a]).normalized()
				var color := _paint((points[a] + points[b] + points[c]) / 3.0, normal.y,
						(trodden[a] + trodden[b] + trodden[c]) / 3.0, rng.randf_range(-1.0, 1.0))
				for corner: int in [a, b, c]:
					faces.append(points[corner])
					normals.append(normal)
					colors.append(color)
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = faces
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_COLOR] = colors
	mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	mesh.surface_set_material(0, LowPoly.SOLID)


func _paint(point: Vector3, flat: float, path: float, luck: float) -> Color:
	var angle := Vector2(point.x, point.z).angle()
	var height := point.y / _up
	# The sea size is steeper, so compare slopes as if both had the same proportions.
	var steepness := sqrt(1.0 / maxf(flat * flat, 0.01) - 1.0) * _across / _up
	var color := island.grass_color
	if height < Island.BEACH_HEIGHT * 1.05 and island.wildness(angle) < 0.45:
		color = island.sand_color
	elif steepness > 1.25 or height < 1.0:
		# Layers of darker and lighter stone.
		var layer := posmod(floori(height / 0.95 + luck * 0.25), 3)
		color = island.rock_color * [0.8, 1.0, 1.16][layer]
	elif steepness > 1.0:
		color = island.grass_color.lerp(island.rock_color, 0.45)
	else:
		color = island.grass_color.lerp(island.sand_color, 0.12 + 0.12 * sin(point.x / _across * 0.35) * cos(point.z / _across * 0.3))
	if height < 0.22:
		color = color * 0.72  # Wet from the waves.
	if path > 0.45:
		color = island.path_color
	color = color * (1.0 + luck * 0.045)
	color.a = 1.0
	return color
