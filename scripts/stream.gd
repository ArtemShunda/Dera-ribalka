class_name Stream
extends MeshInstance3D
## The running water of an Island's stream. It follows the ground as it is drawn, so that no stone
## pokes through a waterfall and no water hangs in the air.

const WATER := preload("res://shaders/stream.gdshader")
## Points across the stream, from bank to bank.
const LANES: Array[float] = [-1.0, -0.5, 0.0, 0.5, 1.0]

## Where water falls, for rocks beside it: the foot of every steep piece, in real metres.
var falls := PackedVector3Array()


## "across" and "up" stretch the island, "size" is how large its props are.
func _init(terrain: IslandTerrain, across: float, up: float, size: float) -> void:
	var course := terrain.island.stream_course()
	var half := (Island.STREAM_HALF + 0.3) * across
	var spots := PackedVector3Array()
	for i in course.size() - 1:
		for step in 2:
			spots.append(course[i].lerp(course[i + 1], step * 0.5) * Vector3(across, up, across))
	var sides := PackedVector3Array()
	for i in spots.size():
		var ahead := (spots[mini(i + 1, spots.size() - 1)] - spots[maxi(i - 1, 0)]) * Vector3(1, 0, 1)
		sides.append(ahead.normalized().cross(Vector3.UP))
		for lane: float in [-0.35, 0.0, 0.35]:
			var spot := spots[i] + sides[i] * lane * half
			spots[i].y = maxf(spots[i].y, terrain.surface_height(spot.x, spot.z) + 0.1 * up)
	# From the sea up to the spring, water is never lower than further down.
	for i in range(spots.size() - 2, -1, -1):
		spots[i].y = maxf(spots[i].y, spots[i + 1].y)

	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var places := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var along := 0.0
	for i in spots.size():
		var before := spots[maxi(i - 1, 0)]
		var after := spots[mini(i + 1, spots.size() - 1)]
		var drop := (before.y - after.y) / maxf(Vector2(after.x - before.x, after.z - before.z).length(), 0.01)
		var fall := smoothstep(0.45, 1.1, drop * across / up * 0.6)
		if fall > 0.6 and (falls.is_empty() or falls[-1].distance_to(spots[i]) > 2.4 * size):
			falls.append(spots[i])
		if i > 0:
			# Falling water is faster, which the pattern shows by being longer.
			along += spots[i].distance_to(spots[i - 1]) * lerpf(1.0, 0.4, fall)
		var normal := sides[i].cross(after - before).normalized()
		for lane in LANES:
			var spot := spots[i] + sides[i] * lane * half
			if absf(lane) == 1.0:
				# The edges lie on the banks.
				spot.y = clampf(terrain.surface_height(spot.x, spot.z) - 0.05 * up, spot.y - 1.2 * up, spot.y)
			points.append(spot)
			normals.append(normal if normal.y > 0.0 else -normal)
			places.append(Vector2(lane * half, along))
			colors.append(Color(fall, 0, 0))
		if i > 0:
			var row := i * LANES.size()
			for lane in LANES.size() - 1:
				var a := row - LANES.size() + lane
				var b := row + lane
				indices.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var water := ArrayMesh.new()
	water.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := ShaderMaterial.new()
	paint.shader = WATER
	paint.set_shader_parameter("size", size)
	paint.set_shader_parameter("speed", 1.1)
	water.surface_set_material(0, paint)
	mesh = water
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
